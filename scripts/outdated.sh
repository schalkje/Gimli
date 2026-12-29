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
# names both and how to bring the clone to it. The release the project names is
# the newest release tag among the refs of the gimli marketplace in two copies of
# .claude/settings.json: the checkout's, and the one on origin's default branch,
# since either can be behind the other. It fetches that branch first, as above.
# Without a release tag in either, or when they cannot be read, it prints nothing.
#
# It changes no checkout, and always exits 0: a notice never stops a skill.
# See scripts/README.md; the test is scripts/tests/outdated_test.sh.

set -u

case $0 in
  */*) ROOT=${0%/*}/.. ;;
  *) ROOT=$(dirname "$0")/.. ;; # also C:\...\outdated.sh in Git Bash
esac
ROOT=$(cd "$ROOT" && pwd) || exit 0

# text: standard input on one line.
text() { tr '\r\n\t' '   '; }

# releases: of standard input, the lines that are v<x>.<y>.<z>.
releases() { grep -Ex 'v[0-9]+\.[0-9]+\.[0-9]+'; }

# ref_in: the ref in the settings on standard input, or nothing: the one inside
# the source of the marketplace gimli, not one of another.
ref_in() {
  text | grep -Eo '"gimli" *: *\{[^{}]*"source" *: *\{[^{}]*\}' |
    sed -n 's/.*[{,] *"ref" *: *"\([^"]*\)".*/\1/p'
}

# release: compare an installed release with the one the project names, and exit.
release() {
  _project=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
  _loaded=v$(text 2>/dev/null < "$ROOT/.claude-plugin/plugin.json" |
    sed -n 's/^[^{]*{\(.*[,{]\)\{0,1\} *"version" *: *"\([^"]*\)".*/\2/p')
  _loaded=$(echo "$_loaded" | releases) || exit 0
  _main=$(git -C "$_project" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null) || _main=origin/main
  _main=${_main#origin/}
  GIT_TERMINAL_PROMPT=0 git -C "$_project" fetch -q origin "$_main" < /dev/null > /dev/null 2>&1 || :
  # MSYS_NO_PATHCONV: Git Bash would take <ref>:<path> for a list of paths.
  _ref=$({
    ref_in 2>/dev/null < "$_project/.claude/settings.json"
    MSYS_NO_PATHCONV=1 git -C "$_project" show "refs/remotes/origin/$_main:.claude/settings.json" 2>/dev/null | ref_in
  } 2>/dev/null | releases | sort -t . -k 1.2,1n -k 2,2n -k 3,3n | tail -n 1)
  [ -n "$_ref" ] && [ "$_ref" != "$_loaded" ] || exit 0
  echo "Another Gimli release: this session runs $_loaded, and .claude/settings.json of this repository names $_ref. First pull or merge the latest change of that file, if this checkout lacks it. If it then names another release than $_loaded, bring this clone to $_ref: claude plugin marketplace add schalkje/Gimli#$_ref --scope project, then claude plugin update gimli@gimli --scope project, then a new session."
  exit 0
}

# A folder inside another repository is not a checkout of its own.
TOP=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || release
[ "$TOP" -ef "$ROOT" ] || release
BRANCH=$(git -C "$ROOT" symbolic-ref -q --short HEAD) || release

GIT_TERMINAL_PROMPT=0 git -C "$ROOT" fetch -q origin main < /dev/null > /dev/null 2>&1 || :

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
