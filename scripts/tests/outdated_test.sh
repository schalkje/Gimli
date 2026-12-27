#!/usr/bin/env sh
# Test outdated.sh, which says when the plugin's checkout is behind origin/main.
#
#   sh scripts/tests/outdated_test.sh
#
# Each case is a small git repository in a temporary directory with a copy of
# the script and a remote on disk, so no network is used. No spec has a
# scenario for this script, so the lines name no ID. Prints one line per case
# and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
PASS=0
FAIL=0

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM

GIT_CONFIG_GLOBAL=$T/gitconfig
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n' > "$T/gitconfig"

ok() { echo "ok outdated: $1"; PASS=$((PASS + 1)); }
bad() {
  echo "FAIL outdated: $1"
  echo "  status $RC, output: $OUT"
  FAIL=$((FAIL + 1))
}

run() { OUT=$(sh "$1/scripts/outdated.sh" 2>&1); RC=$?; }
quiet() { run "$2"; if [ "$RC" -eq 0 ] && [ -z "$OUT" ]; then ok "$1"; else bad "$1"; fi; }
# notice <case> <checkout> <text>...: exit 0 and one line that holds each text.
notice() {
  _what=$1
  run "$2"
  shift 2
  _good=1
  [ "$RC" -eq 0 ] || _good=0
  case "$OUT" in ("Outdated plugin: "*) ;; (*) _good=0 ;; esac
  case "$OUT" in (*"
"*) _good=0 ;; esac
  for _t in "$@"; do
    case "$OUT" in (*"$_t"*) ;; (*) _good=0 ;; esac
  done
  if [ "$_good" -eq 1 ]; then ok "$_what"; else bad "$_what"; fi
}

# change <file>...: a commit on the remote's main that changes the files.
change() {
  for _f in "$@"; do
    case $_f in (*/*) mkdir -p "$T/src/${_f%/*}" ;; esac
    echo "$_f" >> "$T/src/$_f"
  done
  git -C "$T/src" add -A && git -C "$T/src" commit -q -m change
}
short() { git -C "$1" rev-parse --short HEAD; }

git init -q "$T/src"
mkdir "$T/src/scripts"
cp "$HERE/../outdated.sh" "$T/src/scripts/"
change skills/a/SKILL.md docs/lifecycle.md README.md
git -C "$T/src" tag v1
git clone -q "$T/src" "$T/main"
git clone -q "$T/src" "$T/work"
git -C "$T/work" switch -q -c feature/x
git clone -q --branch v1 "$T/src" "$T/pinned" 2> /dev/null
mkdir -p "$T/copy/scripts" "$T/work/inner/scripts"
cp "$HERE/../outdated.sh" "$T/copy/scripts/"
cp "$HERE/../outdated.sh" "$T/work/inner/scripts/"

quiet "an equal checkout" "$T/main"
change README.md docs/changes/1-x/design.md docs/specs/a/spec.md
quiet "behind only on files that are no skill, script or process document" "$T/main"

change docs/lifecycle.md
_old=$(short "$T/main")
notice "behind on a process document names both commits and the command" "$T/main" \
  "$_old" "$(short "$T/src")" "pull --ff-only" /reload-plugins
[ "$(short "$T/main")" = "$_old" ] && [ -z "$(git -C "$T/main" status --porcelain)" ] &&
  ok "the checkout is not changed" || bad "the checkout is not changed"
git -C "$T/main" pull -q --ff-only
quiet "after the update" "$T/main"

change skills/a/SKILL.md
notice "behind on a skill" "$T/main" "pull --ff-only"
notice "a checkout on another branch" "$T/work" "merge origin/main" feature/x
git -C "$T/main" pull -q --ff-only
change scripts/other.sh
notice "behind on a script" "$T/main" "pull --ff-only"
git -C "$T/main" pull -q --ff-only

git -C "$T/work" merge -q origin/main
git -C "$T/work" fetch -q
git -C "$T/work" merge -q origin/main
echo mine >> "$T/work/skills/a/SKILL.md"
git -C "$T/work" commit -q -a -m mine
quiet "a branch with changes of its own that has all of main" "$T/work"

quiet "a release pinned by a tag" "$T/pinned"
quiet "a folder that is no git checkout" "$T/copy"
change skills/a/SKILL.md
quiet "a folder inside another repository" "$T/work/inner"
git -C "$T/pinned" switch -q -c main 2> /dev/null || git -C "$T/pinned" switch -q main
git -C "$T/pinned" remote set-url origin "$T/gone"
git -C "$T/pinned" update-ref -d refs/remotes/origin/main
quiet "no origin/main to compare with" "$T/pinned"

echo "outdated_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
