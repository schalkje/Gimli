#!/usr/bin/env sh
# Test ci-systems.sh, which chooses the systems the job "trace" of ci.yml runs on,
# and that ci.yml calls it; and the steps of that job, which choose the tests.
#
#   sh scripts/tests/ci_systems_test.sh
#
# Covers the cases of docs/changes/434-skip-passed-systems/test-design.md for this
# file: those of SKILL-3.17 and SKILL-7.15, less macOS, which #485 took out: where
# that design wants a macOS job, such as in case l, these want Linux and Windows. The script runs against a stub named gh
# in a temporary directory, so no network and no real gh is used. The stub prints
# recorded rows; where jq is installed, the filter cases make it run the script's own
# filters on the JSON below instead. The cases do not prove a scenario, only the runs
# do, so the lines start "ok text".
#
# Covers too the cases of docs/changes/492-short-path/test-design.md for SKILL-15.9 and
# SKILL-15.10, which do prove those scenarios. They take the script of a step out of
# ci.yml and run it as Actions does, in a small repository with the real short-path.sh
# and trace.sh.
#
# The groups of cases run side by side, because starting a process is slow on Windows.
# Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../ci-systems.sh
NL='
'

# The tests run in Actions too, which sets the first two. trace.sh sets the third, and
# refuses to run the tests of the small repository while it is there. With the last,
# those tests would not note their names in a fixed order.
unset GITHUB_RUN_ID GITHUB_RUN_ATTEMPT TRACE_RUNNING TRACE_JOBS

# --- The stub gh ------------------------------------------------------------

TOP=$(mktemp -d)
trap 'wait; rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$TOP/bin" "$TOP/badawk"

# A checkout on Windows can give ci.yml carriage returns.
YML=$TOP/ci.yml
tr -d '\r' < "$HERE/../../.github/workflows/ci.yml" > "$YML"

# One line in the log per call; the file of that name is the answer. A call that
# ci-systems.sh must not make exits 97.
cat > "$TOP/bin/gh" <<'STUB'
#!/bin/sh
bad() { printf 'unknown call: %s\n' "$*" >> "$STUB_DIR/log"; exit 97; }
[ $# -eq 5 ] && [ "$1 $2 $4" = "api --paginate --jq" ] || bad "$@"
case $3 in
  "repos/{owner}/{repo}/actions/workflows/ci.yml/runs?head_sha="*"&event=pull_request&per_page=100")
    id=${3#*head_sha=}
    id=${id%%"&"*}
    call=runs ;;
  "repos/{owner}/{repo}/actions/runs/"*"/jobs?filter=all&per_page=100")
    id=${3%/jobs*}
    id=${id##*/}
    call=jobs ;;
  *) bad "$@" ;;
esac
printf '%s\n' "$call $id" >> "$STUB_DIR/log"
name=${call}_$id
rc=0
if [ -f "$STUB_DIR/$name.json" ]; then
  jq -r "$5" "$STUB_DIR/$name.json" > "$STUB_DIR/$name.raw" || exit 1
  tr -d '\r' < "$STUB_DIR/$name.raw" > "$STUB_DIR/$name.rows"
  cat "$STUB_DIR/$name.rows"
elif [ -f "$STUB_DIR/$name" ]; then
  # Not cat: every process start costs on Windows.
  while IFS= read -r line; do printf '%s\n' "$line"; done < "$STUB_DIR/$name"
else
  rc=1
fi
if [ -f "$STUB_DIR/$name.err" ]; then
  read -r line < "$STUB_DIR/$name.err"
  printf '%s\n' "$line" >&2
fi
if [ -f "$STUB_DIR/$name.rc" ]; then read -r rc < "$STUB_DIR/$name.rc"; fi
exit "$rc"
STUB
printf '#!/bin/sh\nexit 1\n' > "$TOP/badawk/awk"
chmod 755 "$TOP/bin/gh" "$TOP/badawk/awk"

PATH="$TOP/bin:$PATH"
export PATH
STUB_DIR=$TOP
export STUB_DIR

gh probe > /dev/null 2>&1
if [ "$(cat "$TOP/log" 2>/dev/null)" != "unknown call: probe" ]; then
  echo "FAIL ci_systems_test: the gh stub is not the first gh on PATH"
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

run() { # <argument of ci-systems.sh...>
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}
ready() { run pull_request false "$H"; }

# LEAD is "text " for a case that does not prove its scenario, empty for one that does.
LEAD='text '
report() { # <case> <what differs, empty for a pass>
  if [ -z "$2" ]; then
    printf 'ok %s%s: %s\n' "$LEAD" "$K" "$1"
  else
    printf 'FAIL %s%s: %s\n%s\n' "$LEAD" "$K" "$1" "$2"
  fi
}

# same <what> <got> <wanted>: a difference goes to WHY.
same() {
  [ "$2" = "$3" ] || WHY="$WHY  $1: ${2:-(nothing)}$NL  wanted: ${3:-(nothing)}$NL"
}

# differs <status> <stdout> <standard error> [call...]: compare the whole of the last
# run, and say in WHY what is not as expected. No call arguments: no call at all.
differs() {
  WHY=""
  same status "$RC" "$1"
  slurp "$T/out"
  same stdout "$TEXT" "${2:+$2$NL}"
  slurp "$T/err"
  same stderr "$TEXT" "${3:+$3$NL}"
  shift 3
  _want=""
  for _c in "$@"; do _want="$_want$_c$NL"; done
  slurp "$D/log"
  same calls "$TEXT" "$_want"
}

expect() { # <case> <status> <stdout> <standard error> [call...]
  _case=$1
  shift
  differs "$@"
  report "$_case" "$WHY"
}

# --- Rows -------------------------------------------------------------------

H=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
O=cccccccccccccccccccccccccccccccccccccccc
L='trace (ubuntu-latest)'
M='trace (macos-latest)'
W='trace (windows-latest)'
P='trace (${{ matrix.os }})'
ALL='["ubuntu-latest", "windows-latest"]'
WIN='["windows-latest"]'

ME=ci-systems.sh
END='; both systems run'
OUT_L="$ME: ubuntu-latest passed on $H; left out"
OUT_W="$ME: windows-latest passed on $H; left out"
OUT_LW="$OUT_L$NL$OUT_W"
NO_RUNS="$ME: could not read the runs on $H$END"
no_jobs() { echo "$ME: could not read the jobs of run $1$END"; }

reset() { rm -f "$D"/*; }
r() { printf 'run\t%s\t%s\t%s\t%s\n' "$1" "${2-$H}" "${3-pull_request}" "${4-recent}"; } # <id> [head] [event] [age]
j() { printf 'job\t%s\t%s\n' "$1" "$2"; }                              # <name> <conclusion>
ok() { j "$1" success; }                                               # <name>
page() { printf 'page\t%s\n' "$1"; }                                   # <total_count>
base_jobs() { ok 'Gimli systems'; ok "$L"; ok "$W"; }
both() { ok "$L"; ok "$W"; page 2; }

base() {
  reset
  GITHUB_RUN_ID=102
  GITHUB_RUN_ATTEMPT=1
  export GITHUB_RUN_ID GITHUB_RUN_ATTEMPT
  { r 102; r 101; page 2; } > "$D/runs_$H"
  { base_jobs; page 3; } > "$D/jobs_101"
}
# The base fixture with the runs 101 and 100; the case gives the jobs of 100.
earlier() {
  base
  { r 101; r 100; page 2; } > "$D/runs_$H"
}

# --- Before any read --------------------------------------------------------

group_unread() {
  K=SKILL-3.17
  base
  run pull_request true "$H"
  expect "d1: a draft gives Linux and Windows" 0 "$ALL" ""
  run pull_request true ''
  expect "d2: a draft needs no head" 0 "$ALL" ""

  K=SKILL-7.15
  run push '' ''
  expect "b: a push gives both" 0 "$ALL" ""
  run workflow_dispatch false "$H"
  expect "b: another event gives both" 0 "$ALL" ""
  for _draft in '' x; do
    run pull_request "$_draft" "$H"
    expect "c: draft is '$_draft'" 0 "$ALL" "$ME: draft is neither true nor false: '$_draft'$END"
  done
  for _head in '' main "${H#a}" "${H#a}A"; do
    run pull_request false "$_head"
    expect "d: the head is '$_head'" 0 "$ALL" "$ME: the head commit is no sha: '$_head'$END"
  done

  # The header comment, as the script prints it.
  USAGE=""
  { read -r _line
    while IFS= read -r _line; do
      case $_line in
        '# '*) USAGE="$USAGE${_line#"# "}$NL" ;;
        '#'*) USAGE="$USAGE${_line#"#"}$NL" ;;
        *) break ;;
      esac
    done; } < "$SCRIPT"
  USAGE=${USAGE%"$NL"}
  run
  expect "U: no argument" 2 "" "$USAGE"
  run pull_request false
  expect "U: two arguments" 2 "" "$USAGE"
  run pull_request false "$H" x
  expect "U: four arguments" 2 "" "$USAGE"

  { read -r _line; while IFS= read -r _line; do printf '%s\n' "$_line"; done; } < "$SCRIPT" > "$T/$ME"
  sh "$T/$ME" push '' '' > "$T/out" 2> "$T/err"
  RC=$?
  expect "no lib.sh beside the script" 3 "" "$ME: lib.sh not found next to the script"
}

# --- What a job says --------------------------------------------------------

group_passed() {
  K=SKILL-7.15
  base
  ready
  expect "a: Linux and Windows passed, nothing is left" 0 "[]" "$OUT_LW" "runs $H" "jobs 101"

  # Trial break: with Windows failed, case a must no longer hold.
  { ok 'Gimli systems'; ok "$L"; j "$W" failure; page 3; } > "$D/jobs_101"
  rm -f "$D/log"
  ready
  differs 0 "[]" "$OUT_LW" "runs $H" "jobs 101"
  if [ -n "$WHY" ]; then WHY=""; else WHY="  it still holds"; fi
  report "trial break: case a does not hold when Windows failed" "$WHY"

  base
  { r 102; page 1; } > "$D/runs_$H"
  ready
  expect "e: no other run" 0 "$ALL" "" "runs $H"
  base
  page 0 > "$D/runs_$H"
  ready
  expect "f: no run at all" 0 "$ALL" "" "runs $H"
  base
  page 0 > "$D/jobs_101"
  ready
  expect "g: a run without a job" 0 "$ALL" "" "runs $H" "jobs 101"

  earlier
  { ok "$L"; page 1; } > "$D/jobs_101"
  { ok "$W"; page 1; } > "$D/jobs_100"
  ready
  expect "k: passes of two runs count together" 0 "[]" "$OUT_LW" "runs $H" "jobs 101" "jobs 100"
  earlier
  { ok "$M"; page 1; } > "$D/jobs_100"
  ready
  expect "l: an earlier run has a macOS job, which is not known" 0 "$ALL" \
    "$ME: run 100 has a job that is not known: $M$END" "runs $H" "jobs 101" "jobs 100"

  base
  { ok "$L"; ok "$W"; j 'Gimli systems' failure; ok 'Gimli systems (draft)'; j "$P" skipped; j trace skipped; page 6; } > "$D/jobs_101"
  ready
  expect "m: a skipped placeholder and the job systems say nothing" 0 "[]" "$OUT_LW" "runs $H" "jobs 101"
}

group_kept() {
  K=SKILL-7.15
  for _c in failure cancelled skipped timed_out neutral action_required stale startup_failure ''; do
    base
    { ok "$L"; j "$W" "$_c"; page 2; } > "$D/jobs_101"
    ready
    expect "h: Windows has the result '$_c'" 0 "$WIN" "$OUT_L" "runs $H" "jobs 101"
  done
}

group_attempts() {
  K=SKILL-7.15
  for _bad in 100 101; do
    earlier
    { base_jobs; page 3; } > "$D/jobs_100"
    { ok "$L"; j "$W" failure; page 2; } > "$D/jobs_$_bad"
    ready
    expect "i: Windows failed in run $_bad only" 0 "$WIN" "$OUT_L" "runs $H" "jobs 101" "jobs 100"
  done

  j_case() { # <case> <row> <row>
    base
    { printf '%s\n%s\n' "$2" "$3"; page 2; } > "$D/jobs_101"
    ready
    expect "j: $1" 0 "$ALL" "" "runs $H" "jobs 101"
  }
  _pass=$(ok "$W")
  j_case "a failure, then a pass" "$(j "$W" failure)" "$_pass"
  j_case "a cancel, then a pass" "$(j "$W" cancelled)" "$_pass"
  j_case "a pass, then a failure" "$_pass" "$(j "$W" failure)"

  base
  GITHUB_RUN_ATTEMPT=2
  { j "$W" failure; page 1; } > "$D/jobs_102"
  ready
  expect "p: a re-run reads its earlier attempts" 0 "$WIN" "$OUT_L" "runs $H" "jobs 102" "jobs 101"
  { ok "$W"; page 1; } > "$D/jobs_102"
  rm -f "$D/log"
  ready
  expect "q: a re-run leaves out what passed in it" 0 "[]" "$OUT_LW" "runs $H" "jobs 102" "jobs 101"
  GITHUB_RUN_ATTEMPT=1
  unset GITHUB_RUN_ID
  rm -f "$D/log"
  ready
  expect "r: without GITHUB_RUN_ID every run is read" 0 "[]" "$OUT_LW" "runs $H" "jobs 102" "jobs 101"
}

group_unknown() {
  K=SKILL-7.15
  unknown() { # <name> <conclusion>
    base
    { base_jobs; j "$1" "$2"; page 4; } > "$D/jobs_101"
    ready
    expect "n: a job $1 with the result '$2'" 0 "$ALL" \
      "$ME: run 101 has a job that is not known: $1$END" "runs $H" "jobs 101"
  }
  unknown lint success
  unknown review success
  unknown 'trace (ubuntu-24.04)' success
  unknown 'Trace (ubuntu-latest)' success
  unknown "$P" success
  unknown "$P" ''

  earlier
  { base_jobs; ok lint; page 4; } > "$D/jobs_101"
  { base_jobs; page 3; } > "$D/jobs_100"
  ready
  expect "o: nothing is read after a job that is not known" 0 "$ALL" \
    "$ME: run 101 has a job that is not known: lint$END" "runs $H" "jobs 101"

  base
  { r 90 "$O"; r 91 "$H" push; r 102; r 101; page 4; } > "$D/runs_$H"
  both > "$D/jobs_90"
  both > "$D/jobs_91"
  ready
  expect "s: a run of another commit or event is not read" 0 "[]" "$OUT_LW" "runs $H" "jobs 101"

  base
  { r 102; r 101 "$H" pull_request old; page 2; } > "$D/runs_$H"
  ready
  expect "o1: a pass of more than a day ago does not count" 0 "$ALL" "" "runs $H" "jobs 101"
  base
  { r 102; r 101; r 100 "$H" pull_request old; page 3; } > "$D/runs_$H"
  { ok "$L"; j "$W" failure; page 2; } > "$D/jobs_100"
  ready
  expect "o2: an old pass takes nothing from a recent one, an old failure does" 0 "$WIN" "$OUT_L" "runs $H" "jobs 101" "jobs 100"

  base
  { r 102; page 2; r 101; page 2; } > "$D/runs_$H"
  { ok 'Gimli systems'; ok "$L"; page 3; j "$W" failure; page 3; } > "$D/jobs_101"
  ready
  expect "t: the second page counts" 0 "$WIN" "$OUT_L" "runs $H" "jobs 101"
}

# --- A read that fails or is not whole --------------------------------------

group_bad_runs() {
  K=SKILL-7.15
  base
  echo 1 > "$D/runs_$H.rc"
  echo 'HTTP 403' > "$D/runs_$H.err"
  ready
  expect "F1: the read of the runs fails after its rows" 0 "$ALL" "HTTP 403$NL$NO_RUNS" "runs $H"

  bad_runs() { # <case>; the rows are on standard input
    base
    cat > "$D/runs_$H"
    ready
    expect "F2: $1" 0 "$ALL" "$NO_RUNS" "runs $H"
  }
  bad_runs "no output for the runs" < /dev/null
  { r 102; r 101; } | bad_runs "runs without a page row"
  { r 101; page 2; } | bad_runs "fewer runs than the total"
  { r 102; page 2; r 101; } | bad_runs "a run after the last page row"
  { r x; r 101; page 2; } | bad_runs "an id that is no number"
  { r 102 main; r 101; page 2; } | bad_runs "a head that is no sha"
  { printf 'run\t102\t%s\n' "$H"; r 101; page 2; } | bad_runs "a run row of three fields"
  { r 102 "$H" pull_request ''; r 101; page 2; } | bad_runs "a run without an age"

  base
  OLD_PATH=$PATH
  PATH="$TOP/badawk:$PATH"
  ready
  PATH=$OLD_PATH
  expect "F5: awk fails" 0 "$ALL" "$ME: unexpected answer from gh$END" "runs $H"
}

group_bad_jobs() {
  K=SKILL-7.15
  earlier
  both > "$D/jobs_101"
  both > "$D/jobs_100"
  echo 1 > "$D/jobs_100.rc"
  ready
  expect "F3: the jobs of the second run cannot be read" 0 "$ALL" "$(no_jobs 100)" \
    "runs $H" "jobs 101" "jobs 100"

  bad_jobs() { # <case>; the rows are on standard input
    base
    cat > "$D/jobs_101"
    ready
    expect "F4: $1" 0 "$ALL" "$(no_jobs 101)" "runs $H" "jobs 101"
  }
  { base_jobs; page 4; } | bad_jobs "fewer jobs than the total"
  base_jobs | bad_jobs "jobs without a page row"
  { base_jobs; printf 'job\t%s\n' "$M"; page 4; } | bad_jobs "a job row of two fields"
  { base_jobs; ok ''; page 4; } | bad_jobs "a job without a name"
  bad_jobs "no output for the jobs" < /dev/null
}

# --- The filters of the script, with jq -------------------------------------

rows() { # <case> <call file>: the rows the filter gave are those in $T/want
  WHY=""
  slurp "$T/want"
  _want=$TEXT
  slurp "$D/$2.rows"
  same rows "$TEXT" "$_want"
  report "$1" "$WHY"
}

group_filters() {
  K=SKILL-7.15
  if ! command -v jq > /dev/null 2>&1; then
    echo "skip: jq is not installed, the filter cases did not run"
    return 0
  fi
  json_run() {
    printf '{"id":%s,"head_sha":"%s","event":"pull_request","path":".github/workflows/ci.yml","created_at":"%s"}' \
      "$1" "$H" "${2-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
  }
  json_job() { printf '{"id":1,"name":"%s","conclusion":%s,"steps":[]}' "$1" "$2"; }

  base
  printf '{"total_count":2,"workflow_runs":[%s,%s]}\n' "$(json_run 102)" "$(json_run 101)" > "$D/runs_$H.json"
  printf '{"total_count":3,"jobs":[%s,%s,%s]}\n' "$(json_job 'Gimli systems' '"success"')" \
    "$(json_job "$L" '"success"')" "$(json_job "$W" '"success"')" > "$D/jobs_101.json"
  ready
  { r 102; r 101; page 2; } > "$T/want"
  rows "J1: filter: a page of runs" "runs_$H"
  { base_jobs; page 3; } > "$T/want"
  rows "J1: filter: a page of jobs" jobs_101
  expect "J1: filter: those rows are read" 0 "[]" "$OUT_LW" "runs $H" "jobs 101"

  base
  printf '{"total_count":2,"workflow_runs":[%s,%s]}\n' "$(json_run 102)" \
    "$(json_run 101 2020-01-01T00:00:00Z)" > "$D/runs_$H.json"
  ready
  { r 102; r 101 "$H" pull_request old; page 2; } > "$T/want"
  rows "J3: filter: a run of long ago is old" "runs_$H"

  base
  printf '{"total_count":2,"jobs":[%s,%s]}\n' "$(json_job "$L" '"success"')" \
    "$(json_job "$W" null)" > "$D/jobs_101.json"
  ready
  { ok "$L"; j "$W" ''; page 2; } > "$T/want"
  rows "J2: filter: a job without a result gives an empty field" jobs_101
  expect "J2: filter: that job keeps its system" 0 "$WIN" "$OUT_L" "runs $H" "jobs 101"
}

# --- The text of ci.yml -----------------------------------------------------

group_yml() {
  K=SKILL-7.15
  slurp "$YML"
  YML_TEXT=$TEXT
  has() { # <case> <fixed text> [what to call it]
    case $YML_TEXT in
      *"$2"*) report "$1: ci.yml has ${3:-$2}" "" ;;
      *) report "$1: ci.yml has ${3:-$2}" "  it is not there" ;;
    esac
  }
  has_not() { # <case> <fixed text>
    case $YML_TEXT in
      *"$2"*) report "$1: ci.yml has no $2" "  it is there" ;;
      '') report "$1: ci.yml has no $2" "  the file cannot be read" ;;
      *) report "$1: ci.yml has no $2" "" ;;
    esac
  }
  counts() { # <case> <number of lines> <pattern for grep>
    WHY=""
    same lines "$(($(grep -c -- "$3" "$YML")))" "$2"
    report "$1: ci.yml has $2 of '$3'" "$WHY"
  }
  has y1 'os=$(sh scripts/ci-systems.sh "$EVENT" "$DRAFT" "$HEAD_SHA")'
  has y1 'echo "os=$os" >> "$GITHUB_OUTPUT"'
  has y2 'GH_TOKEN: ${{ github.token }}'
  has y2 'EVENT: ${{ github.event_name }}'
  has y2 'DRAFT: ${{ github.event.pull_request.draft }}'
  has y2 'HEAD_SHA: ${{ github.event.pull_request.head.sha }}'
  has y3 'needs: systems'
  has y6 "name: Gimli systems\${{ github.event.pull_request.draft && ' (draft)' || '' }}"
  has y3 "if: needs.systems.outputs.os != '[]'"
  has y3 'os: ${{ fromJSON(needs.systems.outputs.os) }}'
  counts y4 1 '^      actions: read'
  counts y4 1 'GH_TOKEN:'
  counts y4 2 'persist-credentials: false'
  has_not y5 'always()'
  has_not y5 "github.event.pull_request.draft && '["

  LEAD=""
  K=SKILL-15.9
  counts i 1 'fetch-depth: 2$'
  counts i 1 'runner[.]os'
  counts i 2 'EVENT: ${{ github.event_name }}$'
  has i 'name: trace (${{ matrix.os }})'
  has i "- name: $STEP_TRACE$NL        id: trace$NL        env:$NL          EVENT: \${{ github.event_name }}$NL          TRACE_JOBS: 4$NL        run: |$NL" \
    "the step with id: trace, EVENT and TRACE_JOBS"
  K=SKILL-15.10
  has d "- name: $STEP_WITHOUT$NL        if: runner.os == 'Linux' && steps.trace.outputs.part == 'all'$NL        env:$NL          TRACE_JOBS: 4$NL        run: |$NL" \
    "the step with if: runner.os == 'Linux' && steps.trace.outputs.part == 'all', and TRACE_JOBS"
}

# --- The steps of the job trace ----------------------------------------------

STEP_TRACE='Run the tests and the traceability check'
STEP_WITHOUT='Run the tests that read no documents without them'

# step <name>: the script of that step in ci.yml. Fails when there is none.
step() {
  awk -v name="$1" '
    /^      - / { mine = ($0 == "      - name: " name); block = 0; next }
    mine && $0 == "        run: |" { block = 1; next }
    block && /^          / { print substr($0, 11); found = 1; next }
    block && /[^ ]/ { block = 0 }
    END { exit !found }
  ' "$YML"
}

commit() { # <branch> <first parent> [second parent]: for git fast-import
  printf 'commit refs/heads/%s\ncommitter t <t@example.com> 1700000000 +0000\ndata 1\nc\n' "$1"
  printf 'from refs/heads/%s\n' "$2"
  [ $# -eq 2 ] || printf 'merge refs/heads/%s\n' "$3"
}
document() { printf 'M 100644 inline docs/a.md\ndata 2\nA\n\n'; }
script() { printf 'M 100644 inline scripts/x.sh\ndata 7\necho y\n\n'; }

# The small repository, in $TOP/repo. The branch "main" has every file; each other
# branch ends in a commit that a case puts HEAD on. The files on disk stay those of
# main: the first step judges commits, and both run the files.
fixture() {
  GIT_CONFIG_GLOBAL=$TOP/gitconfig
  GIT_CONFIG_NOSYSTEM=1
  export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
  printf '[user]\n\tname = t\n\temail = t@example.com\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"
  step "$STEP_TRACE" > "$TOP/trace.step" || { echo "no step: $STEP_TRACE"; return 1; }
  step "$STEP_WITHOUT" > "$TOP/without.step" || { echo "no step: $STEP_WITHOUT"; return 1; }
  mkdir -p "$TOP/repo/scripts/tests" "$TOP/repo/docs/specs/x" || return 1
  cp "$HERE/../short-path.sh" "$HERE/../trace.sh" "$HERE/../lib.sh" "$TOP/repo/scripts/" || return 1
  (
    cd "$TOP/repo" || exit 1
    echo '# Read me' > README.md
    echo a > docs/a.md
    echo b > 'docs/b c.md'
    echo 'echo x' > scripts/x.sh
    printf '#### Scenario %s: one\n\nText.\n\n' X-1.1 X-1.2 > docs/specs/x/spec.md
    # printf writes the marker, so that this file does not have it as a line.
    printf '%s\n' '# trace: reads documents' 'echo doc_test.sh >> "$RAN"' \
      '[ -f docs/a.md ] || exit 1' 'echo "ok X-1.1: a"' 'exit "${DOC_RC:-0}"' > scripts/tests/doc_test.sh
    printf '%s\n' 'echo other_test.sh >> "$RAN"' 'echo "ok X-1.2: b"' > scripts/tests/other_test.sh
    git init -q --template= . && git add . && git commit -q -m main || exit 1
    {
      commit pr main; document
      commit code pr; script
      commit later main; script
      commit merge_pr main pr; document
      commit merge_code main code; document; script
      commit merge_later later pr; document
      commit no_merge later; document
    } | git fast-import --quiet
  )
}

# act <file with the script of a step> <branch> [event]: run it on that commit in $R,
# as Actions does. The tests note their names in $D/ran.
act() {
  : > "$D/ran"
  : > "$D/output"
  printf 'ref: refs/heads/%s\n' "$2" > "$R/.git/HEAD"
  (
    cd "$R" || exit 99
    RAN=$D/ran GITHUB_OUTPUT=$D/output EVENT=${3-pull_request}
    export RAN GITHUB_OUTPUT EVENT
    exec bash --noprofile --norc -eo pipefail "$1"
  ) > "$T/out" 2> "$T/err"
  RC=$?
}

# acted <case> <status> <stdout> <part, or empty> [test file that ran...]
acted() {
  _case=$1
  WHY=""
  same status "$RC" "$2"
  slurp "$T/out"
  same stdout "$TEXT" "$3$NL"
  slurp "$D/output"
  same output "$TEXT" "${4:+part=$4$NL}"
  shift 4
  _want=""
  for _c in "$@"; do _want="$_want$_c$NL"; done
  slurp "$D/ran"
  same "tests that ran" "$TEXT" "$_want"
  if [ -n "$WHY" ]; then slurp "$T/err"; WHY="$WHY  stderr: $TEXT"; fi
  report "$_case" "$WHY"
}

group_step_trace() {
  LEAD=""
  K=SKILL-15.9
  R=$T/repo
  cp -R "$TOP/repo" "$R"
  _s=$TOP/trace.step
  _documents="short: 1 documents${NL}X-1.1 tested doc_test.sh${NL}X-1.2 not-run -"
  _all="X-1.1 tested doc_test.sh${NL}X-1.2 tested other_test.sh"

  act "$_s" merge_pr
  acted "a, a pull request of documents runs the tests that read them" 0 "$_documents" documents doc_test.sh
  act "$_s" merge_code
  acted "b, a pull request that also edits a script runs every test" 0 \
    "full: scripts/x.sh: not an .md file$NL$_all" all doc_test.sh other_test.sh
  act "$_s" merge_pr push
  acted "c, a push runs every test" 0 "$_all" all doc_test.sh other_test.sh
  act "$_s" merge_later
  acted "d, a later commit on the base does not count" 0 "$_documents" documents doc_test.sh
  act "$_s" no_merge
  acted "e, a commit that is no merge runs every test" 0 "$_all" all doc_test.sh other_test.sh

  DOC_RC=1
  export DOC_RC
  act "$_s" merge_pr
  unset DOC_RC
  acted "h, a failing test that reads documents fails the step" 1 \
    "short: 1 documents${NL}X-1.1 failing doc_test.sh${NL}X-1.2 not-run -" documents doc_test.sh

  git -C "$R" rev-parse refs/heads/merge_pr > "$R/.git/shallow"
  act "$_s" merge_pr
  acted "f, without the parents every test runs" 0 "$_all" all doc_test.sh other_test.sh
  rm "$R/.git/shallow"

  echo 'exit 3' > "$R/scripts/short-path.sh"
  act "$_s" merge_pr
  acted "g, when short-path.sh fails every test runs" 0 "$_all" all doc_test.sh other_test.sh
}

group_step_without() {
  LEAD=""
  K=SKILL-15.10
  _s=$TOP/without.step
  there() { # <file> <yes or no>: whether it is there; a difference goes to WHY
    if [ -e "$R/$1" ]; then same "$1 is there" yes "$2"; else same "$1 is there" no "$2"; fi
  }

  R=$T/a
  cp -R "$TOP/repo" "$R"
  echo '[ -f docs/a.md ]' >> "$R/scripts/tests/other_test.sh"
  act "$_s" main push
  WHY=""
  same status "$RC" 1
  slurp "$T/err"
  case "$NL$TEXT" in
    *"${NL}trace.sh: other_test.sh exited 1$NL"*) ;;
    *) WHY="$WHY  the test is not named: $TEXT" ;;
  esac
  report "a, a test that needs a document and does not say so is named" "$WHY"

  R=$T/b
  cp -R "$TOP/repo" "$R"
  act "$_s" main push
  acted "b, the other tests pass without the documents" 0 \
    "X-1.1 not-run -${NL}X-1.2 tested other_test.sh" "" other_test.sh
  WHY=""
  there README.md no
  there docs/a.md no
  there 'docs/b c.md' no
  there docs/specs/x/spec.md yes
  report "b, only the documents that qualify are gone" "$WHY"

  R=$T/c
  cp -R "$TOP/repo" "$R"
  for _c in 'echo docs/a.md; exit 3' 'exit 0'; do
    echo "$_c" > "$R/scripts/short-path.sh"
    act "$_s" main push
    WHY=""
    [ "$RC" -ne 0 ] || WHY="  the step passed$NL"
    slurp "$D/ran"
    same "tests that ran" "$TEXT" ""
    there docs/a.md yes
    report "c, no list fails the step: short-path.sh is '$_c'" "$WHY"
  done
}

# --- Run the groups ---------------------------------------------------------

fixture > "$TOP/fixture" 2>&1 || {
  echo "FAIL ci_systems_test: could not make the small repository"
  cat "$TOP/fixture"
  exit 1
}

GROUPS_="unread passed kept attempts unknown bad_runs bad_jobs filters yml step_trace step_without"
for _g in $GROUPS_; do
  (
    trap - EXIT
    T=$TOP/$_g
    D=$T/case
    STUB_DIR=$D
    export STUB_DIR
    mkdir "$T" "$D"
    "group_$_g"
    echo done > "$T/done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g/done" ] || echo "FAIL ci_systems_test: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(($(grep -c '^ok ' "$TOP/all")))
FAIL=$(($(grep -c '^FAIL ' "$TOP/all")))
echo "ci_systems_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
