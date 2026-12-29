#!/usr/bin/env sh
# Test merge_fixture.sh, which makes and removes a fixture for /gimli:merge.
#
#   sh scripts/tests/merge_fixture_test.sh
#
# gh is a stub that logs its calls, and origin is a git repository on disk, so
# nothing reaches GitHub. Where jq is there, the stub runs the script's filters
# on JSON; without it, it prints the lines the filters should give, and says
# so. CI has jq. No spec has a scenario for this script, so the lines name no
# ID. Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/merge_fixture.sh
PASS=0
FAIL=0

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM

GIT_CONFIG_GLOBAL=$T/gitconfig
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n' > "$T/gitconfig"

mkdir "$T/bin"
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
file='' filter='' base='' prev=''
for a in "$@"; do
  case $prev in
    --body-file) file=$a ;;
    --jq) filter=$a ;;
    --base) base=$a ;;
  esac
  prev=$a
done
echo "$*" | head -n 1 >> "$STUB/log"
give() { # <name>: the JSON through the filter, or the prepared lines
  if command -v jq > /dev/null; then jq -r "$filter" "$STUB/$1.json"; else cat "$STUB/$1.lines"; fi
}
case "$1 $2" in
  "issue create") cat "$file" > "$STUB/issue.body"; echo https://github.com/o/r/issues/41 ;;
  "pr create") cat "$file" > "$STUB/pr.body"; echo https://github.com/o/r/pull/42 ;;
  "pr comment") cat "$file" > "$STUB/pr.comment" ;;
  "issue view") case $filter in (*state*) echo "OPEN " ;; (*) echo ;; esac ;;
  "issue list") give issues ;;
  "pr list") if [ -n "$base" ]; then cat "$STUB/onbase" 2> /dev/null || echo 0; else give prs; fi ;;
esac
exit 0
STUB
chmod 755 "$T/bin/gh"
PATH="$T/bin:$PATH"
STUB=$T
export PATH STUB

command -v jq > /dev/null || echo "note: no jq here, so the script's filters are not tested; CI tests them"

git init -q "$T/seed"
mkdir -p "$T/seed/.github/workflows" "$T/seed/docs"
echo x > "$T/seed/.github/workflows/ci.yml"
echo x > "$T/seed/.github/other"
echo x > "$T/seed/docs/a.md"
git -C "$T/seed" add -A
git -C "$T/seed" commit -q -m seed
git clone -q --bare "$T/seed" "$T/origin.git"
git clone -q "$T/origin.git" "$T/clone"
cd "$T/clone" || exit 1
MAIN=$(git rev-parse HEAD)

run() {
  : > "$T/log"
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}
report() { # <description> <status>
  if [ "$2" -eq 0 ]; then
    echo "ok merge_fixture: $1"
    PASS=$((PASS + 1))
  else
    echo "FAIL merge_fixture: $1"
    echo "  status $RC"
    sed 's/^/  /' "$T/out" "$T/err" "$T/log"
    FAIL=$((FAIL + 1))
  fi
}
has() { grep -qF -- "$2" "$T/$1"; }
o() { git --git-dir="$T/origin.git" "$@"; }
there() { o show-ref -q --verify "refs/heads/$1"; }
branches() { o for-each-ref --format='%(refname:short)' refs/heads | tr '\n' ' '; }

# refused <description> <args>...: status 2, and nothing written.
refused() {
  _d=$1
  shift
  run "$@"
  [ "$RC" -eq 2 ] && [ ! -s "$T/log" ] && [ "$(branches)" = "$ALL" ]
  report "$_d" $?
}

# ------------------------------------------------- refused before any write

ALL=$(branches)
refused "main as the base" make a --base main
refused "another real branch as the base" make a --base feature/x
refused "a head branch as the base" make a --base fixture/a
refused "an unknown tier" make a --tier tiny
refused "a name that is no branch part" make 'a/b'
refused "a name that would be a base" make base-a
refused "no command" ''  a

# ------------------------------------------------- make

run make a
[ "$RC" -eq 0 ] && [ "$(branches)" = "fixture/a fixture/base-a main " ] &&
  [ "$(o rev-parse main)" = "$MAIN" ] &&
  [ "$(o diff --name-status main fixture/base-a)" = "$(printf 'D\t.github/workflows/ci.yml')" ] &&
  [ "$(o diff --name-status fixture/base-a fixture/a)" = "$(printf 'A\tdocs/fixture-a.md')" ] &&
  [ "$(o rev-parse fixture/a^)" = "$(o rev-parse fixture/base-a)" ]
report "a base without workflows, and one commit on it that adds a page" $?
[ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$MAIN" ] &&
  [ "$(git branch --format='%(refname:short)')" = main ]
report "the checkout is as it was" $?
has log 'pr create --base fixture/base-a --head fixture/a' && ! has log '--draft' &&
  has pr.body 'Closes #41' && has log 'issue edit 41 --add-label risk:low' &&
  has log 'issue edit 42 --add-label risk:low' && has log 'issue edit 41 --add-label stage:merge' &&
  has log 'pr comment 42' && has pr.comment "Head: $(o rev-parse fixture/a)." &&
  [ "$(head -n 1 "$T/pr.comment")" = '## AI review' ] &&
  ! has pr.comment 'Round 2: local review, whole diff.'
report "a ready pull request with the tier, the review of its head and the stage" $?

run make a
[ "$RC" -eq 1 ] && has err 'there already' && [ ! -s "$T/log" ]
report "a fixture that is there is not made again" $?

_base=$(o rev-parse fixture/base-a)
run make b --adr --tier high --base fixture/base-a
[ "$RC" -eq 0 ] && [ "$(o rev-parse fixture/base-a)" = "$_base" ] &&
  [ "$(o diff --name-status fixture/base-a fixture/b)" = "$(printf 'A\tdocs/adr/0099-fixture-b.md')" ] &&
  has log 'issue edit 41 --add-label risk:high' && has log 'issue edit 42 --add-label risk:high' &&
  has pr.comment 'Round 2: local review, whole diff.'
report "an ADR at risk:high on a base that is there" $?
for _tier in medium critical; do
  run make "t-$_tier" --tier $_tier --base fixture/base-a
  [ "$RC" -eq 0 ] && has log "issue edit 41 --add-label risk:$_tier" && has log "issue edit 42 --add-label risk:$_tier" &&
    has pr.comment 'Round 2: local review, whole diff.'
  report "risk:$_tier" $?
done

o update-ref refs/heads/fixture/base-x "$MAIN"
run make c --base fixture/base-x
[ "$RC" -eq 1 ] && has err 'did not make it' && [ ! -s "$T/log" ]
report "a base this script did not make is not used" $?

# ------------------------------------------------- clean

# prs and issues: what gh lists, as JSON and as the lines the filters give.
# #42 and #41 are the fixture's; #52 and #51 have its name without the marker;
# #61 has the marker of another.
cat > "$T/prs.json" <<'EOT'
[{"number":42,"state":"OPEN","baseRefName":"fixture/base-a","body":"x\r\n\r\nMerge-Fixture: a\r\n"},
 {"number":52,"state":"OPEN","baseRefName":"fixture/base-a","body":"about Merge-Fixture: a"},
 {"number":53,"state":"OPEN","baseRefName":"main","body":"Merge-Fixture: a"}]
EOT
printf 'ours 42 OPEN fixture/base-a\nother 52 OPEN fixture/base-a\n' > "$T/prs.lines"
cat > "$T/issues.json" <<'EOT'
[{"number":41,"title":"[Fixture] a","body":"x\n\nMerge-Fixture: a\n"},
 {"number":51,"title":"[Fixture] a","body":"mine"},
 {"number":61,"title":"[Fixture] ab","body":"Merge-Fixture: ab"}]
EOT
printf 'ours 41\nother 51\n' > "$T/issues.lines"

echo 1 > "$T/onbase"
run clean a
[ "$RC" -eq 1 ] && [ "$(grep -E '^(pr|issue) close' "$T/log" | tr '\n' ' ')" = 'pr close 42 issue close 41 ' ] &&
  has out 'left: pr #52' && has out 'left: issue #51' && ! has log 61 && ! has log 53
report "its own pull request and issue are closed, the ones like it are left and named" $?
! there fixture/a && there fixture/base-a && there fixture/b
report "its branch is deleted, a base another pull request targets is not" $?

echo '[]' > "$T/prs.json"; echo '[]' > "$T/issues.json"; : > "$T/prs.lines"; : > "$T/issues.lines"; echo 0 > "$T/onbase"
run clean a
[ "$RC" -eq 0 ] && has out 'deleted: branch fixture/base-a' && ! grep -qE ' close ' "$T/log"
report "without other pull requests the base is deleted too" $?
run clean a
[ "$RC" -eq 0 ] && [ ! -s "$T/out" ]
report "a second run finds nothing to do" $?

o update-ref refs/heads/fixture/x "$MAIN"
run clean x
[ "$RC" -eq 1 ] && there fixture/x && there fixture/base-x &&
  has out 'left: branch fixture/x' && has out 'left: branch fixture/base-x'
report "branches of that name without the marker are left" $?
[ "$(o rev-parse main)" = "$MAIN" ]
report "main never moved" $?

echo "merge_fixture_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
