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
# detached HEAD). For that it prints one notice when the ref of the gimli
# marketplace in .claude/settings.json, in the repository of the working
# directory, is a release tag other than the loaded version; it names both and
# how to bring the clone to the ref. The settings can be the outdated side, so it
# says to pull or merge a later ref first. A ref that is no release tag, or one it
# cannot read, gives none.
#
# It changes no checkout, and always exits 0: a notice never stops a skill.
# See scripts/README.md; the test is scripts/tests/outdated_test.sh.

set -u

case $0 in
  */*) ROOT=${0%/*}/.. ;;
  *) ROOT=$(dirname "$0")/.. ;; # also C:\...\outdated.sh in Git Bash
esac
ROOT=$(cd "$ROOT" && pwd) || exit 0

# text <file>: the file on one line, or nothing.
text() { tr '\r\n\t' '   ' < "$1" 2>/dev/null; }

# is_release <text>: is it v<x>.<y>.<z>?
is_release() { printf '%s\n' "$1" | grep -Eqx 'v[0-9]+\.[0-9]+\.[0-9]+'; }

# release: compare an installed release with the ref of the project, and exit.
release() {
  _project=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
  [ -r "$_project/.claude/settings.json" ] && [ -r "$ROOT/.claude-plugin/plugin.json" ] || exit 0
  # The ref inside the source of the marketplace gimli, not one of another.
  _ref=$(text "$_project/.claude/settings.json" |
    grep -Eo '"gimli" *: *\{[^{}]*"source" *: *\{[^{}]*\}' |
    sed -n 's/.*[{,] *"ref" *: *"\([^"]*\)".*/\1/p')
  _loaded=v$(text "$ROOT/.claude-plugin/plugin.json" |
    sed -n 's/^[^{]*{\(.*[,{]\)\{0,1\} *"version" *: *"\([^"]*\)".*/\2/p')
  is_release "$_ref" && is_release "$_loaded" || exit 0
  [ "$_ref" != "$_loaded" ] || exit 0
  echo "Another Gimli release: this session runs $_loaded, and .claude/settings.json of this repository names $_ref. If this checkout lacks a later change of that ref, as an older branch can, pull or merge that first. Otherwise, to bring this clone to $_ref: claude plugin marketplace add schalkje/Gimli#$_ref --scope project, then claude plugin update gimli@gimli --scope project, then a new session."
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
