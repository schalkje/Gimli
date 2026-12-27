#!/usr/bin/env sh
# Say when the plugin a session loaded is behind Gimli's main.
#
#   outdated.sh
#
# Prints one notice when the plugin's folder is a git checkout on a branch and
# origin/main has changes to a skill, agent, script or process document that
# the checkout lacks; it names both commits and how to update. Prints nothing
# when there is no such change, and for an installed release: a folder that is
# no git checkout, or one at a tag (a detached HEAD). It fetches origin/main
# first; without a network it compares with the last one fetched. It changes
# no checkout, and always exits 0: a notice never stops a skill.
# See scripts/README.md; the test is scripts/tests/outdated_test.sh.

set -u

case $0 in
  */*) ROOT=${0%/*}/.. ;;
  *) ROOT=$(dirname "$0")/.. ;; # also C:\...\outdated.sh in Git Bash
esac
ROOT=$(cd "$ROOT" && pwd) || exit 0

# A folder inside another repository is not a checkout of its own.
TOP=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ "$TOP" -ef "$ROOT" ] || exit 0
BRANCH=$(git -C "$ROOT" symbolic-ref -q --short HEAD) || exit 0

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
