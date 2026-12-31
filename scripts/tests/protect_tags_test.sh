#!/usr/bin/env sh
# Test scripts/protect-tags.sh with a stand-in for gh that keeps what it is sent.
#
#   sh scripts/tests/protect_tags_test.sh
#
# Prints one line per check and a summary; exits 1 if any check fails.
# trace: reads documents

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
  *'"protect-tag-names"'*) [ ! -f "$STUB/list-fails" ] || exit 1; cat "$STUB/ids2" ;;
  *"rulesets?includes_parents=false"*) [ ! -f "$STUB/list-fails" ] || exit 1; cat "$STUB/ids" ;;
  *"--input -"*)
    cat > "$STUB/new"; [ ! -f "$STUB/write-fails" ] || exit 1
    if grep -q '"protect-tag-names"' "$STUB/new"; then mv "$STUB/new" "$STUB/body2"; echo 8
    else mv "$STUB/new" "$STUB/body"; echo 7; fi ;;
  "repo view"*) echo here/repo ;;
  *) echo '{"name":"protect-tags"}' ;;
esac
STUB
chmod +x "$T/bin/gh"
STUB=$T
export STUB
PATH=$T/bin:$PATH

: > "$T/ids2"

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
  : > "$T/log"; rm -f "$T/body" "$T/body2"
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

[ "$(flat < "$T/body2")" = '{"name":"protect-tag-names","target":"branch","enforcement":"active","conditions":{"ref_name":{"include":["refs/heads/v*"],"exclude":[]}},"rules":[{"type":"creation"},{"type":"update"}],"bypass_actors":[]}' ] &&
  grep -q '^Created ruleset protect-tag-names (id 8) on o/r\.$' "$T/out"
report "the second ruleset refuses to make and change a branch v*, for everyone" $?

flat < "$DOC" | grep -qF "$(flat < "$T/body")" && flat < "$DOC" | grep -qF "$(flat < "$T/body2")"
report "docs/repository-settings.md shows the same rulesets" $?

! grep -q PATCH "$T/log"
report "no merge setting is changed" $?

printf 43 > "$T/ids2"; run '42' o/r; : > "$T/ids2"
[ "$RC" -eq 0 ] && grep -q '^api -X PUT repos/o/r/rulesets/42 --input' "$T/log" &&
  grep -q '^api -X PUT repos/o/r/rulesets/43 --input' "$T/log" && ! grep -q POST "$T/log" &&
  grep -q '^Updated ruleset' "$T/out"
report "one: updated in place" $?

run '42
43' o/r
[ "$RC" -eq 1 ] && [ ! -f "$T/body" ] && grep -q '42 43' "$T/err"
report "two: exit 1, both named, nothing sent" $?

printf '44\n45' > "$T/ids2"; run '' o/r; : > "$T/ids2"
[ "$RC" -eq 1 ] && [ ! -f "$T/body" ] && [ ! -f "$T/body2" ] && grep -q '44 45' "$T/err"
report "two of the second name: exit 1, both named, nothing sent" $?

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
