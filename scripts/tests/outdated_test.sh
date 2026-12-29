#!/usr/bin/env sh
# Test outdated.sh, which says when the plugin's checkout is behind origin/main,
# or an installed release is another than the one the project names.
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

# run <plugin folder>: from the project folder $IN.
IN=$T
run() { OUT=$(cd "$IN" && sh "$1/scripts/outdated.sh" 2>&1); RC=$?; }
START="Outdated plugin: "
quiet() { run "$2"; if [ "$RC" -eq 0 ] && [ -z "$OUT" ]; then ok "$1"; else bad "$1"; fi; }
# notice <case> <checkout> <text>...: exit 0 and one line that holds each text.
notice() {
  _what=$1
  run "$2"
  shift 2
  _good=1
  [ "$RC" -eq 0 ] || _good=0
  case "$OUT" in ("$START"*) ;; (*) _good=0 ;; esac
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

# --- An installed release and the ref of the project ---

START="Another Gimli release: "
RUN_UPDATE="claude plugin update gimli@gimli --scope project"
git init -q "$T/app"
mkdir -p "$T/app/.claude" "$T/app/sub/folder" "$T/copy/.claude-plugin"
IN=$T/app
# loaded <version>, names <ref>: the two sides that are compared.
loaded() { printf '{\n  "name": "gimli",\n  "version": "%s"\n}\n' "$1" > "$T/copy/.claude-plugin/plugin.json"; }
names() { sed "s/__GIMLI_REF__/$1/" "$HERE/../../templates/settings.json" > "$T/app/.claude/settings.json"; }

quiet "a project without settings" "$T/copy"
loaded 0.3.0
names v0.4.0
notice "an older release names both and the commands" "$T/copy" v0.3.0 v0.4.0 \
  "claude plugin marketplace add schalkje/Gimli#v0.4.0 --scope project" "$RUN_UPDATE"
IN=$T/app/sub/folder
notice "from a folder inside the project" "$T/copy" v0.3.0 v0.4.0
IN=$T/app
loaded 0.5.0
notice "a newer release" "$T/copy" v0.5.0 v0.4.0 "$RUN_UPDATE"
loaded 0.4.0
quiet "the same release" "$T/copy"

loaded 0.3.0
awk '{ printf "%s\r\n", $0 }' "$T/app/.claude/settings.json" > "$T/crlf"
cp "$T/crlf" "$T/app/.claude/settings.json"
notice "settings with CRLF" "$T/copy" v0.3.0 v0.4.0
printf '%s' '{"extraKnownMarketplaces":{"other":{"source":{"ref":"v9.9.9"}},"gimli":{"autoUpdate":false,"source":{"ref":"v0.4.0","repo":"schalkje/Gimli"}}}}' > "$T/app/.claude/settings.json"
notice "settings on one line, with another marketplace" "$T/copy" v0.3.0 v0.4.0

for _r in main feature/x 0123456789abcdef0123456789abcdef01234567 v0.4 v0.4.0-rc1; do
  names "$(printf '%s' "$_r" | sed 's/\//\\\//g')"
  quiet "the ref $_r is no release tag" "$T/copy"
done
printf '%s' '{"extraKnownMarketplaces":{"other":{"source":{"ref":"v9.9.9"}},"gimli":{"source":{"repo":"schalkje/Gimli"}}}}' > "$T/app/.claude/settings.json"
quiet "gimli without a ref, beside a marketplace that has one" "$T/copy"
echo 'no json' > "$T/app/.claude/settings.json"
quiet "settings that cannot be read" "$T/copy"
names v0.4.0
echo '{"name": "gimli"}' > "$T/copy/.claude-plugin/plugin.json"
quiet "a plugin without a version" "$T/copy"
loaded 0.3.0
IN=$T/copy
quiet "a folder that is no repository" "$T/copy"

# The settings on origin's default branch count, not the checkout's.
# project <branch> <ref>: a commit on that branch of the remote that names the ref.
project() {
  git -C "$T/remote" checkout -q "$1"
  names "$2"
  cp "$T/app/.claude/settings.json" "$T/remote/.claude/settings.json"
  git -C "$T/remote" add .
  git -C "$T/remote" commit -q -m "$2"
}
git init -q -b trunk "$T/remote"
mkdir "$T/remote/.claude"
names v0.9.0
cp "$T/app/.claude/settings.json" "$T/remote/.claude/"
git -C "$T/remote" add .
git -C "$T/remote" commit -q -m start
git clone -q "$T/remote" "$T/stale"
IN=$T/stale
loaded 0.9.0
quiet "the same release in the checkout and on origin" "$T/copy"
project trunk v0.10.0
notice "a checkout not pulled after the ref moved" "$T/copy" v0.9.0 v0.10.0 "pull or merge the default branch" "$RUN_UPDATE"
loaded 0.10.0
quiet "a checkout from before the ref moved, with the new release" "$T/copy"
git -C "$T/stale" pull -q
git -C "$T/remote" checkout -q -b next
project next v0.11.0
git -C "$T/remote" checkout -q trunk
git -C "$T/stale" fetch -q origin
git -C "$T/stale" checkout -q next
loaded 0.11.0
notice "a branch that moves the ref, with the new release" "$T/copy" v0.11.0 v0.10.0 "unless this branch"
loaded 0.10.0
quiet "a branch that moves the ref, with the project's release" "$T/copy"
git -C "$T/stale" checkout -q trunk
# The project goes back to an older release, and the checkout is not pulled.
project trunk v0.9.0
notice "back to an older release, with the withdrawn one" "$T/copy" v0.10.0 v0.9.0
loaded 0.9.0
quiet "back to an older release, with that one" "$T/copy"
project trunk main
quiet "the project's ref is no release tag any more" "$T/copy"
project trunk v0.10.0
git -C "$T/stale" fetch -q origin
# Clones that do not know the default branch.
git init -q "$T/bare" && git -C "$T/bare" remote add origin "$T/remote"
IN=$T/bare
notice "a clone without origin/HEAD, of a default branch that is not main" "$T/copy" v0.9.0 v0.10.0
git clone -q --single-branch -b next "$T/remote" "$T/single"
IN=$T/single
notice "a clone of one other branch" "$T/copy" v0.9.0 v0.10.0
IN=$T/stale
git -C "$T/stale" remote set-url origin "$T/gone"
loaded 0.9.0
notice "an origin that cannot be reached" "$T/copy" v0.9.0 v0.10.0
names v0.4.0
loaded 0.3.0

# A release at a tag, and a checkout on a branch, which is not compared.
IN=$T/app
git clone -q --branch v1 "$T/src" "$T/tagged" 2> /dev/null
mkdir "$T/tagged/.claude-plugin" "$T/work/.claude-plugin"
cp "$T/copy/.claude-plugin/plugin.json" "$T/tagged/.claude-plugin/"
cp "$T/copy/.claude-plugin/plugin.json" "$T/work/.claude-plugin/"
notice "a release at a tag" "$T/tagged" v0.3.0 v0.4.0
run "$T/work"
case "$OUT" in (*"Another Gimli release"*) bad "a checkout on a branch is not compared" ;; (*) ok "a checkout on a branch is not compared" ;; esac

echo "outdated_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
