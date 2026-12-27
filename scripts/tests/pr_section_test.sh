#!/usr/bin/env sh
# Test pr-section.sh, which replaces one section of a pull request body.
#
#   sh scripts/tests/pr_section_test.sh
#
# The script runs against a stub named gh in a temporary directory that holds
# one body, so no network and no real gh is used. Bodies are compared byte for
# byte. No spec has a scenario for this script, so the lines name no ID. The
# trigger text is built from parts, so this file never holds it. Prints one
# line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../pr-section.sh

TOP=$(mktemp -d) || exit 1
trap 'rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$TOP/bin"

# The stub keeps the body in $STUB/body. $STUB/mode: "break" changes another section
# in the first write, "stuck" in every write, "noread" and "nowrite" fail.
cat > "$TOP/bin/gh" <<'STUB'
#!/bin/sh
read -r mode < "$STUB/mode"
case "$1 $2 $3" in
  "pr view 7")
    [ "$mode" != noread ] || exit 1
    cat "$STUB/body"
    echo ;;
  "pr edit 7")
    [ "$mode" != nowrite ] || exit 1
    echo write >> "$STUB/writes"
    case $mode in
      break|stuck)
        sed 's/^First\./Other./' "$5" > "$STUB/body"
        [ "$mode" = stuck ] || echo ok > "$STUB/mode" ;;
      *) cat "$5" > "$STUB/body" ;;
    esac ;;
  *) exit 97 ;;
esac
STUB
chmod 755 "$TOP/bin/gh"
PATH="$TOP/bin:$PATH"
export PATH

to_crlf() { awk '{ printf "%s\r\n", $0 }'; }

# A body like the template's. The end is given: %s, with or without a line break.
body() {
  cat <<'BODY'
<!-- Keep every heading. -->

## Summary

<!-- What changed. -->

First.  

## Test output

<!-- Paste the
     output. -->

old line

```
## Summary
```

## Empty

## Risk assessment

**Tier:** risk:

BODY
  printf '%s\n' "🤖 Generated with [Claude Code](https://claude.com/claude-code)"
}

# start <mode> [<file>]: a fresh stub with the file, or the body, as its body.
start() {
  echo "$1" > "$T/mode"
  : > "$T/writes"
  if [ $# -gt 1 ]; then cat "$2" > "$T/body"; else body > "$T/body"; fi
  cat "$T/body" > "$T/was"
}

run() {
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}

report() { # <description> <status>
  if [ "$2" -eq 0 ]; then
    echo "ok pr_section: $1"
  else
    echo "FAIL pr_section: $1"
    echo "  status $RC: $(cat "$T/err")"
    diff "$T/want" "$T/body" | head -n 8
  fi
}

# holds <description> <status>: the exit status, and the body equals $T/want.
holds() {
  [ "$RC" -eq "$2" ] && cmp -s "$T/want" "$T/body"
  report "$1" $?
}

# refused <description> <status> <words of the error>: the status and the
# words, the body as it was, and no write.
refused() {
  cat "$T/was" > "$T/want"
  [ "$RC" -eq "$2" ] && cmp -s "$T/was" "$T/body" && [ ! -s "$T/writes" ] &&
    grep -q -F -- "$3" "$T/err"
  report "$1" $?
}

# The same body by hand, with the new text in Test output.
swap() {
  awk '
    /^old line$/ { print "new line"; print ""; print "- two"; skip = 1; next }
    /^## Empty$/ { if (skip) print ""; skip = 0 }
    !skip { print }
  '
}

# The cases, in groups that run side by side, each in a folder of its own.

group_replace() {
start ok; body | swap > "$T/want"
run 7 '## Test output' "$T/new"
holds "a middle section is replaced, its comment and the rest stay" 0

run 7 '## Test output' "$T/new"
[ "$RC" -eq 0 ] && [ "$(grep -c '' "$T/writes")" -eq 1 ] && grep -q unchanged "$T/out"
report "the same text again writes nothing" $?

}

group_forms() {
body | to_crlf > "$T/b"; start ok "$T/b"; body | swap | to_crlf > "$T/want"
run 7 '## Test output' "$T/new"
holds "a CRLF body keeps CRLF, also in the new text" 0

to_crlf < "$T/new" > "$T/new.crlf"
start ok; body | swap > "$T/want"
run 7 '## Test output' "$T/new.crlf"
holds "a CRLF text goes into an LF body as LF" 0

start ok
body | awk '{ print } /^## Empty$/ { print ""; print "new line"; print ""; print "- two" }' > "$T/want"
run 7 '## Empty' "$T/new"
holds "an empty section is filled" 0

start ok
body | awk '/^\*\*Tier/ { print "new line"; print ""; print "- two"; next } { print }' > "$T/want"
run 7 '## Risk assessment' "$T/new"
holds "the last section ends at the attribution lines" 0

}

group_ends() {
for _end in with without; do
  for _eol in LF CRLF; do
    if [ $_eol = CRLF ]; then _r='\r'; else _r=''; fi
    if [ $_end = with ]; then _z="$_r\\n"; else _z=''; fi
    # shellcheck disable=SC2059
    printf "## A$_r\n$_r\none$_r\n$_r\n## B$_r\n$_r\ntwo$_z" > "$T/b"
    # shellcheck disable=SC2059
    printf "## A$_r\n$_r\none$_r\n$_r\n## B$_r\n$_r\nnew line$_r\n$_r\n- two$_z" > "$T/want"
    start ok "$T/b"
    run 7 '## B' "$T/new"
    holds "the last section of a $_eol body $_end a final line break" 0
  done
done

printf '## A\none\n## B\ntwo' > "$T/b"; start ok "$T/b"
printf '## A\n\nnew line\n\n- two\n\n## B\ntwo' > "$T/want"
run 7 '## A' "$T/new"
holds "headings without empty lines around them" 0

printf '%s\n' '~~~' '## Empty' '~~~' '`## Empty`' > "$T/code"
start ok
body | awk '{ print } /^## Empty$/ { print ""; print "~~~"; print "## Empty"; print "~~~"; print "`## Empty`" }' > "$T/want"
run 7 '## Empty' "$T/code"
holds "a heading in a code fence of the text is text" 0

# Printing.
start ok; cat "$T/was" > "$T/want"
run 7 '## Test output'
printf '%s\n' 'old line' '' '```' '## Summary' '```' > "$T/exp"
[ "$RC" -eq 0 ] && cmp -s "$T/exp" "$T/out" && [ ! -s "$T/writes" ]
report "without a file the content is printed and nothing written" $?

}

# Refused, and nothing written.
group_refused() {
start ok; run 7 '## Nope' "$T/new"
refused "a missing heading" 1 "no heading '## Nope'"
start ok; run 7 '## Test' "$T/new"
refused "a heading that only starts the same" 1 "no heading '## Test'"
{ body; printf '\n## Empty\n'; } > "$T/b"; start ok "$T/b"
run 7 '## Empty' "$T/new"
refused "a repeated heading" 1 'more than once'
}

group_text() {
printf 'a\n\n## Mine\n' > "$T/x"; start ok; run 7 '## Empty' "$T/x"
refused "a text with a level-2 heading" 1 'would not stay inside'
printf 'a\n\n```\nb\n' > "$T/x"; start ok; run 7 '## Empty' "$T/x"
refused "a text with an open code fence" 1 'would not stay inside'
printf 'ask %sClaude\n' '@' > "$T/x"; start ok; run 7 '## Empty' "$T/x"
refused "a text with the trigger" 2 'at-sign'
start ok; run 7 '## Empty' "$T/none"
refused "a file that is not there" 2 'cannot read'
printf ' \n\n' > "$T/x"; start ok; run 7 '## Empty' "$T/x"
refused "a file without text" 2 'holds no text'
start ok; run 7 'Empty' "$T/new"
refused "a heading without its marks" 2 'level-2'
start ok; run x '## Empty' "$T/new"
refused "a pull request that is no number" 2 'must be a number'

}

# gh fails, or changes the rest.
group_gh() {
start noread; run 7 '## Empty' "$T/new"
refused "a body that cannot be read" 3 'could not read'
start nowrite; run 7 '## Empty' "$T/new"
refused "a body that cannot be written" 3 'could not write'

start break; cat "$T/was" > "$T/want"
run 7 '## Test output' "$T/new"
grep -q 'is restored' "$T/err" || RC=x$RC
[ "$RC" = 4 ] && cmp -s "$T/want" "$T/body" && [ "$(grep -c '' "$T/writes")" -eq 2 ]
report "another section read back differently: the old body is restored" $?

start stuck
run 7 '## Test output' "$T/new"
_kept=$(sed -n 's/.* it is in //p' "$T/err")
[ "$RC" -eq 4 ] && [ -n "$_kept" ] && cmp -s "$T/was" "$_kept"
report "a body that cannot be restored is kept in a file that is named" $?
[ -z "$_kept" ] || rm -rf "${_kept%/old.send}"
}

GROUPS_="replace forms ends refused text gh"
for _g in $GROUPS_; do
  (
    T=$TOP/$_g
    STUB=$T
    export STUB
    mkdir "$T"
    printf '\n\nnew line\n\n- two\n\n' > "$T/new"
    group_$_g
    echo done > "$T/done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g/done" ] || echo "FAIL pr_section: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(($(grep -c '^ok ' "$TOP/all")))
FAIL=$(($(grep -c '^FAIL ' "$TOP/all")))
echo "pr_section_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
