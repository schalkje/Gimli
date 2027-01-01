#!/usr/bin/env sh
# Say when the plugin a session loaded is behind Gimli's main, or is another
# release than the project names.
#
#   outdated.sh
#
# Prints one notice when the plugin's folder is a git checkout on a branch and
# origin/main has changes to a skill, agent, script or process document that
# the checkout lacks; it names both commits and how to update. It fetches
# origin/main first; without a network it compares with the last one fetched.
#
# An installed release is a folder that is no git checkout, or one at a tag (a
# detached HEAD). For that it prints one notice when the project, the repository
# of the working directory, names another release than the loaded version; it
# names both and how to bring the clone to it. The release the project names is the
# ref of the gimli marketplace in .claude/settings.json on origin's default branch,
# fetched first, as above, because a checkout can be behind it. Only when that
# cannot be read, the checkout's own copy counts. When the ref is no release
# tag it prints nothing.
#
# It changes no checkout; in the project it keeps what it fetched in the ref
# refs/gimli/origin-head. A fetch asks nothing, opens no login window
# and gets 30 seconds. It always exits 0: a notice never stops a skill.
# See scripts/README.md; the test is scripts/tests/outdated_test.sh.

set -u

case $0 in
  */*) ROOT=${0%/*}/.. ;;
  *) ROOT=$(dirname "$0")/.. ;; # also C:\...\outdated.sh in Git Bash
esac
ROOT=$(cd "$ROOT" && pwd) || exit 0

# text: standard input on one line.
text() { tr '\r\n\t' '   '; }

is_release() { echo "$1" | grep -Exq 'v[0-9]+\.[0-9]+\.[0-9]+'; }

# ref_in: the ref in the settings on standard input, or nothing: the one inside
# the source of the marketplace gimli, not one of another.
ref_in() {
  text | grep -Eo '"gimli" *: *\{[^{}]*"source" *: *\{[^{}]*\}' |
    sed -n 's/.*[{,] *"ref" *: *"\([^"]*\)".*/\1/p'
}

# limited <git argument>...: git without its errors, a question or a login window, for
# about 30 seconds. The user's own way to reach the server is left as it is.
limited() {
  GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git "$@" < /dev/null 2> /dev/null &
  _job=$!
  # Short sleeps, because the one that runs when the guard is stopped runs on.
  (
    _left=30
    while [ "$_left" -gt 0 ]; do sleep 2; _left=$((_left - 2)); done
    kill "$_job"
  ) > /dev/null 2>&1 &
  _guard=$!
  { wait "$_job"; _status=$?; kill "$_guard"; wait "$_guard"; } 2> /dev/null
  return "$_status"
}

# release: compare an installed release with the one the project names, and exit.
release() {
  _project=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
  _loaded=v$(text 2>/dev/null < "$ROOT/.claude-plugin/plugin.json" |
    sed -n 's/^[^{]*{\(.*[,{]\)\{0,1\} *"version" *: *"\([^"]*\)".*/\2/p')
  is_release "$_loaded" || exit 0
  # The remote's own HEAD, so that it needs no name for the default branch and no
  # remote-tracking branch. It is kept in a ref, for when there is no network. The
  # user can have fetched since: then, of the two, the newest commit counts. A shallow
  # clone is not fetched into: that could bring in the whole history.
  _main=refs/gimli/origin-head
  if [ "$(git -C "$_project" rev-parse --is-shallow-repository 2>/dev/null)" = true ] ||
    ! limited -C "$_project" fetch -q --no-tags --no-recurse-submodules origin "+HEAD:$_main"; then
    _known=refs/remotes/origin/HEAD
    git -C "$_project" rev-parse -q --verify "$_known" > /dev/null 2>&1 || _known=refs/remotes/origin/main
    _main=$(git -C "$_project" for-each-ref --format='%(objectname)' "$_main" "$_known" 2>/dev/null |
      git -C "$_project" rev-list -1 --topo-order --stdin 2>/dev/null)
  fi
  # Settings that can be read there count alone, also when they name no ref.
  # MSYS_NO_PATHCONV: Git Bash would take <ref>:<path> for a list of paths.
  if [ -n "$_main" ] &&
    _settings=$(MSYS_NO_PATHCONV=1 limited -C "$_project" show "$_main:.claude/settings.json"); then
    _ref=$(printf '%s' "$_settings" | ref_in)
  else
    _ref=$({ ref_in < "$_project/.claude/settings.json"; } 2>/dev/null)
  fi
  is_release "$_ref" && [ "$_ref" != "$_loaded" ] || exit 0
  echo "Another Gimli release: this session runs $_loaded, and .claude/settings.json of this project names $_ref. To bring this clone to $_ref, unless this branch is the one that moves the project to another release: pull or merge the default branch, then claude plugin marketplace add schalkje/Gimli#$_ref --scope project, then claude plugin update gimli@gimli --scope project, then a new session."
  exit 0
}

# A folder inside another repository is not a checkout of its own.
TOP=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || release
[ "$TOP" -ef "$ROOT" ] || release
BRANCH=$(git -C "$ROOT" symbolic-ref -q --short HEAD) || release

limited -C "$ROOT" fetch -q --no-recurse-submodules origin main

# Three dots: what origin/main has and this branch lacks, so that a branch
# with changes of its own is not called outdated.
git -C "$ROOT" diff --quiet HEAD...refs/remotes/origin/main -- \
  skills agents scripts docs \
  ':(exclude)docs/changes' ':(exclude)docs/evidence' ':(exclude)docs/specs' \
  > /dev/null 2>&1
[ $? -eq 1 ] || exit 0

OLD=$(git -C "$ROOT" rev-parse --short HEAD)
NEW=$(git -C "$ROOT" rev-parse --short refs/remotes/origin/main)
if [ "$BRANCH" = main ]; then
  HOW="git -C \"$TOP\" pull --ff-only"
else
  HOW="git -C \"$TOP\" merge origin/main (it is on $BRANCH)"
fi
echo "Outdated plugin: this session runs Gimli from $TOP at $OLD, and origin/main is at $NEW, with other skills, agents, scripts or process documents. To update: $HOW, then /reload-plugins or a new session."
exit 0
