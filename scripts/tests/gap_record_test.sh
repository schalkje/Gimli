#!/usr/bin/env sh
# Test gap-record.sh, which decides whether the record of a rewritten rule is
# needed and there.
#
#   sh scripts/tests/gap_record_test.sh
#
# The rules are in scripts/README.md, section gap-record.sh. The script runs,
# with the real comments.sh and lib.sh, against a stub named gh in a temporary
# directory, so no network, no real gh and no jq is used. The trial breaks run a
# copy of gap-record.sh with one rule changed, and hold when a case notices it.
# Each line names its scenario. Prints one line per case and a summary; exits 1
# if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPTS=$HERE/..
GR=$SCRIPTS/gap-record.sh

PASS=0
FAIL=0

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$T/bin" "$T/case" "$T/alone" "$T/stub" "$T/trial" "$T/folder"

# The stub logs each call and gives the same rows each time, as comments.sh asks
# the same for both reads. $STUB_DIR/fail names the call that fails.
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
[ "$1 $2" = "api graphql" ] || exit 97
echo call >> "$STUB_DIR/log"
n=0
while read -r _; do n=$((n + 1)); done < "$STUB_DIR/log"
read -r fail < "$STUB_DIR/fail"
if [ "$n" -eq "$fail" ]; then
  echo "gh: HTTP 502" >&2
  exit 1
fi
cat "$STUB_DIR/rows"
STUB
chmod 755 "$T/bin/gh"
PATH="$T/bin:$PATH"
STUB_DIR=$T/case
export PATH STUB_DIR

# ------------------------------------------------- fixtures

TAB=$(printf '\t')

# reset: no comment, no call, no failing call.
reset() {
  : > "$STUB_DIR/log"
  : > "$STUB_DIR/rows"
  echo 0 > "$STUB_DIR/fail"
  ID=0
}

# comment <true|false: has a role> <time 0-9> <body> [edited at time]: one more
# comment. The body is as in JSON: a line end is \n written as two characters.
comment() {
  ID=$((ID + 1))
  _first=${3%%\\n*}
  _first=${_first%\\r}
  _edited=null
  [ -z "${4-}" ] || _edited="\"2026-12-20T10:0$4:00Z\""
  _a=NONE
  [ "$1" = false ] || _a=someone
  for _f in '"text"' 7 '"comment"' "\"C$ID\"" "\"$_a\"" false "$1" \
    "\"2026-12-20T10:0$2:00Z\"" "$_edited" null null "\"https://x/c$ID\"" \
    "\"$_first\"" false "\"$_first\""; do
    printf '%s%s' "$_f" "$TAB"
  done >> "$STUB_DIR/rows"
  printf '"%s"\n' "$3" >> "$STUB_DIR/rows"
}
rec() { comment true "$@"; }

BT='Stage: build → test\n\nDraft PR #9.'
GAP='Stage: review → build\n\nReturned from Review: skills/x/SKILL.md (gap in the fix 1a2b3c4) needs Build, it touches a file the change does not.'
RET='Stage: review → build\n\n'
DEV='## Build: deviation\n\n'
RULE='Safe rule without exceptions: every other case stops and asks.'
CASES='Cases tried: 12. All were right.'
BOTH="$DEV- $RULE\\n- $CASES"

base() {
  reset
  rec 1 "$BT"
  rec 3 "$GAP"
}
# ret <lines>: BT, then a return with these lines.
ret() {
  reset
  rec 1 "$BT"
  rec 3 "$RET$1"
}

# file <line...>: the file F holds these lines.
F=$T/file
file() { printf '%s\n' "$@" > "$F"; }

FULL=$T/full
printf '%s\n' '## Build: deviation' '' "- $RULE" "- $CASES" > "$FULL"

R='missing: a line "Safe rule without exceptions: <why it is safe>." or "Rule with exceptions: <each exception and where it occurs>."'
C='missing: a line "Cases tried: <number>. <what they changed, or that all were right>."'
NL='
'
RC=$R$NL$C
FOUND='found: the record of the rewritten rule'
NOT='not needed: no return from Review with a gap since the last move to Test'
WHYNOT='found: why no rule was rewritten'
NO='No rule rewritten:'
NONE="$NO Returned from Review: skills/x/SKILL.md (gap in the fix 1a2b3c4) needs Build, it touches a file the change does not.: dropped by someone, not wanted."
NONE1="$NO Returned from Review: a.md (gap in the fix 1a2b3c4) needs Build.: dropped by someone, not wanted."
NONE2="$NO b.md: a gap in the fix of 9f8e7d6 in the fixture.: no mark of a gap, it names a test."
TWO='Returned from Review: a.md (gap in the fix 1a2b3c4) needs Build.\nb.md: a gap in the fix of 9f8e7d6 in the fixture.'

# ------------------------------------------------- checks

# report <group> <description> <status>
report() {
  if [ "$3" -eq 0 ]; then
    echo "ok $1: $2"
    PASS=$((PASS + 1))
  else
    echo "FAIL $1: $2"
    echo "  status ${_rc-}, output: ${_out-}"
    while read -r _l; do echo "  stderr: $_l"; done < "$T/err"
    FAIL=$((FAIL + 1))
  fi
}

# run <script> [argument...]: sets _out, _rc and _calls. $STUB_DIR/rows gets the
# page row that ends the read.
run() {
  printf '"page"\t"comments"\t7\tfalse\n' >> "$STUB_DIR/rows"
  _out=$(sh "$@" 2> "$T/err")
  _rc=$?
  _calls=0
  while read -r _; do _calls=$((_calls + 1)); done < "$STUB_DIR/log"
}

# check <group> <description> <status> <stdout> <gh calls> [argument...]
check() {
  _grp=$1 _desc=$2 _want=$3 _line=$4 _n=$5
  shift 5
  run "$GR" "$@"
  _o=0
  [ "$_rc" -eq "$_want" ] && [ "$_out" = "$_line" ] && [ "$_calls" -eq "$_n" ] || _o=1
  report "$_grp" "$_desc" "$_o"
}

# errs <group> <description> <status> <gh calls> <stderr text> <script> [argument...]
errs() {
  _grp=$1 _desc=$2 _want=$3 _n=$4 _text=$5
  shift 5
  run "$@"
  _o=0
  [ "$_rc" -eq "$_want" ] && [ -z "$_out" ] && [ "$_calls" -eq "$_n" ] || _o=1
  [ -z "$_text" ] || grep -q -F -- "$_text" "$T/err" || _o=1
  report "$_grp" "$_desc" "$_o"
}

# ------------------------------------------------- usage

U=gap_record
base
errs $U "u1: no argument: exit 2" 2 0 '' "$GR"
base
errs $U "u2: three arguments: exit 2" 2 0 '' "$GR" 7 "$FULL" extra
base
errs $U "u3: an issue that is no number: exit 2" 2 0 'issue must be a number' "$GR" x7
cp "$GR" "$T/alone/gap-record.sh"
base
errs $U "u4: no lib.sh beside the script: exit 3" 3 0 'lib.sh not found' "$T/alone/gap-record.sh" 7

# ------------------------------------------------- SKILL-16.2: the record is there

S=SKILL-16.2
base
check $S "a: the file FULL" 0 "$FOUND" 2 7 "$FULL"
base
file 'Rule with exceptions: <sha> lines, in ci.sh.' 'Cases tried: 3. One changed the words.'
check $S "b: a rule with exceptions whose text starts with <" 0 "$FOUND" 2 7 "$F"
base
file '**Safe rule without exceptions:** it stops.' '  1. `Cases tried:` 4, all right'
check $S "c: lines with marks and a list number" 0 "$FOUND" 2 7 "$F"
base
printf '\357\273\277%s\r\n%s\r\n' "$RULE" 'Cases tried: 1.' > "$F"
check $S "d: a byte order mark and CRLF" 0 "$FOUND" 2 7 "$F"
base
rec 4 "## Build: deviation\\r\\n\\r\\n- $RULE\\r\\n- $CASES"
check $S "e: no file, a record after the return holds both lines" 0 "$FOUND" 2 7
base
rec 4 "$DEV$CASES"
file "$RULE"
check $S "f: one line in the file, one in a record" 0 "$FOUND" 2 7 "$F"
base
file 'Cases tried: 12' '* Safe rule without exceptions: it asks.'
check $S "g: no full stop after the number, a star as list marker" 0 "$FOUND" 2 7 "$F"
base
rec 5 "$GAP"
rec 6 "$BOTH"
check $S "h: two returns with a gap, the record after the newest" 0 "$FOUND" 2 7

# ------------------------------------------------- SKILL-16.3: the record is missing

S=SKILL-16.3
base
check $S "a: no file, no record" 1 "$RC" 2 7
base
file "$CASES"
check $S "b: only the cases line" 1 "$R" 2 7 "$F"
base
file "$RULE"
check $S "c: only the rule line" 1 "$C" 2 7 "$F"
base
: > "$F"
check $S "d: an empty file" 1 "$RC" 2 7 "$F"
base
file 'Safe rule without exceptions: <why it is safe>.' \
  'Rule with exceptions: <each exception and where it occurs>.' \
  'Cases tried: <number>. <what they changed, or that all were right>.'
check $S "e: the placeholders" 1 "$RC" 2 7 "$F"
base
file 'Rule with exceptions: ...' 'Cases tried:'
check $S "f: nothing after the words" 1 "$RC" 2 7 "$F"
base
file "$RULE" 'Cases tried: 0. None.' 'Cases tried: all of them.' 'Cases tried: 3rd time.'
check $S "g: no number above 0" 1 "$C" 2 7 "$F"
base
file '- Step 3: Safe rule without exceptions: it stops.' 'cases tried: 4.'
check $S "h: words later in a line, or in another case" 1 "$RC" 2 7 "$F"
reset
rec 1 "$BT"
rec 2 "$BOTH"
rec 3 "$GAP"
check $S "i: a record from before the return" 1 "$RC" 2 7
base
comment false 4 "$BOTH"
check $S "j: a comment by someone without a role" 1 "$RC" 2 7
ret 'Also from the review: a.md (gaps in the fixes 31eb457 and 1fd2895), line 3.'
check $S "k: a gap in an additional finding" 1 "$RC" 2 7
ret 'Dismissed in Review: a.md (gap in the fix 1a2b3c4): wrong.\n- **Gap In The Fix** 9f8e7d6 in b.md'
check $S "l: a second line with a gap, in other letters" 1 "$RC" 2 7
reset
rec 3 "$GAP"
rec 4 'Stage: build → plan'
rec 5 'Stage: plan → build'
check $S "m: no move to Test at all, other moves after the return" 1 "$RC" 2 7
reset
rec 1 "$BT"
rec 3 "$GAP" 4
check $S "n: a return that was edited" 1 "$RC" 2 7
reset
rec 1 "$BT"
rec 2 "$GAP"
rec 3 "$BT"
rec 4 "$BOTH"
rec 5 "$GAP"
check $S "o: a record from before the newest return" 1 "$RC" 2 7
reset
rec 1 "$BT"
rec 2 "$GAP"
rec 4 "${RET}Returned from Review: b.md needs Build, it changes a spec."
check $S "p: a later return without a gap does not clear one" 1 "$RC" 2 7
ret 'Returned from Review: a.md (gaps in the fix 1fd2895) needs Build, why.'
check $S "q: the mark in the plural, as on #439" 1 "$RC" 2 7
ret 'Returned from Review: a.md, a gap in an earlier fix, 1a2b3c4, needs Build, why.'
check $S "r: the mark in other words" 1 "$RC" 2 7
ret 'Returned from Review: a.md (gap in the setup.sh fix 1a2b3c4) needs Build, why.'
check $S "s: a full stop inside the mark" 1 "$RC" 2 7
reset
rec 1 "$BT"
rec 3 'Stage: review merge → build\n\ngap in the fix 1a2b3c4'
check $S "t: a return from several stages" 1 "$RC" 2 7
base
file "- $NONE"
check $S "u: one marked line, one line why no rule" 0 "$WHYNOT" 2 7 "$F"
ret "$TWO"
file "$NONE1"
check $S "v: two marked lines, one of them cleared" 1 "$RC" 2 7 "$F"
ret "$TWO"
rec 4 "$DEV$NONE2"
file "$NONE1"
check $S "w: two and two, one in a record" 0 "$WHYNOT" 2 7 "$F"
ret "$TWO"
file "$NONE1" "$RULE" "$CASES"
check $S "x: one line why no rule and both lines of the record" 0 "$FOUND" 2 7 "$F"
ret "$TWO"
file "$NONE1" "$NO a.md, another finding, dropped by someone." "$NO Returned from Review: b.md: dropped by someone."
check $S "y: lines about other findings clear nothing more" 1 "$RC" 2 7 "$F"
base
file "$NO <the line of the return>: dropped by <login>, <why>." "$NO" "$NO Returned from Review: skills/x/SKILL.md: dropped by someone."
check $S "z: the placeholder, nothing, and a part of the line" 1 "$RC" 2 7 "$F"
reset
rec 1 "$BT"
rec 2 "$DEV$NONE"
rec 3 "$GAP"
check $S "aa: a line why no rule from before the return" 1 "$RC" 2 7
base
rec 4 "$GAP"
file "**$NO** ${NONE#"$NO" }"
check $S "bb: the same return posted twice, one line why no rule" 0 "$WHYNOT" 2 7 "$F"
ret 'Also from the review: a.md:3 (gap in the fix 1a2b3c4); b.md:9 (gap in the fix 9f8e7d6).\nDismissed in Review: c.md (gap in the fix 5d6e7f8): dropped.'
file "$NO a.md:3 (gap in the fix 1a2b3c4): dropped by someone." "$NO Dismissed in Review: c.md (gap in the fix 5d6e7f8): dropped.: dropped by someone."
check $S "cc: one of two findings on a line dropped, and a settled line" 1 "$RC" 2 7 "$F"

# ------------------------------------------------- SKILL-16.4: no gap

S=SKILL-16.4
WHY='Returned from Review: a.md needs Build, why.\n'
reset
rec 1 'Stage: plan → build'
rec 2 "$BT"
check $S "a: no return" 0 "$NOT" 1 7
reset
check $S "b: no comment at all" 0 "$NOT" 1 7
ret 'Returned from Review: a.md needs Build, it changes a spec.'
check $S "c: a return without a gap" 0 "$NOT" 1 7
DISMISSED="${WHY}Dismissed in Review: b.md (gap in the fix 1a2b3c4): wrong."
ret "$DISMISSED"
check $S "d: a gap only in a dismissed finding" 0 "$NOT" 1 7
ret "${WHY}Accepted in Review: b.md (gap in the fix 1a2b3c4): <record>"
check $S "e: a gap only in an accepted finding" 0 "$NOT" 1 7
reset
rec 1 "$BT"
rec 3 'Stage: review → build\r\n\r\nReturned from Review: a.md needs Build, why.\r\n- **Open in Review:** b.md (gap in the fix 1a2b3c4)'
check $S "f: a gap only in an open finding, with CRLF" 0 "$NOT" 1 7
ret "${WHY}Fixed in Review: b.md (gap in the fix 1a2b3c4) in 5d6e7f8."
check $S "g: a gap only in a fixed finding" 0 "$NOT" 1 7
reset
rec 1 "$GAP"
rec 3 "$BT"
check $S "h: a return before the newest move to Test" 0 "$NOT" 1 7
reset
rec 1 "$BT"
comment false 3 "$GAP"
check $S "i: a return by someone without a role" 0 "$NOT" 1 7
reset
rec 1 "$BT"
rec 2 'Stage: review → test\n\ngap in the fix 1a2b3c4'
rec 3 'Stage: test → build\n\ngap in the fix 1a2b3c4'
check $S "j: other moves that name a gap" 0 "$NOT" 1 7
reset
rec 1 "$BT"
rec 2 "${DEV}gap in the fix 1a2b3c4"
rec 3 'A gap in the fix 1a2b3c4, I think.'
check $S "k: a deviation record and a comment that name a gap" 0 "$NOT" 1 7
reset
rec 1 "$BT"
: > "$F"
check $S "l: no return and an empty file" 0 "$NOT" 1 7 "$F"
# None of these lines has the mark: no word "fix", or no commit after it.
PLAIN='there is a gap in the test fixture of 1a2b3c4'
PLAIN="$PLAIN"'\na gap in the prefix check of 1a2b3c4'
PLAIN="$PLAIN"'\nno gap in an earlier fix'
PLAIN="$PLAIN"'\na range can leave out a gap in an earlier fix on an unchanged line'
PLAIN="$PLAIN"'\nSKILL-7.20 has the same gap; docs/specs/stage-skills/spec.md:150'
ret "$WHY$PLAIN"
check $S "m: plain lines that name a gap" 0 "$NOT" 1 7
reset
rec 1 "$BT"
rec 3 'Stage: merge → build\n\ngap in the fix 1a2b3c4'
check $S "n: a move from Merge alone is no return" 0 "$NOT" 1 7
reset
rec 1 "$GAP"
rec 3 'Stage: build review → test'
check $S "o: a move to Test from several stages" 0 "$NOT" 1 7

# ------------------------------------------------- SKILL-16.5: a failed read

S=SKILL-16.5
STAGE_READ='gap-record.sh: could not read the "Stage:" records of #7'
base
echo 1 > "$STUB_DIR/fail"
errs $S "a: the read of the moves fails" 3 1 "$STAGE_READ" "$GR" 7
base
echo 2 > "$STUB_DIR/fail"
errs $S "b: the read of the deviations fails" 3 2 \
  'gap-record.sh: could not read the "## Build: deviation" records of #7' "$GR" 7 "$FULL"
reset
rec 1 "$BT"
errs $S "c: a file that does not exist, though no record is needed" 3 0 \
  "gap-record.sh: could not read $T/none" "$GR" 7 "$T/none"
base
errs $S "d: a folder as the file" 3 0 \
  "gap-record.sh: could not read $T/folder" "$GR" 7 "$T/folder"
cp "$GR" "$SCRIPTS/lib.sh" "$T/stub/"
printf '#!/bin/sh\nexit 0\n' > "$T/stub/comments.sh"
base
errs $S "e: a read without complete" 3 0 "$STAGE_READ" "$T/stub/gap-record.sh" 7

# ------------------------------------------------- trial breaks

cp "$SCRIPTS/lib.sh" "$SCRIPTS/comments.sh" "$T/trial/"

# trial <description> <sed program> <status the copy gives> [argument...]: the
# case set up before gets this status from the copy, which differs from the
# script, so the case notices the change.
trial() {
  _desc=$1 _prog=$2 _want=$3
  shift 3
  sed "$_prog" "$GR" > "$T/trial/gap-record.sh"
  _o=0
  cmp -s "$GR" "$T/trial/gap-record.sh" && _o=1
  run "$T/trial/gap-record.sh" "$@"
  [ "$_rc" -eq "$_want" ] || _o=1
  report trial-break "$_desc" "$_o"
}

ret "$DISMISSED"
trial "a dismissed finding counts: noticed by 16.4 d" 's/Dismissed in Review:|//' 1 7
reset
rec 1 "$GAP"
rec 3 "$BT"
trial "a move to Test clears nothing: noticed by 16.4 h" 's/gap = ""; split("", mark) } # cleared/gap = gap }/' 1 7
base
file "$RULE" 'Cases tried: 0. None.' 'Cases tried: all of them.' 'Cases tried: 3rd time.'
trial "any text after Cases tried: noticed by 16.3 g" 's/return s ~ .*# a number above 0/return 1/' 0 7 "$F"
reset
rec 1 "$BT"
rec 2 "$BOTH"
rec 3 "$GAP"
trial "deviation records of any time count: noticed by 16.3 i" 's/created > since/1/' 0 7
ret "$TWO"
file "$NONE1"
trial "any line why no rule clears every line: noticed by 16.3 v" 's/index(s, i) == 1 \&\& c .*) delete/1) delete/' 0 7 "$F"
reset
rec 1 "$BT"
rec 3 'Stage: review merge → build\n\ngap in the fix 1a2b3c4'
trial "only review as the one old stage: noticed by 16.3 t" 's/index(" " old " ", " review ")/old == "review"/' 0 7

echo "gap_record_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
