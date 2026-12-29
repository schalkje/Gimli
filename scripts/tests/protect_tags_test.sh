#!/usr/bin/env sh
# Test scripts/protect-tags.sh with a stand-in for gh that keeps what it is sent.
#
#   sh scripts/tests/protect_tags_test.sh
#
# Prints one line per check and a summary; exits 1 if any check fails.

set -u

SCRIPT=$(cd "$(dirname "$0")/.." && pwd)/protect-tags.sh
DOC=$(cd "$(dirname "$0")/../.." && pwd)/docs/repository-settings.md
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/bin"
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
echo "$*" >> "$STUB/log"
case "$*" in
  *"rulesets?includes_parents=false"*) [ ! -f "$STUB/list-fails" ] || exit 1; cat "$STUB/ids" ;;
  *"--input -"*) cat > "$STUB/body"; [ ! -f "$STUB/write-fails" ] || exit 1; echo 7 ;;
  "repo view"*) echo here/repo ;;
  *) echo '{"name":"protect-tags"}' ;;
esac
STUB
chmod +x "$T/bin/gh"
STUB=$T
export STUB
PATH=$T/bin:$PATH

PASS=0
FAIL=0
# report <label> <status>
report() {
  if [ "$2" -eq 0 ]; then
    PASS=$((PASS + 1)); echo "ok   protect-tags: $1"
  else
    FAIL=$((FAIL + 1)); echo "FAIL protect-tags: $1"; cat "$T/out" "$T/err"
  fi
}
# run <ids> [<argument>...]
run() {
  printf '%s' "$1" > "$T/ids"; shift
  : > "$T/log"; rm -f "$T/body"
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}
flat() { tr -d ' \r\n'; }

run '' o/r
[ "$RC" -eq 0 ] && grep -q '^api -X POST repos/o/r/rulesets --input' "$T/log" &&
  grep -q '^Created ruleset protect-tags (id 7) on o/r\.$' "$T/out"
report "none yet: created" $?

[ "$(flat < "$T/body")" = '{"name":"protect-tags","target":"tag","enforcement":"active","conditions":{"ref_name":{"include":["refs/tags/v*"],"exclude":[]}},"rules":[{"type":"update"},{"type":"deletion"}],"bypass_actors":[]}' ]
report "the ruleset refuses to move and delete a tag v*, for everyone" $?

flat < "$DOC" | grep -qF "$(flat < "$T/body")"
report "docs/repository-settings.md shows the same ruleset" $?

! grep -q PATCH "$T/log"
report "no merge setting is changed" $?

run '42' o/r
[ "$RC" -eq 0 ] && grep -q '^api -X PUT repos/o/r/rulesets/42 --input' "$T/log" && ! grep -q POST "$T/log" &&
  grep -q '^Updated ruleset' "$T/out"
report "one: updated in place" $?

run '42
43' o/r
[ "$RC" -eq 1 ] && [ ! -f "$T/body" ] && grep -q '42 43' "$T/err"
report "two: exit 1, both named, nothing sent" $?

run ''
[ "$RC" -eq 0 ] && grep -q 'POST repos/here/repo/rulesets' "$T/log"
report "without an argument: the repository of the folder" $?

touch "$T/list-fails"; run '' o/r; rm "$T/list-fails"
[ "$RC" -ne 0 ] && [ ! -f "$T/body" ]
report "the list cannot be read: fails, nothing sent" $?

touch "$T/write-fails"; run '' o/r; rm "$T/write-fails"
[ "$RC" -ne 0 ] && ! grep -q '^Created' "$T/out"
report "GitHub refuses the ruleset: fails, does not say created" $?

for a in o o/r/x 'o/r x' /r o/; do
  run '' "$a"
  [ "$RC" -eq 2 ] && [ ! -s "$T/log" ]
  report "refused before gh: '$a'" $?
done
run '' o/r x
[ "$RC" -eq 2 ] && [ ! -s "$T/log" ]
report "refused before gh: two arguments" $?

echo "protect_tags_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
