#!/usr/bin/env sh
# Test ci.sh, which says whether CI ran since a pull request was marked ready,
# re-runs a CI job that never started and says whether it never ran after that.
#
#   sh scripts/tests/ci_test.sh
#
# Covers the script cases of SKILL-3.13, SKILL-7.15 and SKILL-8.17; they are in
# docs/changes/268-macos-when-ready/test-design.md. Those of SKILL-3.18 are in
# docs/changes/375-check-never-ran/test-design.md. Those for the job "systems"
# and for a run that has not finished are in
# docs/changes/434-skip-passed-systems/test-design.md. SKILL-3.17 has one
# case on the text of ci.yml; its other rows are in ci_systems_test.sh and
# skills_test.sh. The script runs against a stub named gh
# in a temporary directory, so no network and no real gh is used. The stub
# prints recorded rows; where jq is installed, the filter cases make it run the
# script's own filters on the JSON below instead. The cases do not prove a
# scenario, only the runs do, so the lines start "ok text". Prints one line per
# case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../ci.sh

PASS=0
FAIL=0
NL='
'

# --- The stub gh ------------------------------------------------------------

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM
D=$T/case
mkdir "$T/bin" "$T/badawk" "$D"

# One line in the log per call; the file of that name is the answer. A call that
# ci.sh must not make exits 97.
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
bad() { printf 'unknown call: %s\n' "$*" >> "$STUB_DIR/log"; exit 97; }
filter="" paged="" n="" sha="" dir="" query="" url=""
case "$1 ${2-}" in
  "pr checks")
    [ $# -eq 7 ] && [ "$4 $5 $6" = "--json name,bucket,link --jq" ] || bad "$@"
    filter=$7 call="checks $3" ;;
  "run rerun")
    [ $# -eq 4 ] && [ "$4" = --failed ] || bad "$@"
    call="rerun $3" ;;
  "api "*)
    shift
    while [ $# -gt 0 ]; do
      case $1 in
        --paginate) paged=1 ;;
        --jq) filter=$2; shift ;;
        -f|-F)
          case $2 in
            n=*) n=${2#n=} ;;
            sha=*) sha=${2#sha=} ;;
            dir=*) dir=${2#dir=} ;;
            query=*) query=${2#query=} ;;
            "owner={owner}"|"repo={repo}") ;;
            *) bad "$2" ;;
          esac
          shift ;;
        graphql|repos/*) url=$1 ;;
        *) bad "$1" ;;
      esac
      shift
    done
    case $url in
      graphql)
        case $query in
          "query ready("*) call="ready $n" ;;
          "query workflows("*)
            [ "$dir" = "$sha:.github/workflows" ] || bad "dir $dir"
            call="workflows $sha" ;;
          *) bad "$query" ;;
        esac ;;
      "repos/{owner}/{repo}/actions/runs?head_sha="*"&event=pull_request&per_page=100")
        [ -n "$paged" ] || bad "runs without --paginate"
        id=${url#*head_sha=}
        call="runs ${id%%"&"*}" ;;
      "repos/{owner}/{repo}/actions/runs/"*"/jobs?per_page=100")
        [ -n "$paged" ] || bad "count without --paginate"
        id=${url%/jobs*}
        call="count ${id##*/}" ;;
      "repos/{owner}/{repo}/actions/runs/"*"/jobs?filter=all&per_page=100")
        [ -n "$paged" ] || bad "jobs without --paginate"
        id=${url%/jobs*}
        call="jobs ${id##*/}" ;;
      "repos/{owner}/{repo}/actions/runs/"*)
        id=${url##*/}
        case $id in (''|*[!0-9]*) bad "$url" ;; esac
        [ "$filter" = .run_attempt ] || bad "$url $filter"
        call="run $id" ;;
      *) bad "$url" ;;
    esac ;;
  *) bad "$@" ;;
esac
printf '%s\n' "$call" >> "$STUB_DIR/log"
name=${call% *}_${call#* }
rc=0
if [ -f "$STUB_DIR/$name.json" ]; then
  jq -r "$filter" "$STUB_DIR/$name.json" > "$STUB_DIR/$name.raw" || exit 1
  tr -d '\r' < "$STUB_DIR/$name.raw" > "$STUB_DIR/$name.rows"
  cat "$STUB_DIR/$name.rows"
elif [ -f "$STUB_DIR/$name" ]; then
  # Not cat: every process start costs on Windows.
  line=""
  while IFS= read -r line; do printf '%s\n' "$line"; done < "$STUB_DIR/$name"
  printf '%s' "$line"
else
  case $call in
    "workflows "*) echo end ;;
    "runs "*) printf 'page\t0\n' ;;
    "count "*) printf '3\t0\n' ;;
    "run "*) echo 1 ;;
    "rerun "*) ;;
    *) rc=1 ;;
  esac
fi
if [ -f "$STUB_DIR/$name.err" ]; then
  read -r line < "$STUB_DIR/$name.err"
  printf '%s\n' "$line" >&2
fi
if [ -f "$STUB_DIR/$name.rc" ]; then read -r rc < "$STUB_DIR/$name.rc"; fi
exit "$rc"
STUB
printf '#!/bin/sh\nexit 1\n' > "$T/badawk/awk"
chmod 755 "$T/bin/gh" "$T/badawk/awk"

PATH="$T/bin:$PATH"
export PATH
STUB_DIR=$D
export STUB_DIR

gh probe > /dev/null 2>&1
if [ "$(cat "$D/log" 2>/dev/null)" != "unknown call: probe" ]; then
  echo "FAIL ci_test: the gh stub is not the first gh on PATH"
  exit 1
fi

# --- Running and comparing --------------------------------------------------

# slurp <file>: the whole file in TEXT, without starting a process.
slurp() {
  TEXT=""
  [ -f "$1" ] || return 0
  _line=""
  while IFS= read -r _line; do TEXT="$TEXT$_line$NL"; done < "$1"
  TEXT="$TEXT$_line"
}

run() { # <argument of ci.sh...>
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}

report() { # <id> <case> <what differs, empty for a pass>
  if [ -z "$3" ]; then
    PASS=$((PASS + 1))
    printf 'ok text %s: %s\n' "$1" "$2"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL text %s: %s\n%s\n' "$1" "$2" "$3"
  fi
}

# differs <status> <stdout> <standard error> [call...]: compare with the last
# run, and say in WHY what is not as expected. For status 3 the standard error
# given is its last line, for any other status the whole of it. No call
# arguments: the calls are not compared. The one argument "-": no call at all.
differs() {
  WHY=""
  [ "$RC" = "$1" ] || WHY="$WHY  status $RC, not $1$NL"
  _want=${2:+$2$NL}
  slurp "$T/out"
  [ "$TEXT" = "$_want" ] || WHY="$WHY  stdout: ${TEXT:-(nothing)}$NL  wanted: ${2:-(nothing)}$NL"
  slurp "$T/err"
  _got=$TEXT
  _want=${3:+$3$NL}
  if [ "$1" = 3 ]; then
    _got=${_got%"$NL"}
    _got=${_got##*"$NL"}
    _want=$3
  fi
  [ "$_got" = "$_want" ] || WHY="$WHY  stderr: ${_got:-(nothing)}$NL  wanted: ${3:-(nothing)}$NL"
  shift 3
  [ $# -gt 0 ] || return 0
  _want=""
  if [ "$1" != - ]; then
    for _c in "$@"; do _want="$_want$_c$NL"; done
  fi
  slurp "$D/log"
  [ "$TEXT" = "$_want" ] || WHY="$WHY  calls: $TEXT  wanted: $_want"
}

expect() { # <id> <case> <status> <stdout> <standard error> [call...]
  _id=$1
  _case=$2
  shift 2
  differs "$@"
  report "$_id" "$_case" "$WHY"
}

# --- Rows -------------------------------------------------------------------

H=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
O=cccccccccccccccccccccccccccccccccccccccc
P=2026-12-28T10:
S=${P}30:00Z
CI=.github/workflows/ci.yml
LINT=.github/workflows/lint.yml
REV=.github/workflows/claude-code-review.yml
TYPES='    types: [opened, synchronize, reopened, ready_for_review]'
PLAIN='    types: [opened, synchronize, reopened]'

reset() { rm -f "$D"/*; }
exits() { echo "$2" > "$D/$1.rc"; }   # <call file> <status>
says() { echo "$2" > "$D/$1.err"; }   # <call file> <standard error>

ready() { # <isDraft> <created mm:ss> <ready mm:ss, or -> [head] [base]
  _ev=-
  [ "$3" = - ] || _ev=$P$3Z
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$P$2Z" "$_ev" "${4-$H}" "${5-$B}" > "$D/ready_7"
}

lines() { # <file name> <line...>: "line" rows
  _f=$1
  shift
  for _l in "$@"; do printf 'line\t%s\t%s\n' "$_f" "$_l"; done
}
on() { lines "$1" 'on:' '  pull_request:' "$TYPES"; }    # a file that listens
off() { lines "$1" 'on:' '  pull_request:' "$PLAIN"; }   # one that does not
# wf <sha> <command...>: the rows the command prints, then "end".
wf() {
  _sha=$1
  shift
  { "$@"; echo end; } > "$D/workflows_$_sha"
}
both() { wf "$H" "$@"; wf "$B" "$@"; } # <command...>
usual() { on ci.yml; on claude-code-review.yml; }
with_lint() { on ci.yml; on lint.yml; on claude-code-review.yml; }

# A finished run of the pull request on the head commit, unless the case says
# otherwise.
r() { # <id> <path> <mm:ss> [head] [event] [status] [conclusion]
  printf 'run\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$P$3Z" "${4-$H}" "${5-pull_request}" "${6-completed}" "${7-success}"
}
page() { printf 'page\t%s\n' "$1"; } # <total_count>

# The base fixture for since-ready 7.
base() {
  reset
  ready false 00:00 30:00
  both usual
}
# The rows of case a of SKILL-7.15.
two_runs() { { r 102 "$CI" 30:04; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"; }
jobs() { printf '%s\t%s\n' "$2" "$3" > "$D/count_$1"; } # <run> <jobs> <jobs that show a problem>
one_run() { { r "$1" "$CI" "$2"; page 1; } > "$D/runs_$H"; } # <id> <mm:ss>

# A check of gh pr checks, and a job of a run.
c() { # <bucket> <run>/<job> <name>
  printf 'check\t%s\thttps://github.com/o/r/actions/runs/%s/job/%s\t%s\n' "$1" "${2%/*}" "${2#*/}" "$3"
}
# j <id> <conclusion> <steps> [name [attempt start]]: an ID below 10 is of the first
# attempt, any other of the second and started later.
j() {
  if [ $# -ge 6 ]; then set -- "$1" "$2" "$3" "$4" "$5" "$6"
  elif [ "$1" -lt 10 ]; then set -- "$1" "$2" "$3" "${4-job}" 1 "${P}01:00Z"
  else set -- "$1" "$2" "$3" "${4-job}" 2 "${P}20:00Z"; fi
  printf 'job\t%s\t%s\t%s\t%s\t%s\t%s\n' "$@"
}

W='trace (windows-latest)'
M='trace (macos-latest)'
L='trace (ubuntu-latest)'
# checks <command...>: the usual two checks, what the command prints, then "end".
checks() { { c pass 201/11 "$L"; c cancel 201/12 "$W"; "$@"; echo end; } > "$D/checks_7"; }
jobs201() { { j 11 success 5; j 12 cancelled 0; page 2; } > "$D/jobs_201"; }
# The base fixture for rerun 7.
base_rerun() {
  reset
  checks :
  jobs201
}
# Case c of SKILL-3.13: a second run with a cancelled job.
two_cancelled() {
  base_rerun
  checks c cancel 202/21 lint
  { j 21 cancelled 0; page 1; } > "$D/jobs_202"
}

SINCE="ready 7${NL}workflows $H${NL}workflows $B${NL}runs $H"
# since <id> <case> <status> <stdout> [call after "runs"...]
since() {
  _sid=$1 _scase=$2 _src=$3 _sout=$4
  shift 4
  expect "$_sid" "$_scase" "$_src" "$_sout" "" "$SINCE" "$@"
}

# The usage text is the header comment of the script.
USAGE=""
{
  read -r _line
  while IFS= read -r _line; do
    case $_line in
      ("# "*) USAGE="$USAGE${USAGE:+$NL}${_line#??}" ;;
      ("#"*) USAGE="$USAGE$NL${_line#?}" ;;
      (*) break ;;
    esac
  done
} < "$SCRIPT"

usage_cases() { # <id> <case> <command>
  reset
  run
  expect "$1" "$2: no argument" 2 "" "$USAGE" -
  run "$3"
  expect "$1" "$2: $3 without a number" 2 "" "$USAGE" -
  run "$3" 7 8
  expect "$1" "$2: $3 with two numbers" 2 "" "$USAGE" -
  run restart 7
  expect "$1" "$2: another command" 2 "" "$USAGE" -
  run "$3" x
  expect "$1" "$2: $3 x" 2 "" "ci.sh: issue must be a number, got 'x'" -
}

# --- SKILL-3.13: a CI job that never started --------------------------------

K=SKILL-3.13
LINE12="re-run: run 201, job 12, $W"

as_a() { # <case>
  run rerun 7
  expect $K "$1" 0 "$LINE12" "" "checks 7" "run 201" "jobs 201" "rerun 201"
}

base_rerun
as_a "a: one cancelled job without a step is re-run"

base_rerun
checks c cancel 201/13 "$M"
{ j 11 success 5; j 12 cancelled 0; j 13 cancelled 0; page 3; } > "$D/jobs_201"
run rerun 7
expect $K "b: two jobs of one run, one re-run of it" 0 "$LINE12${NL}re-run: run 201, job 13, $M" "" \
  "checks 7" "run 201" "jobs 201" "rerun 201"

two_cancelled
run rerun 7
expect $K "c: two runs, both judged before the first is re-run" 0 "$LINE12${NL}re-run: run 202, job 21, lint" "" \
  "checks 7" "run 201" "jobs 201" "run 202" "jobs 202" "rerun 201" "rerun 202"

review_checks() { c fail 300/1 review; c pending 301/1 review; }
base_rerun
checks review_checks
as_a "d: a failed and a pending review check are ignored"

base_rerun
checks c pass 200/9 "$M"
echo 2 > "$D/run_200"
as_a "e: only the run of the cancelled job counts"

base_rerun
exits checks_7 8
as_a "f: gh pr checks exits 8 after whole rows"

base_rerun
{ j 11 success 5; j 12 cancelled 1; page 2; } > "$D/jobs_201"
run rerun 7
expect $K "g: a step of the job ran" 1 "nothing re-run: a step of $W ran" "" \
  "checks 7" "run 201" "jobs 201"

base_rerun
checks c fail 201/13 "$M"
run rerun 7
expect $K "h: a check failed" 1 "nothing re-run: $M failed" "" "checks 7"

base_rerun
checks c pending 201/13 "$M"
run rerun 7
expect $K "i: a check is pending" 1 "nothing re-run: $M is pending" "" "checks 7"

base_rerun
echo 2 > "$D/run_201"
run rerun 7
expect $K "j: the run was re-run before" 1 "nothing re-run: run 201 was re-run before" "" \
  "checks 7" "run 201"

two_cancelled
echo 2 > "$D/run_202"
run rerun 7
expect $K "k: the second run was re-run before, so only the first is" 0 "$LINE12" "" \
  "checks 7" "run 201" "jobs 201" "run 202" "rerun 201"

two_cancelled
echo 2 > "$D/run_201"
run rerun 7
expect $K "k: the first run was re-run before, so only the second is" 0 "re-run: run 202, job 21, lint" "" \
  "checks 7" "run 201" "run 202" "jobs 202" "rerun 202"

two_cancelled
echo 2 > "$D/run_201"
echo 3 > "$D/run_202"
run rerun 7
expect $K "k: both were re-run before" 1 "nothing re-run: run 201 was re-run before" "" \
  "checks 7" "run 201" "run 202"

external() { printf 'check\tcancel\thttps://ci.example/7\text\n'; }
base_rerun
checks external
run rerun 7
expect $K "l: a cancelled check that is no Actions job" 1 "nothing re-run: ext is not an Actions job" "" "checks 7"

M_OUT="nothing re-run: $W is no cancelled job of run 201"
base_rerun
{ j 11 success 5; j 12 success 5; page 2; } > "$D/jobs_201"
run rerun 7
expect $K "m: the job did not end as cancelled" 1 "$M_OUT" "" "checks 7" "run 201" "jobs 201"
base_rerun
{ j 11 success 5; page 1; } > "$D/jobs_201"
run rerun 7
expect $K "m: the run does not have the job" 1 "$M_OUT" "" "checks 7" "run 201" "jobs 201"

none_cancelled() { # <case>
  run rerun 7
  expect $K "$1" 1 "nothing re-run: no check is cancelled" "" "checks 7"
}
reset
{ c pass 201/11 "$L"; echo end; } > "$D/checks_7"
none_cancelled "n: only a passed check"
reset
{ c cancel 300/1 review; echo end; } > "$D/checks_7"
none_cancelled "n: only a cancelled review check"
reset
echo end > "$D/checks_7"
none_cancelled "n: no check"
reset
says checks_7 "no checks reported on the 'x' branch"
exits checks_7 1
none_cancelled "n: gh says no checks reported"

no_checks_read() { # <case>
  run rerun 7
  expect $K "$1" 3 "" "ci.sh: could not read the checks of #7" "checks 7"
}
reset
says checks_7 "HTTP 502: Bad Gateway"
exits checks_7 1
no_checks_read "o: gh pr checks fails without output"
base_rerun
{ c pass 201/11 "$L"; c cancel 201/12 "$W"; } > "$D/checks_7"
no_checks_read "o: whole rows without end"
base_rerun
checks c new 201/13 "$M"
no_checks_read "o: a bucket that is not known"

no_run_read() { # <case>
  run rerun 7
  expect $K "$1" 3 "" "ci.sh: could not read run 201" "checks 7" "run 201"
}
base_rerun
exits run_201 1
no_run_read "p: the read of the run fails"
base_rerun
echo x > "$D/run_201"
no_run_read "p: the attempt is no number"

no_jobs_read() { # <case>
  run rerun 7
  expect $K "$1" 3 "" "ci.sh: could not read the jobs of run 201" "checks 7" "run 201" "jobs 201"
}
base_rerun
exits jobs_201 1
no_jobs_read "q: the read of the jobs fails after whole rows"
base_rerun
{ j 11 success 5; j 12 cancelled 0; page 3; } > "$D/jobs_201"
no_jobs_read "q: fewer jobs than the total"
base_rerun
{ j 11 success 5; j 12 cancelled 0; } > "$D/jobs_201"
no_jobs_read "q: no page row"

two_cancelled
exits rerun_202 1
run rerun 7
expect $K "r: the second re-run fails, the first is still told" 3 "$LINE12" "ci.sh: could not re-run run 202" \
  "checks 7" "run 201" "jobs 201" "run 202" "jobs 202" "rerun 201" "rerun 202"
two_cancelled
exits rerun_201 1
run rerun 7
expect $K "r: the first re-run fails, the second is not tried" 3 "" "ci.sh: could not re-run run 201" \
  "checks 7" "run 201" "jobs 201" "run 202" "jobs 202" "rerun 201"

usage_cases $K s rerun

# --- SKILL-3.18: a CI job that never ran, also after its re-run -------------

K=SKILL-3.18
NEVER12="never ran: run 201, job 12, $W"

# Run 201 had two attempts; in each, the Linux job passed and the Windows job
# was cancelled. jobs_w <conclusion> <steps> is job 2, the first attempt of W.
attempts() { # <command...>: the jobs of run 201, what the command prints between
  { j 1 success 5 "$L"; "$@"; j 11 success 5 "$L"; } > "$D/jobs_201"
}
two_w() { j 2 cancelled 0 "$W"; j 12 cancelled 0 "$W"; }
job12() { # <conclusion> <steps>: the base jobs with this job 12
  { j 1 success 5 "$L"; j 2 cancelled 0 "$W"; j 11 success 5 "$L"; j 12 "$1" "$2" "$W"; page 4; } > "$D/jobs_201"
}
# The base fixture for never-ran 7.
base_never() {
  reset
  checks :
  job12 cancelled 0
  echo 2 > "$D/run_201"
}
# Case b: checks of two runs, not in the order of the runs.
three_never() {
  base_never
  checks eval 'c cancel 202/21 lint; c cancel 201/13 "$M"'
  {
    j 1 success 5 "$L"; j 2 cancelled 0 "$W"; j 3 cancelled 0 "$M"
    j 11 success 5 "$L"; j 12 cancelled 0 "$W"; j 13 cancelled 0 "$M"
    page 6
  } > "$D/jobs_201"
  echo 3 > "$D/run_202"
  {
    j 19 cancelled 0 lint 1 "${P}01:00Z"; j 20 cancelled 0 lint
    j 21 cancelled 0 lint 3 "${P}40:00Z"; j 22 success 5 build 3 "${P}02:00Z"
    page 4
  } > "$D/jobs_202"
}

as_a() { # <case>
  run never-ran 7
  expect $K "$1" 0 "$NEVER12" "" "checks 7" "run 201" "jobs 201"
}
base_never
as_a "a: cancelled before a step in both attempts"

three_never
run never-ran 7
expect $K "b: three checks of two runs, the runs as first listed" 0 \
  "$NEVER12${NL}never ran: run 201, job 13, $M${NL}never ran: run 202, job 21, lint" "" \
  "checks 7" "run 201" "jobs 201" "run 202" "jobs 202"

base_never
checks review_checks
exits checks_7 8
as_a "c: a failed and a pending review check are ignored"

base_never
checks c fail 201/13 "$M"
run never-ran 7
expect $K "d: a check failed" 1 "no: $M failed" "" "checks 7"

base_never
checks c pending 201/13 "$M"
run never-ran 7
expect $K "e: a check is pending" 1 "no: $M is pending" "" "checks 7"

never_no() { # <case> <line> <call...>: exit 1
  _case=$1
  _line=$2
  shift 2
  run never-ran 7
  expect $K "$_case" 1 "$_line" "" "$@"
}

reset
{ c pass 201/11 "$L"; echo end; } > "$D/checks_7"
never_no "f: only a passed check" "no: no check is cancelled" "checks 7"
reset
{ c cancel 300/1 review; echo end; } > "$D/checks_7"
never_no "f: only a cancelled review check" "no: no check is cancelled" "checks 7"
reset
says checks_7 "no checks reported on the 'x' branch"
exits checks_7 1
never_no "f: gh says no checks reported" "no: no check is cancelled" "checks 7"

base_never
checks external
never_no "g: a cancelled check that is no Actions job" "no: ext is not an Actions job" "checks 7"

only_w() { # <case> <command...>: checks of W and what the command prints
  _case=$1
  shift
  base_never
  { c cancel 201/12 "$W"; "$@"; echo end; } > "$D/checks_7"
  never_no "$_case" "no: no check passed" "checks 7"
}
only_w "h: only the cancelled check" :
only_w "h: beside it only a passed review check" c pass 300/1 review
only_w "h: beside it only a skipped check" c skipping 201/14 lint

base_never
echo 1 > "$D/run_201"
never_no "i: the run was not re-run" "no: run 201 was not re-run yet" "checks 7" "run 201"

base_never
checks c cancel 202/21 lint
echo 1 > "$D/run_202"
never_no "j: the second run was not re-run, so no line at all" "no: run 202 was not re-run yet" \
  "checks 7" "run 201" "jobs 201" "run 202"

READS201="checks 7${NL}run 201${NL}jobs 201"
base_never
job12 cancelled 1
never_no "k: a step of the job ran" "no: a step of $W ran" "$READS201"

NOJOB="no: $W is no cancelled job of run 201"
base_never
job12 success 5
never_no "l: the job did not end as cancelled" "$NOJOB" "$READS201"
base_never
{ j 1 success 5 "$L"; j 2 cancelled 0 "$W"; j 11 success 5 "$L"; page 3; } > "$D/jobs_201"
never_no "l: the run does not have the job" "$NOJOB" "$READS201"

EACH="no: $W was not cancelled before any step ran in each attempt of run 201"
first_attempt() { # <case> <conclusion> <steps>: job 2 ended so
  base_never
  { j 1 success 5 "$L"; j 2 "$2" "$3" "$W"; j 11 success 5 "$L"; j 12 cancelled 0 "$W"; page 4; } > "$D/jobs_201"
  never_no "$1" "$EACH" "$READS201"
}
first_attempt "m: the first attempt failed" failure 5
first_attempt "m: a step ran in the first attempt" cancelled 1
first_attempt "m: the first attempt was skipped" skipped 0
base_never
{ j 1 success 5 "$L"; j 11 success 5 "$L"; j 12 cancelled 0 "$W"; page 3; } > "$D/jobs_201"
never_no "m: the first attempt has no such job" "$EACH" "$READS201"

base_never
echo 3 > "$D/run_201"
{ j 1 success 5 "$L"; j 2 failure 5 "$W"; j 3 cancelled 0 "$W"; j 11 success 5 "$L"; j 12 cancelled 0 "$W"; page 5; } > "$D/jobs_201"
never_no "n: the job failed in the first of three attempts" "$EACH" "$READS201"

# Only another job was re-run: GitHub copies this one, with a new ID and its old start.
copied() { # <case> <start of job 12>
  base_never
  { j 1 failure 5 "$L"; j 2 cancelled 0 "$W"; j 11 success 5 "$L"; j 12 cancelled 0 "$W" 2 "$2"; page 4; } > "$D/jobs_201"
  never_no "$1" "no: $W was not re-run in run 201" "$READS201"
}
copied "r: the job is a copy, only another was re-run" "${P}01:00Z"
copied "r: a job without a start" ""
base_never
{
  j 1 failure 5 "$L"; j 2 cancelled 0 "$W"; j 3 cancelled 0 "$W" 1 "${P}02:00Z"
  j 11 success 5 "$L"; j 12 cancelled 0 "$W" 2 "${P}02:00Z"; j 13 cancelled 0 "$W" 2 "${P}01:00Z"
  page 6
} > "$D/jobs_201"
never_no "r: two copied jobs of one name with other starts" "no: $W was not re-run in run 201" "$READS201"

# The rest of the run: a pass elsewhere proves nothing about it.
base_never
{ j 2 cancelled 0 "$W"; j 12 cancelled 0 "$W"; page 2; } > "$D/jobs_201"
never_no "s: the passed check is of another run" "no: no job of run 201 passed" "$READS201"
base_never
{ j 1 success 5 review; j 2 cancelled 0 "$W"; j 11 success 5 review; j 12 cancelled 0 "$W"; page 4; } > "$D/jobs_201"
never_no "s: only the review job of the run passed" "no: no job of run 201 passed" "$READS201"
base_never
{ j 1 success 5 "$L"; two_w; j 11 success 5 "$L"; j 3 skipped 0 e2e; j 13 skipped 0 e2e; page 6; } > "$D/jobs_201"
never_no "s: a job that needs it was skipped" "no: e2e of run 201 did not pass" "$READS201"
base_never
{ j 1 success 5 "$L"; two_w; j 11 success 5 "$L"; j 13 skipped 0 review; page 5; } > "$D/jobs_201"
as_a "s: a skipped review job does not count"
rest() { # <conclusion of e2e in attempt 1> <in attempt 2>
  base_never
  { j 1 success 5 "$L"; two_w; j 11 success 5 "$L"; j 3 "$1" 5 e2e; j 13 "$2" 5 e2e; page 6; } > "$D/jobs_201"
}
rest skipped success
as_a "s: a job skipped in the first attempt passed in the latest"
for _c in failure cancelled timed_out ''; do
  rest success "$_c"
  never_no "s: a job that ended as '$_c', whatever the checks show" "no: e2e of run 201 did not pass" "$READS201"
done
base_never
{ j 1 success 5 "$L"; two_w; page 3; } > "$D/jobs_201"
never_no "s: a pass of the first attempt only" "no: no job of run 201 passed" "$READS201"

base_never
echo 3 > "$D/run_201"
never_no "t: a third attempt started, its jobs are not listed yet" \
  "no: $W is not of the latest attempt of run 201" "$READS201"

never_unread() { # <case> <what> <call...>
  _case=$1
  _what=$2
  shift 2
  run never-ran 7
  expect $K "$_case" 3 "" "ci.sh: could not read $_what" "$@"
}
base_never
{ c pass 201/11 "$L"; c cancel 201/12 "$W"; } > "$D/checks_7"
never_unread "o: checks without end" "the checks of #7" "checks 7"
base_never
echo x > "$D/run_201"
never_unread "o: the attempt is no number" "run 201" "checks 7" "run 201"
base_never
{ attempts two_w; page 5; } > "$D/jobs_201"
never_unread "o: fewer jobs than the total" "the jobs of run 201" "$READS201"

three_never
exits jobs_202 1
never_unread "p: the jobs of the second run are not read, so no line at all" "the jobs of run 202" \
  "checks 7" "run 201" "jobs 201" "run 202" "jobs 202"

usage_cases $K q never-ran

# Trial break: with run 201 at its first attempt, case a must no longer hold.
base_never
echo 1 > "$D/run_201"
run never-ran 7
differs 0 "$NEVER12" "" "$READS201"
if [ -n "$WHY" ]; then
  report $K "trial break: case a does not hold at attempt 1" ""
else
  report $K "trial break: case a does not hold at attempt 1" "  it still holds"
fi

# The job "Gimli systems" passes in every run of ci.yml, so it is the one that passed
# only beside a passed "trace (" check.
K=SKILL-3.18
NEVER13="never ran: run 201, job 13, $W"
# job <id of attempt 1> <conclusion> <steps> <name>: it in both attempts.
job() { j "$1" "$2" "$3" "$4"; j "1$1" "$2" "$3" "$4"; }
lost() { job "$1" cancelled 0 "$2"; } # <id of attempt 1> <name>
chosen() { job 1 success 5 'Gimli systems'; }

# The checks and, in jobs_201, the jobs of run 201, which had two attempts.
systems_case() { # <checks command> <jobs command> <number of job rows>
  reset
  { "$1"; echo end; } > "$D/checks_7"
  { "$2"; page "$3"; } > "$D/jobs_201"
  echo 2 > "$D/run_201"
}

u_checks() { c pass 200/8 "$L"; c pass 200/9 "$W"; c pass 201/11 'Gimli systems'; c cancel 201/12 "$M"; }
u_jobs() { chosen; lost 2 "$M"; }
systems_case u_checks u_jobs 4
run never-ran 7
expect $K "u: a ready run with one system alone" 0 "never ran: run 201, job 12, $M" "" \
  "checks 7" "run 201" "jobs 201"

v_checks() { c pass 201/11 'Gimli systems'; c cancel 201/12 "$M"; c cancel 201/13 "$W"; c cancel 201/14 "$L"; }
v_jobs() { chosen; lost 2 "$M"; lost 3 "$W"; lost 4 "$L"; }
systems_case v_checks v_jobs 8
never_no "v: no system ran" "no: no job of run 201 passed" "$READS201"
w_checks() { v_checks; c pass 200/1 lint; }
systems_case w_checks v_jobs 8
never_no "w: a passed check of another run does not count for it" "no: no job of run 201 passed" "$READS201"

vd_checks() { c pass 201/11 'Gimli systems (draft)'; c cancel 201/12 "$M"; c cancel 201/13 "$W"; c cancel 201/14 "$L"; }
vd_jobs() { job 1 success 5 'Gimli systems (draft)'; lost 2 "$M"; lost 3 "$W"; lost 4 "$L"; }
systems_case vd_checks vd_jobs 8
never_no "v: the same with a draft's job" "no: no job of run 201 passed" "$READS201"
z_checks() { c pass 201/11 systems; c cancel 201/12 test; }
z_jobs() { job 1 success 5 systems; lost 2 test; }
systems_case z_checks z_jobs 4
run never-ran 7
expect $K "z: a job called systems in another project's CI is any other job" 0 \
  "never ran: run 201, job 12, test" "" "checks 7" "run 201" "jobs 201"
x_checks() { c pass 200/8 "$L"; c pass 201/11 'Gimli systems'; c cancel 201/12 "$M"; c cancel 201/13 "$W"; }
x_jobs() { chosen; lost 2 "$M"; lost 3 "$W"; }
systems_case x_checks x_jobs 6
run never-ran 7
expect $K "x: Linux passed in the draft, the two others never ran" 0 \
  "never ran: run 201, job 12, $M${NL}$NEVER13" "" "checks 7" "run 201" "jobs 201"

SKIPPED='trace (${{ matrix.os }})'
y_checks() { c pass 200/1 lint; c cancel 201/12 'Gimli systems'; c skipping 201/13 "$SKIPPED"; }
y_jobs() { lost 2 'Gimli systems'; job 3 skipped 0 "$SKIPPED"; }
systems_case y_checks y_jobs 4
never_no "y: the job Gimli systems never started" "no: $SKIPPED of run 201 did not pass" "$READS201"

# --- SKILL-7.15: Review waits for the run that marking ready starts ---------

K=SKILL-7.15
YES="yes: $CI run 102 on $H since $S"
BOTH="yes: $CI run 102, $LINT run 104 on $H since $S"

as_a() { # <case>
  run since-ready 7
  since $K "$1" 0 "$YES" "count 102"
}

base
two_runs
as_a "a: the run since ready counts"

base
{ r 101 "$CI" 05:00; r 102 "$CI" 30:04; page 2; } > "$D/runs_$H"
as_a "b: the rows in the other order"

base
{ r 102 "$CI" 30:00; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
as_a "c: a run of the second the pull request became ready"

base
ready false 00:00 -
one_run 101 00:02
run since-ready 7
since $K "d: never a draft, since it was created" 0 "yes: $CI run 101 on $H since ${P}00:00Z" "count 101"

base
one_run 103 40:00
run since-ready 7
since $K "e: pushed while ready" 0 "yes: $CI run 103 on $H since $S" "count 103"

base
both with_lint
{ r 102 "$CI" 30:04; r 104 "$LINT" 30:05; page 2; } > "$D/runs_$H"
run since-ready 7
since $K "f: two workflows listen and ran" 0 "$BOTH" "count 102" "count 104"

base
both with_lint
one_run 102 30:04
as_a "g: a listening workflow without a run is left out"

behind() { off ci.yml; on claude-code-review.yml; }
base
wf "$H" behind
one_run 102 30:04
as_a "h: behind its base, which listens"

base
{ r 102 "$CI@refs/heads/x" 30:04; page 2; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
as_a "i: a path with a ref, two pages"

# Trial break: without run 102, case a must no longer hold.
base
one_run 101 05:00
run since-ready 7
differs 0 "$YES" "" "$SINCE" "count 102"
if [ -n "$WHY" ]; then
  report $K "trial break: case a does not hold without run 102" ""
else
  report $K "trial break: case a does not hold without run 102" "  it still holds"
fi

base
{ r 102 "$CI" 30:04; r 101 "$CI" 05:00 "$H" pull_request in_progress; page 2; } > "$D/runs_$H"
as_a "k: an unfinished run from before ready does not count"

base
{
  r 102 "$CI" 30:04
  r 106 "$CI" 30:05 "$H" push in_progress
  r 105 "$CI" 30:05 "$O" pull_request queued
  r 107 "$REV" 30:05 "$H" pull_request in_progress
  page 4
} > "$D/runs_$H"
as_a "l: an unfinished run of a push, of another commit or of the AI review does not count"

# --- SKILL-8.17: no CI run since the pull request became ready --------------

K=SKILL-8.17
OLD="no: run 101, the newest of $CI on $H, is from before $S"
STALE="no: run 102, the newest of $CI on $H, is from before $S"
NONE="no: no run of $CI on $H"
NA="not applicable: no CI workflow listens for ready_for_review"

no() { # <case> <line>: exit 1, and no count
  run since-ready 7
  since $K "$1" 1 "$2"
}

base
one_run 101 05:00
no "a: only the draft's run" "$OLD"

base
no "b: no run" "$NONE"

base
one_run 102 20:04
no "c: ready twice, the run is from the first time" "$STALE"

base
one_run 102 29:59
no "d: a run one second before ready" "$STALE"

base
{ r 105 "$CI" 30:04 "$O"; r 106 "$CI" 30:04 "$H" push; page 2; } > "$D/runs_$H"
no "e: a run on another commit and one of a push do not count" "$NONE"

base
{ r 107 "$REV" 30:04; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
no "f: only the AI review ran" "$OLD"

base
one_run 102 30:04
jobs 102 0 0
run since-ready 7
since $K "g: the run has no job" 1 "no: run 102 of $CI on $H has no job" "count 102"

# #485: a run that ended before all its jobs were there. Its checks look green.
UNSHOWN="no: run 102 of $CI on $H did not succeed, and no job of it shows that"
ended() { { r 102 "$CI" 30:04 "$H" pull_request completed "$1"; page 1; } > "$D/runs_$H"; } # <conclusion>
for _s in cancelled failure timed_out ''; do
  base
  ended "$_s"
  jobs 102 1 0
  run since-ready 7
  since $K "ae: a run that ended as '$_s' and whose jobs all look well" 1 "$UNSHOWN" "count 102"
done
base
{ r 103 "$CI" 30:06 "$H" pull_request completed failure; r 102 "$CI" 30:04 "$H" pull_request completed cancelled; page 2; } > "$D/runs_$H"
jobs 103 3 1
run since-ready 7
since $K "ae: not only the newest run since ready" 1 "$UNSHOWN" "count 103" "count 102"
base
{ r 103 "$CI" 30:06; r 102 "$CI" 30:04 "$H" pull_request completed cancelled; page 2; } > "$D/runs_$H"
run since-ready 7
since $K "ah: a later run that succeeded does not make up for it: it can be a draft's" 1 "$UNSHOWN" "count 103" "count 102"
base
{ r 102 "$CI" 30:04 "$H" pull_request completed cancelled; r 101 "$CI" 30:03; page 2; } > "$D/runs_$H"
run since-ready 7
since $K "ah: nor does an earlier run that succeeded" 1 "$UNSHOWN" "count 102"
base
both with_lint
{ r 104 "$LINT" 30:06; r 102 "$CI" 30:04 "$H" pull_request completed cancelled; page 2; } > "$D/runs_$H"
run since-ready 7
since $K "ah: nor does a later run of another workflow" 1 "$UNSHOWN" "count 102"
base
ended failure
printf '120\t0\n120\t1\n' > "$D/count_102"
run since-ready 7
since $K "ai: the failed job is on the second page of jobs" 0 "yes: $CI run 102 on $H since $S" "count 102"
base
ended cancelled
jobs 102 3 1
run since-ready 7
since $K "af: a cancelled run with a cancelled job counts: its check shows it" 0 "yes: $CI run 102 on $H since $S" "count 102"
for _s in success skipped neutral; do
  base
  ended "$_s"
  jobs 102 2 0
  run since-ready 7
  since $K "ag: a run that ended as '$_s' counts" 0 "yes: $CI run 102 on $H since $S" "count 102"
done

# A push just before ready: the draft's run 103 started last and has its two jobs.
base
{ r 103 "$CI" 30:06; r 102 "$CI" 30:04; r 101 "$CI" 05:00; page 3; } > "$D/runs_$H"
jobs 103 2 0
jobs 102 0 0
run since-ready 7
since $K "g: an older run since ready has no job" 1 "no: run 102 of $CI on $H has no job" "count 103" "count 102"
jobs 102 3 0
rm -f "$D/log"
run since-ready 7
since $K "g: every run since ready has jobs, and the one before is not asked" 0 "yes: $CI run 103 on $H since $S" "count 103" "count 102"

base
both with_lint
{ r 104 "$LINT" 30:05; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
no "h: one of two workflows ran only before ready" "$OLD"

base
both with_lint
no "i: two workflows listen and neither ran" "no: no run of $CI, $LINT on $H"

base
ready true 00:00 30:00
one_run 102 30:04
run since-ready 7
expect $K "j: a draft, nothing more is read" 1 "no: the pull request is a draft" "" "ready 7"

unclear() { # <case> <line...>: ci.yml with these lines listens
  _case=$1
  shift
  base
  both lines ci.yml "$@"
  no "k: $_case" "$NONE"
}
unclear "a flow mapping" 'on: {pull_request: {types: [ready_for_review]}}'
unclear "JSON" '{"on": {"pull_request": {"types": ["ready_for_review"]}}}'
unclear "the word in a condition" 'on: [pull_request]' "    if: github.event.action == 'ready_for_review'"
unclear "a quote before the #" 'on:' '  pull_request:' '    types: ["opened"] # not ready_for_review'

# A run since ready that has not finished: no count of jobs.
open() { r "$1" "${4-$CI}" "$2" "$H" pull_request "$3"; } # <id> <mm:ss> <status> [path]
OPEN102="no: run 102 of $CI on $H has not finished"

base
{ open 102 30:04 in_progress; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
no "v: the run since ready is in progress" "$OPEN102"
for _s in queued waiting requested pending Completed ''; do
  base
  { open 102 30:04 "$_s"; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
  no "w: a run with the status '$_s'" "$OPEN102"
done

base
{ r 103 "$CI" 30:06; open 102 30:04 in_progress; page 2; } > "$D/runs_$H"
no "x: not only the newest run since ready" "$OPEN102"

base
{ open 102 30:04 queued; page 1; } > "$D/runs_$H"
jobs 102 0 0
no "y: not finished is said before no job" "$OPEN102"

base
both with_lint
{ r 102 "$CI" 30:04; open 104 30:05 in_progress "$LINT"; page 2; } > "$D/runs_$H"
no "z: the run of the second workflow that listens" "no: run 104 of $LINT on $H has not finished"

base
both with_lint
{ open 102 30:04 in_progress; r 101 "$LINT" 05:00; page 2; } > "$D/runs_$H"
no "aa: a workflow that ran only before ready is said first" "no: run 101, the newest of $LINT on $H, is from before $S"

base
{ open 102 30:04 in_progress "$CI@refs/heads/x"; page 1; } > "$D/runs_$H"
no "ab: a path with a ref is said without it" "$OPEN102"

# Trial break: with run 102 in progress, case j of SKILL-7.15 must no longer hold.
base
{ open 102 30:04 in_progress; r 101 "$CI" 05:00; page 2; } > "$D/runs_$H"
run since-ready 7
differs 0 "$YES" "" "$SINCE" "count 102"
if [ -n "$WHY" ]; then
  report $K "trial break: the yes does not hold with run 102 in progress" ""
else
  report $K "trial break: the yes does not hold with run 102 in progress" "  it still holds"
fi

# Not applicable: exit 0, and no runs call.
not_applicable() { # <case>
  run since-ready 7
  expect $K "$1" 0 "$NA" "" "ready 7" "workflows $H" "workflows $B"
}
plain_yml() { off ci.yml; on claude-code-review.yml; }
plain_yaml() { off ci.yml; on claude-code-review.yaml; }
base
both plain_yml
not_applicable "l: only the AI review (.yml) listens"
base
both plain_yaml
not_applicable "l: only the AI review (.yaml) listens"

base
both lines ci.yml '# ready_for_review' '  # ready_for_review' 'on:' '  pull_request: # and ready_for_review'
not_applicable "m: the word only in comments"

base
both lines label.yml 'on:' '  pull_request_target:' '    types: [ready_for_review]' \
  '  pull_request_review:' '    if: github.event.pull_request.draft == false'
not_applicable "n: other events and github.event.pull_request are not pull_request"

base
both :
not_applicable "o: no workflow folder"

# Failed reads: exit 3, nothing on standard output, nothing asked after it.
no_read() { # <case> <what> <call...>
  _case=$1
  _what=$2
  shift 2
  run since-ready 7
  expect $K "$_case" 3 "" "ci.sh: could not read $_what" "$@"
}

PR="pull request #7"
base
exits ready_7 1
no_read "p: the read of the pull request fails" "$PR" "ready 7"
base
: > "$D/ready_7"
no_read "p: no output for the pull request" "$PR" "ready 7"
base
printf 'false\t%s\t%s\t%s\n' "${P}00:00Z" "$S" "$H" > "$D/ready_7"
no_read "p: a row of four fields" "$PR" "ready 7"
base
ready false 00:00 30:00 main
no_read "p: a head that is no sha" "$PR" "ready 7"
base
ready null 00:00 30:00
no_read "p: isDraft is null" "$PR" "ready 7"

AT_H="the workflow files at $H"
base
two_runs
exits "workflows_$H" 1
no_read "q: the read of the head's workflows fails after whole rows" "$AT_H" "ready 7" "workflows $H"
base
two_runs
usual > "$D/workflows_$H"
no_read "q: no end row" "$AT_H" "ready 7" "workflows $H"
unread() { printf 'unread\tci.yml\n'; }
base
two_runs
wf "$H" unread
no_read "q: a workflow file without its whole text" "$AT_H" "ready 7" "workflows $H"

base
two_runs
exits "workflows_$B" 1
no_read "r: the read of the base's workflows fails" "the workflow files at $B" \
  "ready 7" "workflows $H" "workflows $B"

no_runs() { no_read "$1" "the runs on $H" "ready 7" "workflows $H" "workflows $B" "runs $H"; }
base
two_runs
exits "runs_$H" 1
no_runs "s: the read of the runs fails after the rows of a yes"
base
{ r 102 "$CI" 30:04; r 101 "$CI" 05:00; } > "$D/runs_$H"
no_runs "s: no page row"
base
{ r 102 "$CI" 30:04; page 2; } > "$D/runs_$H"
no_runs "s: fewer runs than the total"
base
{ printf 'run\t102\t%s\t%s\t%s\tpull_request\n' "$CI" "${P}30:04Z" "$H"; page 1; } > "$D/runs_$H"
no_runs "ac: a run row without a status"

no_count() {
  no_read "$1" "the jobs of run 102" "ready 7" "workflows $H" "workflows $B" "runs $H" "count 102"
}
base
one_run 102 30:04
exits count_102 1
no_count "t: the count of the jobs fails"
base
one_run 102 30:04
: > "$D/count_102"
no_count "t: no output for the count"
base
one_run 102 30:04
echo 3 > "$D/count_102"
no_count "t: the count without the jobs that show a problem"

base
two_runs
OLD_PATH=$PATH
PATH="$T/badawk:$PATH"
run since-ready 7
PATH=$OLD_PATH
expect $K "u: awk fails" 3 "" "ci.sh: unexpected answer from gh" "ready 7"

usage_cases $K usage since-ready

# --- The filters of the script, with jq -------------------------------------

# rows <id> <case> <call file>: the rows the script's filter made are those in
# $T/want.
rows() {
  slurp "$T/want"
  _want=$TEXT
  slurp "$D/$3.rows"
  _why=""
  [ "$TEXT" = "$_want" ] || _why="  rows:$NL$TEXT  wanted:$NL$_want"
  report "$1" "$2" "$_why"
}

pr_json() { # <isDraft> <events>
  printf '{"data":{"repository":{"pullRequest":{"isDraft":%s,"createdAt":"%s","headRefOid":"%s","baseRef":{"target":{"oid":"%s"}},"timelineItems":{"nodes":[%s]}}}}}\n' \
    "$1" "${P}00:00Z" "$H" "$B" "$2" > "$D/ready_7.json"
}
repo_json() { # <commit> <dir>: the answer for the head's workflows
  printf '{"data":{"repository":{"commit":%s,"dir":%s}}}\n' "$1" "$2" > "$D/workflows_$H.json"
}
COMMIT='{"__typename":"Commit"}'
blob() { # <name> <text, as JSON> <isTruncated>
  printf '{"name":"%s","type":"blob","object":{"text":%s,"isTruncated":%s}}' "$1" "$2" "$3"
}

filters() {
  K=SKILL-7.15

  base
  two_runs
  pr_json false ""
  run since-ready 7
  printf 'false\t%s\t-\t%s\t%s\n' "${P}00:00Z" "$H" "$B" > "$T/want"
  rows $K "filter: no event gives -" ready_7

  base
  two_runs
  pr_json false "{\"createdAt\":\"$S\"},{\"createdAt\":\"${P}20:00Z\"}"
  run since-ready 7
  printf 'false\t%s\t%s\t%s\t%s\n' "${P}00:00Z" "$S" "$H" "$B" > "$T/want"
  rows $K "filter: two events give the later time" ready_7

  base
  pr_json true ""
  run since-ready 7
  printf 'true\t%s\t-\t%s\t%s\n' "${P}00:00Z" "$H" "$B" > "$T/want"
  rows $K "filter: a draft gives true" ready_7

  base
  two_runs
  repo_json "$COMMIT" "{\"entries\":[$(blob ci.yml '"on:\r\n\tpull_request:\r\n"' false),$(blob README.md '"x"' false),{\"name\":\"old.yml\",\"type\":\"tree\",\"object\":{}},$(blob b.yaml '"on: push"' false)]}"
  run since-ready 7
  {
    # CR becomes LF, so each CRLF gives a blank line, and the last one one more.
    lines ci.yml 'on:' '' ' pull_request:' '' ''
    lines b.yaml 'on: push'
    echo end
  } > "$T/want"
  rows $K "filter: only the workflow files, without CR or tab" "workflows_$H"

  base
  repo_json "$COMMIT" null
  run since-ready 7
  echo end > "$T/want"
  rows $K "filter: no workflow folder gives end alone" "workflows_$H"

  base
  repo_json null null
  run since-ready 7
  : > "$T/want"
  rows $K "filter: no commit gives no row" "workflows_$H"
  expect $K "filter: no commit is a failed read" 3 "" "ci.sh: could not read the workflow files at $H"

  for _kind in null truncated; do
    base
    if [ "$_kind" = null ]; then
      repo_json "$COMMIT" "{\"entries\":[$(blob ci.yml null false)]}"
    else
      repo_json "$COMMIT" "{\"entries\":[$(blob ci.yml '"on:"' true)]}"
    fi
    run since-ready 7
    printf 'unread\tci.yml\nend\n' > "$T/want"
    rows $K "filter: a $_kind text gives an unread row" "workflows_$H"
  done

  base
  printf '{"total_count":1,"workflow_runs":[{"id":102,"path":"%s","created_at":"%s","head_sha":"%s","event":"pull_request","status":"completed","conclusion":"success"}]}\n' \
    "$CI" "${P}30:04Z" "$H" > "$D/runs_$H.json"
  run since-ready 7
  { r 102 "$CI" 30:04; page 1; } > "$T/want"
  rows $K "filter: a page of runs" "runs_$H"
  expect $K "filter: the rows of the runs are read" 0 "$YES" ""

  base
  one_run 102 30:04
  printf '{"total_count":7,"jobs":[{"conclusion":"success"},{"conclusion":"skipped"},{"conclusion":"neutral"},{"conclusion":null},{"conclusion":"cancelled"},{"conclusion":"failure"},{"conclusion":"timed_out"}]}\n' > "$D/count_102.json"
  run since-ready 7
  printf '7\t3\n' > "$T/want"
  rows $K "filter: the jobs, and those that show a problem" count_102

  K=SKILL-8.17
  base
  printf '{"total_count":1,"workflow_runs":[{"id":102,"path":"%s","created_at":"%s","head_sha":"%s","event":"pull_request","status":null}]}\n' \
    "$CI" "${P}30:04Z" "$H" > "$D/runs_$H.json"
  run since-ready 7
  { r 102 "$CI" 30:04 "$H" pull_request "" ""; page 1; } > "$T/want"
  rows $K "ad: filter: a run without a status gives an empty field" "runs_$H"
  expect $K "ad: that run has not finished" 1 "$OPEN102" ""

  K=SKILL-3.13
  reset
  printf '[{"name":"%s","bucket":"cancel","link":"https://github.com/o/r/actions/runs/201/job/12"},{"name":"ext","bucket":"pass","link":""}]\n' \
    "$W" > "$D/checks_7.json"
  printf '{"total_count":3,"jobs":[{"id":11,"conclusion":"success","steps":[],"name":"%s","run_attempt":2,"started_at":"%s"},{"id":12,"conclusion":"cancelled","steps":null,"name":"%s","run_attempt":2,"started_at":"%s"},{"id":13,"conclusion":null,"steps":[{}],"name":"%s","run_attempt":2,"started_at":"%s"}]}\n' \
    "$L" "${P}20:00Z" "$W" "${P}20:00Z" "$M" "${P}20:00Z" > "$D/jobs_201.json"
  run rerun 7
  { c cancel 201/12 "$W"; printf 'check\tpass\t\text\nend\n'; } > "$T/want"
  rows $K "filter: checks, one with an empty link" checks_7
  { j 11 success 0 "$L"; j 12 cancelled 0 "$W"; j 13 '' 1 "$M"; page 3; } > "$T/want"
  rows $K "filter: jobs without steps or conclusion" jobs_201
  expect $K "filter: those rows are read" 0 "$LINE12" ""
}

# Gimli's own ci.yml: the draft's run has a group of its own, so it never cancels
# the run of the ready pull request.
K=SKILL-3.17
YML=$HERE/../../.github/workflows/ci.yml
in_yml() { # <case> <fixed text>
  if grep -q -F -- "$2" "$YML"; then
    PASS=$((PASS + 1)); echo "ok text $K: $1"
  else
    FAIL=$((FAIL + 1)); echo "FAIL text $K: $1"
  fi
}
in_yml "ci.yml: a draft's run cannot cancel a full one" \
  "group: ci-\${{ github.ref }}-\${{ github.event.pull_request.draft && 'draft' || 'full' }}"

if command -v jq > /dev/null 2>&1; then
  filters
else
  echo "skip: jq is not installed, the filter cases did not run"
fi

echo "ci_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
