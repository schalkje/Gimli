#!/usr/bin/env sh
# Test that stage.sh refuses a forward move past the next stage, and makes
# the moves that skip nothing or that --skip asks for.
#
#   sh scripts/tests/stage_test.sh
#
# Covers STAGE-11.1 to STAGE-11.4; the cases are in
# docs/changes/336-refuse-skipped-stage/test-design.md. The scripts run against
# a logging stub named gh in a temporary directory, so no network and no real
# gh is used. Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)

PASS=0
FAIL=0

_nl='
'
_arrow=$(printf '\342\206\222')
VL='issue view 7 --json labels,state --jq <jq>'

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
  echo "FAIL stage_test: the gh stub is not the first gh on PATH"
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

# expect <rc> <stdout> <stderr> <log> <body>: 0 if the last run matches.
# Each text is the whole file without its final newline; empty means an
# empty file. An empty body means no body file. Prints nothing.
expect() {
  { if [ -n "$2" ]; then printf '%s\n' "$2"; fi; } > "$T/exp.out"
  { if [ -n "$3" ]; then printf '%s\n' "$3"; fi; } > "$T/exp.err"
  { if [ -n "$4" ]; then printf '%s\n' "$4"; fi; } > "$T/exp.log"
  [ "$RC" -eq "$1" ] || return 1
  cmp -s "$T/exp.out" "$T/out" || return 1
  cmp -s "$T/exp.err" "$T/err" || return 1
  cmp -s "$T/exp.log" "$STUB_LOG" || return 1
  if [ -n "$5" ]; then
    printf '%s' "$5" > "$T/exp.body"
    cmp -s "$T/exp.body" "$STUB_BODY" || return 1
  else
    [ ! -e "$STUB_BODY" ] || return 1
  fi
  return 0
}

# edit_line <remove> <add>: the expected gh edit call; "-" leaves a flag out.
edit_line() {
  _e="issue edit 7"
  if [ "$1" != - ]; then _e="$_e --remove-label $1"; fi
  if [ "$2" != - ]; then _e="$_e --add-label $2"; fi
  printf '%s' "$_e"
}

# refusal_ok <old> <new> <stages>: 0 if the last run is the refusal.
refusal_ok() {
  case $3 in *,*) _them=them ;; *) _them=it ;; esac
  expect 1 "" "stage.sh: $1 $_arrow $2 skips $3; nothing changed. Move to ${3%%,*} first, or skip $_them on purpose with --skip before the issue number." "$VL" ""
}

# made <id> <desc> <view> <old> <new> <rest> <mode> <remove> <add> -- <args>
# mode: plain, reopen (the issue was closed) or close. rest: the note text
# after the stage line, empty for none.
made() {
  _id=$1; _desc=$2; _view=$3; _old=$4; _new=$5; _rest=$6
  _mode=$7; _rm=$8; _add=$9
  shift 10
  run "$_view" stage.sh "$@"
  _body="Stage: $_old $_arrow $_new"
  if [ -n "$_rest" ]; then _body="$_body$_nl$_nl$_rest"; fi
  _log="$VL$_nl""issue comment 7 --body <body>"
  if [ "$_mode" = reopen ]; then _log="$_log$_nl""issue reopen 7"; fi
  _log="$_log$_nl$(edit_line "$_rm" "$_add")"
  if [ "$_mode" = close ]; then _log="$_log$_nl""issue close 7"; fi
  expect 0 "#7: $_old $_arrow $_new" "" "$_log" "$_body"
  report "$_id" "$_desc" $?
}

# refused <id> <desc> <view> <old> <new> <stages> -- <args>
refused() {
  _id=$1; _desc=$2; _view=$3; _old=$4; _new=$5; _s=$6
  shift 7
  run "$_view" stage.sh "$@"
  refusal_ok "$_old" "$_new" "$_s"
  report "$_id" "$_desc" $?
}

# quiet <id> <desc> <view> <stdout> -- <args>: a move that changes nothing.
quiet() {
  _id=$1; _desc=$2; _view=$3; _out=$4
  shift 5
  run "$_view" stage.sh "$@"
  expect 0 "$_out" "" "$VL" ""
  report "$_id" "$_desc" $?
}

# failed <id> <desc> <view> <status> <stderr> -- <args>: stops after the view.
failed() {
  _id=$1; _desc=$2; _view=$3; _rc=$4; _err=$5
  shift 6
  run "$_view" stage.sh "$@"
  expect "$_rc" "" "$_err" "$VL" ""
  report "$_id" "$_desc" $?
}

# early <id> <desc> <status> <stderr> -- <args>: stops before any gh call.
early() {
  _id=$1; _desc=$2; _rc=$3; _err=$4
  shift 5
  run 'OPEN ' stage.sh "$@"
  expect "$_rc" "" "$_err" "" ""
  report "$_id" "$_desc" $?
}

# usage_case <id> <desc> -- <args>: status 2, the header on stdout, no gh call.
usage_case() {
  _id=$1; _desc=$2
  shift 3
  run 'OPEN ' stage.sh "$@"
  _st=1
  if [ "$RC" -eq 2 ] && [ ! -s "$T/err" ] && [ ! -s "$STUB_LOG" ] && grep -q 'Move a GitHub issue' "$T/out"; then
    _st=0
  fi
  report "$_id" "$_desc" "$_st"
}

# --- STAGE-11.1 ---
refused STAGE-11.1 "a: evidence to review skips assess" 'OPEN evidence' evidence review assess -- 7 review
refused STAGE-11.1 "b: plan to evidence skips build and test" 'OPEN plan' plan evidence "build, test" -- 7 evidence
refused STAGE-11.1 "c: refine to merge skips six stages" 'OPEN refine' refine merge "plan, build, test, evidence, assess, review" -- 7 merge
refused STAGE-11.1 "d: closed build to merge skips four stages, no reopen" 'CLOSED build' build merge "test, evidence, assess, review" -- 7 merge
refused STAGE-11.1 "e: two labels, furthest is evidence" 'OPEN plan evidence' evidence review assess -- 7 review
refused STAGE-11.1 "f: two labels in the other order" 'OPEN evidence plan' evidence review assess -- 7 review
refused STAGE-11.1 "g: a flag after the stage is note text" 'OPEN evidence' evidence review assess -- 7 review --skip
refused STAGE-11.1 "h: a note changes nothing" 'OPEN evidence' evidence review assess -- 7 review "done"

# --- STAGE-11.2 ---
made STAGE-11.2 "a: evidence to assess" 'OPEN evidence' evidence assess "" plain stage:evidence stage:assess -- 7 assess
made STAGE-11.2 "b: review back to build" 'OPEN review' review build "" plain stage:review stage:build -- 7 build
made STAGE-11.2 "c: build to close" 'OPEN build' build close "" close stage:build - -- 7 close
made STAGE-11.2 "d: plan to parent" 'OPEN plan' plan parent "" plain stage:plan - -- 7 parent
made STAGE-11.2 "e: closed merge back to build, reopens" 'CLOSED merge' merge build "" reopen stage:merge stage:build -- 7 build
made STAGE-11.2 "f: two labels to assess" 'OPEN plan evidence' "plan evidence" assess "" plain "stage:plan,stage:evidence" stage:assess -- 7 assess
made STAGE-11.2 "g: same stage as a label" 'OPEN build evidence' "build evidence" evidence "" plain "stage:build,stage:evidence" stage:evidence -- 7 evidence
quiet STAGE-11.2 "h: already at the target" 'OPEN review' "#7: already at review" -- 7 review
quiet STAGE-11.2 "i: no target prints the stage" 'OPEN evidence' "evidence" -- 7
failed STAGE-11.2 "j: non-canonical label" 'OPEN bogus' 1 "stage.sh: issue #7 carries a non-canonical stage label; fix it by hand first. Found: bogus" -- 7 review

# --- STAGE-11.3 ---
made STAGE-11.3 "a: no stage to build" 'OPEN ' none build "" plain - stage:build -- 7 build
made STAGE-11.3 "b: no stage to merge" 'OPEN ' none merge "" plain - stage:merge -- 7 merge
made STAGE-11.3 "c: closed, no stage, reopens to review" 'CLOSED ' none review "" reopen - stage:review -- 7 review
quiet STAGE-11.3 "d: parent without a stage" 'OPEN ' "#7: no stage label" -- 7 parent

# --- STAGE-11.4 ---
made STAGE-11.4 "a: skip with a note" 'OPEN evidence' evidence review "Skipped: assess.${_nl}${_nl}hotfix only" plain stage:evidence stage:review -- --skip 7 review "hotfix only"
made STAGE-11.4 "b: skip without a note" 'OPEN evidence' evidence review "Skipped: assess." plain stage:evidence stage:review -- --skip 7 review
made STAGE-11.4 "c: skip four or more, joined by commas" 'OPEN refine' refine merge "Skipped: plan, build, test, evidence, assess, review." plain stage:refine stage:merge -- --skip 7 merge
made STAGE-11.4 "d: closed plan skips build, reopens" 'CLOSED plan' plan test "Skipped: build." reopen stage:plan stage:test -- --skip 7 test
made STAGE-11.4 "e: two labels skip assess" 'OPEN plan evidence' "plan evidence" review "Skipped: assess." plain "stage:plan,stage:evidence" stage:review -- --skip 7 review
made STAGE-11.4 "f: skip asked for but nothing skipped" 'OPEN evidence' evidence assess "" plain stage:evidence stage:assess -- --skip 7 assess
made STAGE-11.4 "g: backward move, nothing skipped" 'OPEN review' review build "" plain stage:review stage:build -- --skip 7 build
made STAGE-11.4 "h: no stage, nothing skipped" 'OPEN ' none merge "" plain - stage:merge -- --skip 7 merge
made STAGE-11.4 "i: close with a skip flag" 'OPEN build' build close "" close stage:build - -- --skip 7 close
made STAGE-11.4 "j: parent with a skip flag" 'OPEN plan' plan parent "" plain stage:plan - -- --skip 7 parent
quiet STAGE-11.4 "k: already at the target with a skip flag" 'OPEN review' "#7: already at review" -- --skip 7 review
usage_case STAGE-11.4 "l: --skip with no stage" -- --skip 7
usage_case STAGE-11.4 "m: --skip alone" -- --skip
early STAGE-11.4 "n: --skip after the issue number is an unknown stage" 2 "stage.sh: unknown stage '--skip'. Valid: refine plan build test evidence assess review merge close parent" -- 7 --skip review
failed STAGE-11.4 "o: --skip does not override a non-canonical label" 'OPEN bogus' 1 "stage.sh: issue #7 carries a non-canonical stage label; fix it by hand first. Found: bogus" -- --skip 7 review

# trial break: the refusal check must reject a move that is made
run 'OPEN evidence' stage.sh 7 assess
if refusal_ok evidence review assess; then
  bad STAGE-11.1 "trial break: the refusal check rejects a move that is made"
else
  ok STAGE-11.1 "trial break: the refusal check rejects a move that is made"
fi

echo "stage_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
