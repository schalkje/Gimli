#!/usr/bin/env sh
# Test that stage.sh and risk.sh refuse a note that would start claude.yml.
#
#   sh scripts/tests/notes_test.sh
#
# Covers STAGE-10.1, STAGE-10.2 and STAGE-10.3 in
# docs/specs/stage-transitions/spec.md; the cases are in
# docs/changes/81-trigger-guard/test-design.md. The scripts run against a
# logging stub named gh in a temporary directory, so no network and no real
# gh is used. The trigger text is built from parts: this file never writes
# the at-sign followed by the word in one piece. Prints one line per case and
# a summary; exits 1 if any case fails.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)

PASS=0
FAIL=0

_at='@'
_nl='
'
_arrow=$(printf '\342\206\222')

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/bin"

cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
_line=""
_prev=""
for _a in "$@"; do
  case "$_prev" in
    --body) printf '%s' "$_a" > "$STUB_BODY"; _a='<body>' ;;
    --jq) _a='<jq>' ;;
  esac
  _line="${_line:+$_line }$_a"
  _prev=$_a
done
printf '%s\n' "$_line" >> "$STUB_LOG"
case "$1 $2" in
  "issue view") printf '%s\n' "$STUB_VIEW" ;;
esac
exit 0
STUB
chmod 755 "$T/bin/gh"

PATH="$T/bin:$PATH"
export PATH
STUB_LOG=$T/log
STUB_BODY=$T/body
STUB_VIEW=''
export STUB_LOG STUB_BODY STUB_VIEW

: > "$STUB_LOG"
STUB_VIEW=probe gh issue view 1 > "$T/probe.out" 2>&1 < /dev/null
if [ "$(cat "$T/probe.out")" != "probe" ] || [ "$(cat "$STUB_LOG")" != "issue view 1" ]; then
  echo "FAIL notes_test: the gh stub is not the first gh on PATH"
  exit 1
fi

ok() { echo "ok $1: $2"; PASS=$((PASS + 1)); }
bad() { echo "FAIL $1: $2"; FAIL=$((FAIL + 1)); }
report() { # <id> <desc> <status>
  if [ "$3" -eq 0 ]; then ok "$1" "$2"; else bad "$1" "$2"; fi
}

# run <view> <script> <args...>: sets RC; output in $T/out and $T/err.
run() {
  STUB_VIEW=$1
  _script=$2
  shift 2
  : > "$STUB_LOG"
  rm -f "$STUB_BODY"
  sh "$ROOT/scripts/$_script" "$@" > "$T/out" 2> "$T/err" < /dev/null
  RC=$?
}

# refused <script>: the five parts of the refusal check, after run.
refused() {
  [ "$RC" -eq 2 ] || return 1
  [ ! -s "$T/out" ] || return 1
  printf '%s\n' "$1: the note contains the at-sign followed by claude, which starts the claude.yml workflow; reword it." > "$T/exp.err"
  cmp -s "$T/exp.err" "$T/err" || return 1
  [ ! -s "$STUB_LOG" ] || return 1
  [ ! -e "$STUB_BODY" ] || return 1
  case "$(tr "A-Z" "a-z" < "$T/err")" in *"${_at}claude"*) return 1 ;; esac
  return 0
}

# case_refused <id> <desc> <view> <script> <args...>
case_refused() {
  _id=$1; _desc=$2
  shift 2
  run "$@"
  refused "$2"
  report "$_id" "$_desc" $?
}

# clean <first line> <status text> <label> <note>: after run; empty note means none.
clean() {
  [ "$RC" -eq 0 ] || return 1
  [ ! -s "$T/err" ] || return 1
  printf "#7: %s
" "$2" > "$T/exp.out"
  cmp -s "$T/exp.out" "$T/out" || return 1
  [ "$(wc -l < "$STUB_LOG" | tr -d ' ')" = "3" ] || return 1
  case "$(sed -n 1p "$STUB_LOG")" in "issue view 7 "*) ;; *) return 1 ;; esac
  [ "$(sed -n 2p "$STUB_LOG")" = "issue comment 7 --body <body>" ] || return 1
  [ "$(sed -n 3p "$STUB_LOG")" = "issue edit 7 --add-label $3" ] || return 1
  [ -e "$STUB_BODY" ] || return 1
  printf '%s' "$1" > "$T/exp.body"
  if [ -n "${4-}" ]; then printf '\n\n%s' "$4" >> "$T/exp.body"; fi
  cmp -s "$T/exp.body" "$STUB_BODY" || return 1
  return 0
}

# case_stage_clean <id> <desc> <expected note> <args...>
case_stage_clean() {
  _id=$1; _desc=$2; _want=$3
  shift 3
  run 'OPEN ' stage.sh 7 build "$@"
  clean "Stage: none $_arrow build" "none $_arrow build" stage:build "$_want"
  report "$_id" "$_desc" $?
}

case_risk_clean() {
  _id=$1; _desc=$2; _want=$3
  shift 3
  run '' risk.sh 7 low "$@"
  clean "Risk: none $_arrow low" "none $_arrow low" risk:low "$_want"
  report "$_id" "$_desc" $?
}

# --- STAGE-10.1 ---
S='OPEN '
case_refused STAGE-10.1 "a: lower case" "$S" stage.sh 7 build "ask ${_at}claude to look"
case_refused STAGE-10.1 "b: upper case" "$S" stage.sh 7 build "ask ${_at}CLAUDE to look"
case_refused STAGE-10.1 "c: mixed case" "$S" stage.sh 7 build "ask ${_at}ClAuDe to look"
case_refused STAGE-10.1 "d: in backticks" "$S" stage.sh 7 build "run \`${_at}claude\` later"
case_refused STAGE-10.1 "e: inside a longer word" "$S" stage.sh 7 build "mail bob${_at}claude.example"
case_refused STAGE-10.1 "f: start of a longer word" "$S" stage.sh 7 build "${_at}claudette"
case_refused STAGE-10.1 "g: the whole note" "$S" stage.sh 7 build "${_at}claude"
case_refused STAGE-10.1 "h: at the start" "$S" stage.sh 7 build "${_at}claude first"
case_refused STAGE-10.1 "i: at the end" "$S" stage.sh 7 build "last ${_at}claude"
case_refused STAGE-10.1 "j: on a second line" "$S" stage.sh 7 build "first line${_nl}second ${_at}claude"
case_refused STAGE-10.1 "k: two at-signs" "$S" stage.sh 7 build "${_at}${_at}claude"
case_refused STAGE-10.1 "l: separate arguments" "$S" stage.sh 7 build fine "x ${_at}claude" ok
case_refused STAGE-10.1 "m: already at the target, still refused" 'OPEN build' stage.sh 7 build "ask ${_at}claude"
case_refused STAGE-10.1 "n1: closed issue, target close" 'CLOSED merge' stage.sh 7 close "ask ${_at}claude"
case_refused STAGE-10.1 "n2: closed issue, target parent" 'CLOSED merge' stage.sh 7 parent "ask ${_at}claude"

# trial break: the refusal check must reject a note that reaches gh
run "$S" stage.sh 7 build "Claude wrote this"
refused stage.sh
if [ $? -ne 0 ]; then
  ok STAGE-10.1 "trial break: the refusal check rejects a note that reaches gh"
else
  bad STAGE-10.1 "trial break: the refusal check rejects a note that reaches gh"
fi

# --- STAGE-10.2 ---
R=''
case_refused STAGE-10.2 "a: lower case" "$R" risk.sh 7 low "ask ${_at}claude to look"
case_refused STAGE-10.2 "b: upper case" "$R" risk.sh 7 low "ask ${_at}CLAUDE to look"
case_refused STAGE-10.2 "c: mixed case" "$R" risk.sh 7 low "ask ${_at}ClAuDe to look"
case_refused STAGE-10.2 "d: in backticks" "$R" risk.sh 7 low "run \`${_at}claude\` later"
case_refused STAGE-10.2 "e: inside a longer word" "$R" risk.sh 7 low "mail bob${_at}claude.example"
case_refused STAGE-10.2 "f: start of a longer word" "$R" risk.sh 7 low "${_at}claudette"
case_refused STAGE-10.2 "g: on a second line" "$R" risk.sh 7 low "first line${_nl}second ${_at}claude"
case_refused STAGE-10.2 "h: separate arguments" "$R" risk.sh 7 low fine "x ${_at}claude" ok
case_refused STAGE-10.2 "i: already at the tier, still refused" low risk.sh 7 low "ask ${_at}claude"

# --- STAGE-10.3 ---
case_stage_clean STAGE-10.3 "a: Claude and CLAUDE without the at-sign" "Claude and CLAUDE wrote this" "Claude and CLAUDE wrote this"
case_stage_clean STAGE-10.3 "b: at-sign before another word" "thanks ${_at}alice for the review" "thanks ${_at}alice for the review"
case_stage_clean STAGE-10.3 "c: at-sign before claudia" "${_at}claudia says hi" "${_at}claudia says hi"
case_stage_clean STAGE-10.3 "d: word before the at-sign" "write to claude${_at}example.com" "write to claude${_at}example.com"
case_stage_clean STAGE-10.3 "e: space after the at-sign" "see ${_at} claude" "see ${_at} claude"
case_stage_clean STAGE-10.3 "f: line break after the at-sign" "${_at}${_nl}claude" "${_at}${_nl}claude"
case_stage_clean STAGE-10.3 "g: two arguments joined by a space" "see${_at} claude" "see${_at}" claude
case_stage_clean STAGE-10.3 "h: four arguments" "Claude wrote this note" Claude wrote this note
case_stage_clean STAGE-10.3 "i: explicitly empty note" "" ""
case_risk_clean STAGE-10.3 "j: risk.sh clean note" "Claude assessed this" "Claude assessed this"
case_risk_clean STAGE-10.3 "k: risk.sh at-sign before another word" "${_at}alice and claude${_at}example.com" "${_at}alice and claude${_at}example.com"

echo "notes_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
