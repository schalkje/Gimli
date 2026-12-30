#!/usr/bin/env sh
# Choose the systems the job "trace" of .github/workflows/ci.yml runs on: its job
# "systems" runs this script and gives the list to the matrix.
#
#   ci-systems.sh <event> <draft> <head>
#
#   <event>  github.event_name
#   <draft>  github.event.pull_request.draft: true or false, empty on a push
#   <head>   github.event.pull_request.head.sha, empty on a push; not
#            GITHUB_SHA, which is the merge commit
#
# Prints one line, a JSON list in the order ubuntu, macos, windows. An event that
# is no pull_request: all three. A draft: Linux and Windows. A ready pull request:
# the systems that have not passed on the head commit, "[]" when all three have. A
# system has passed when the pull_request runs of ci.yml on that commit have a job
# "trace (<system>)" and every such job, of every attempt, has the result success.
# A success counts for 24 hours after its run was created: a run tests the head merged
# with the base of that moment, and the base moves on.
# What cannot be read, or a job that is not known, gives all three.
#
# Only reads, with gh, and only for a ready pull request. Standard error says which
# systems are left out, or why all three run. In Actions, GITHUB_RUN_ID and
# GITHUB_RUN_ATTEMPT say which run asks: its first attempt has no result yet.
#
# Exit 0: the list is printed, also after a failed read. Exit 2: usage error.
# Exit 3: lib.sh is not next to the script, or the list cannot be written.
# See scripts/README.md.

# No set -e: a failed read must give all three systems, never end the script.
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "ci-systems.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

# Bytes, not characters: the ranges below mean ASCII.
LC_ALL=C
export LC_ALL

NL='
'
TAB=$(printf '\t')

ALL='["ubuntu-latest", "macos-latest", "windows-latest"]'
DRAFT='["ubuntu-latest", "windows-latest"]'

# --- What gh asks -----------------------------------------------------------

# The filters only make rows, with a TAB between the fields; the rules on them
# are in awk below. @tsv escapes a TAB or newline inside a field, so no name can
# make a field or a row of its own.
FILTER_RUNS='(.workflow_runs[] | ["run", .id, .head_sha, .event,
  (if now - (.created_at | fromdate) < 86400 then "recent" else "old" end)] | @tsv),
(["page", .total_count] | @tsv)'
FILTER_JOBS='(.jobs[] | ["job", .name, .conclusion] | @tsv),
(["page", .total_count] | @tsv)'

# --- The rules --------------------------------------------------------------

# Input: the rows of every read so far, each read after a line "read <query>
# <which>". The variable "prog" is the name of the script, "head" the head commit,
# and "self" the run that asks, when it has no result yet. The rows are judged after
# each read, so that nothing is asked after a read that decides.
#
# The exit status is the verdict. None is one that a failing awk gives, or one
# that did nothing:
#    9 go on; stdout has, after the runs, the IDs of those to read, and after the
#      jobs of a run the list so far, then what to say per system it leaves out
#   10 the last read has a job that is not known; its name is on stdout
#   11 the last read was not whole
RULES='
function is_number(s) { return s ~ /^[0-9]+$/ }
function is_sha(s) { return (length(s) == 40 || length(s) == 64) && s !~ /[^0-9a-f]/ }

# What one job says. A run that had no system to run has its job "trace" skipped,
# under the name that is not filled in.
function read_job(name, conclusion,   i) {
  for (i = 1; i <= systems; i++) {
    if (name != "trace (" os[i] ")") continue
    if (conclusion != "success") kept[i] = 1
    else if (!(which in old)) passed[i] = 1
    return
  }
  if (name == "Gimli systems" || name == "Gimli systems (draft)") return
  if ((name == "trace (${{ matrix.os }})" || name == "trace") && conclusion == "skipped") return
  if (!strange) { strange = 1; stranger = name }
}

function choose(   i, list, left) {
  for (i = 1; i <= systems; i++) {
    if ((i in passed) && !(i in kept)) left = left "\n" prog ": " os[i] " passed on " head "; left out"
    else list = list (list == "" ? "" : ", ") "\"" os[i] "\""
  }
  print "[" list "]" left
}

function verdict(   i) {
  if (broken || unfinished || rows < total + 0) return 11
  if (strange) { print stranger; return 10 }
  if (query == "runs") for (i = 1; i <= runs; i++) print run_id[i]
  else choose()
  return 9
}

BEGIN {
  FS = "\t"
  systems = split("ubuntu-latest macos-latest windows-latest", os, " ")
}

# gh can end its lines with a CR on Windows.
{ sub(/\r$/, "") }

$1 == "read" && NF == 3 {
  query = $2; which = $3 ""
  unfinished = 1; rows = 0; total = 0
  next
}

# The last row of a page. A row after it is of a next page, which has its own.
$1 == "page" && NF == 2 && is_number($2) { total = $2; unfinished = 0; next }

{ unfinished = 1; rows++ }

query == "runs" && $1 == "run" && NF == 5 && is_number($2) && is_sha($3) && $4 != "" && $5 ~ /^(recent|old)$/ {
  # As text: awk compares long numbers with a loss.
  if ($5 == "old") old[$2 ""]
  if ($3 == head "" && $4 == "pull_request" && $2 "" != self "") run_id[++runs] = $2
  next
}
query == "jobs" && $1 == "job" && NF == 3 && $2 != "" { read_job($2 "", $3 ""); next }
{ broken = 1 }

END { exit verdict() }
'

# --- Helpers ----------------------------------------------------------------

# give <list>: print the list, and end.
give() {
  printf '%s\n' "$1" || exit 3
  exit 0
}

# all_because <why>: all three systems, with the reason on standard error.
all_because() {
  printf '%s: %s; all three systems run\n' "$PROG" "$1" >&2
  give "$ALL"
}

# fetch <what> <query> <which> <address> <filter>: add the rows of this read to ROWS
# and judge them. On "go on" it sets OUT and returns; every other verdict ends the
# script with all three systems. ROWS can be too long for an argument, so it only
# goes through a pipe.
ROWS=""
fetch() {
  _rows=$(gh api --paginate "$4" --jq "$5") || all_because "could not read $1"
  ROWS="${ROWS}read$TAB$2$TAB$3$NL$_rows$NL"
  OUT=$(printf '%s' "$ROWS" 2>/dev/null | awk -v prog="$PROG" -v head="$HEAD" -v self="$SELF" "$RULES")
  case $? in
    9) return 0 ;;
    10) all_because "run $3 has a job that is not known: $OUT" ;;
    11) all_because "could not read $1" ;;
    *) all_because "unexpected answer from gh" ;;
  esac
}

# --- The choice -------------------------------------------------------------

[ $# -eq 3 ] || usage >&2
HEAD=$3

[ "$1" = pull_request ] || give "$ALL"
case "$2" in
  true) give "$DRAFT" ;;
  false) ;;
  *) all_because "draft is neither true nor false: '$2'" ;;
esac
case "${#HEAD}:$HEAD" in
  *:*[!0-9a-f]*) _sha="" ;;
  40:*|64:*) _sha=1 ;;
  *) _sha="" ;;
esac
[ -n "$_sha" ] || all_because "the head commit is no sha: '$HEAD'"

# The first attempt of the run that asks has no "trace" job yet. A later attempt has
# those of the attempts before it.
SELF=""
[ "${GITHUB_RUN_ATTEMPT:-}" != 1 ] || SELF=${GITHUB_RUN_ID:-}

fetch "the runs on $HEAD" runs "$HEAD" \
  "repos/{owner}/{repo}/actions/workflows/ci.yml/runs?head_sha=$HEAD&event=pull_request&per_page=100" \
  "$FILTER_RUNS"
[ -n "$OUT" ] || give "$ALL"
for _id in $OUT; do
  fetch "the jobs of run $_id" jobs "$_id" \
    "repos/{owner}/{repo}/actions/runs/$_id/jobs?filter=all&per_page=100" "$FILTER_JOBS"
done

# The last answer has seen every run: the list, then a line per system left out.
LIST=${OUT%%"$NL"*}
[ "$LIST" = "$OUT" ] || printf '%s\n' "${OUT#*"$NL"}" >&2
give "$LIST"
