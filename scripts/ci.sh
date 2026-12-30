#!/usr/bin/env sh
# Say whether CI ran since a pull request was marked ready, re-run a CI job that
# never started, and say whether it never ran after that either.
#
#   ci.sh since-ready <pr>   did CI start on the head commit since the pull
#                            request was last marked ready, and has every run
#                            since then finished? Only reads.
#   ci.sh rerun <pr>         re-run the cancelled jobs that never started, once
#                            per run on the head commit; a run that was re-run
#                            before is left alone
#   ci.sh never-ran <pr>     did every cancelled check never run, also after its
#                            re-run, is no other check red, and did the rest of
#                            its run pass? The job "Gimli systems" of
#                            Gimli's own CI alone is no such rest: a "trace ("
#                            check must have passed too.
#                            Only reads.
#
# since-ready prints one line. Exit 0: "yes: ..." with the runs, or "not
# applicable: ..." when no workflow of the project, besides the AI review,
# listens for ready_for_review. Exit 1: "no: ..." with the reason, also while a
# run since then has not finished, or one did not succeed while no job of it shows
# that. It says nothing else about results: read the checks for that.
# rerun, exit 0: re-run, one line "re-run: run <id>, job <id>, <name>" per job.
# Exit 1: nothing was re-run, one line says why.
# never-ran, exit 0: yes, one line "never ran: run <id>, job <id>, <name>" per
# check. Exit 1: "no: ..." with the reason. The check "review" does not count.
# All, exit 2: usage error. Exit 3: a read or a re-run failed, or an answer was
# incomplete; the last line on standard error says which. Only a rerun that did
# re-run something before that has printed its lines.
# See scripts/README.md.

# No set -e: every exit here is explicit, so a stray failure can never surface
# as exit 1 and be read as an answer.
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "ci.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

# Bytes, not characters: the ranges below mean ASCII, and awk compares times the
# same way everywhere.
LC_ALL=C
export LC_ALL

NL='
'
TAB=$(printf '\t')

# --- What gh asks -----------------------------------------------------------

QUERY_READY='query ready($owner:String! $repo:String! $n:Int!) { repository(owner:$owner name:$repo) { pullRequest(number:$n) { isDraft createdAt headRefOid baseRef { target { oid } } timelineItems(last:1 itemTypes:[READY_FOR_REVIEW_EVENT]) { nodes { ... on ReadyForReviewEvent { createdAt } } } } } }'
QUERY_WORKFLOWS='query workflows($owner:String! $repo:String! $sha:String! $dir:String!) { repository(owner:$owner name:$repo) { commit: object(expression:$sha) { __typename } dir: object(expression:$dir) { ... on Tree { entries { name type object { ... on Blob { text isTruncated } } } } } } }'

# The filters only make rows, with a TAB between the fields; the rules on them
# are in awk below. @tsv escapes a TAB or newline inside a field, so no name can
# make a field or a row of its own.
FILTER_READY='.data.repository.pullRequest
| [.isDraft, .createdAt, ([.timelineItems.nodes[].createdAt] | max // "-"), .headRefOid, .baseRef.target.oid]
| @tsv'

# "end" comes only when the commit is there: without it, a commit GitHub does
# not have would look like a project without workflows.
FILTER_WORKFLOWS='.data.repository
| ((.dir.entries // [])[]
   | select(.type == "blob" and (.name | endswith(".yml") or endswith(".yaml")))
   | .name as $name
   | if .object.text == null or .object.isTruncated then ["unread", $name]
     else (.object.text | split("\r") | join("\n") | split("\t") | join(" ") | split("\n")[]
           | ["line", $name, .])
     end
   | @tsv),
  (select(.commit.__typename == "Commit") | "end")'

FILTER_RUNS='(.workflow_runs[] | ["run", .id, .path, .created_at, .head_sha, .event, .status, .conclusion] | @tsv),
(["page", .total_count] | @tsv)'
# The number of jobs, and of those that show in their check that not all is well.
FILTER_COUNT='[.total_count, ([.jobs[] | select(.conclusion != null and .conclusion != "success" and .conclusion != "skipped" and .conclusion != "neutral")] | length)] | @tsv'
FILTER_CHECKS='(.[] | ["check", .bucket, .link, .name] | @tsv), "end"'
FILTER_JOBS='(.jobs[] | ["job", .id, .conclusion, (.steps // [] | length), .name, .run_attempt, .started_at] | @tsv),
(["page", .total_count] | @tsv)'

# --- The rules --------------------------------------------------------------

# Input: the rows of every read so far, each read after a line "read <query>
# <which>"; the variable "command" is the command. They are judged after each
# read, so that nothing is asked after a read that was not whole.
#
# The exit status is the verdict. None is one that a failing awk gives, or one
# that did nothing:
#    9 go on; stdout has what the next read needs
#   10 the answer on stdout is "no"
#   11 the last read was not whole; stdout has what gh said, if it is known
#   12 the answer on stdout is "yes" or "not applicable"
RULES='
function is_number(s) { return s ~ /^[0-9]+$/ }
function is_sha(s) { return (length(s) == 40 || length(s) == 64) && s !~ /[^0-9a-f]/ }
function is_time(s) {
  return s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/
}
function answer(s, status) { print s; return status }

# --- since-ready ---

# One line of a workflow file. There is no look at where in the file the words
# stand, so an unclear file listens: that can block a merge, not let one through.
function read_line(name, text,   hash, before) {
  if (!(name in seen)) { seen[name] = 1; file[++files] = name }
  if (text ~ /^ *#/) return
  hash = index(text, " #")
  if (hash) {
    # After a quote, the " #" may stand inside a string: then nothing is cut.
    before = substr(text, 1, hash - 1)
    if (!index(before, "\"") && !index(before, "\047")) text = before
  }
  if (index(text, "ready_for_review")) has_type[which, name] = 1
  if (text ~ /(^|[^A-Za-z0-9_.])pull_request([^A-Za-z0-9_]|$)/) has_event[which, name] = 1
  if (((which, name) in has_type) && ((which, name) in has_event)) listens[name] = 1
}

# The AI review is not CI: the stages wait for it by itself. Left out by its
# file name, because it must be known also when it has no run.
function is_ci(name) {
  return (name in listens) && name != "claude-code-review.yml" && name != "claude-code-review.yaml"
}

function listening(   i) {
  for (i = 1; i <= files; i++) if (is_ci(file[i])) return 9
  return answer("not applicable: no CI workflow listens for ready_for_review", 12)
}

# The newest run of this workflow on the head commit; 0 when it has none.
# GitHub can add "@" and a ref to the path.
function is_of(i, path) { return run_path[i] == path || index(run_path[i], path "@") == 1 }
function newest(path,   i, best) {
  best = 0
  for (i = 1; i <= runs; i++) {
    if (!is_of(i, path)) continue
    if (!best || run_at[i] > run_at[best] || (run_at[i] == run_at[best] && run_id[i] + 0 > run_id[best] + 0)) best = i
  }
  return best
}

# Finds the newest run of each listening workflow. One without a run, such as by
# a filter on paths, is left out as long as another has one.
function find_newest(   i, path, n) {
  for (i = 1; i <= files; i++) {
    if (!is_ci(file[i])) continue
    path = ".github/workflows/" file[i]
    paths = paths (paths == "" ? "" : ", ") path
    n = newest(path)
    if (n) { new_id[++news] = run_id[n]; new_at[news] = run_at[n]; new_path[news] = path }
  }
}

# Every run since then is counted, not only the newest: a push just before the pull
# request was marked ready can start the run of the draft last. One that
# was cancelled before it had a job counts too: it can be the one that has the tests.
# Each must have ended: a job that waits for another has no check yet.
function since_ready(   i, k) {
  find_newest()
  if (!news) return answer("no: no run of " paths " on " head, 10)
  for (i = 1; i <= news; i++)
    if (new_at[i] < since)
      return answer("no: run " new_id[i] ", the newest of " new_path[i] " on " head ", is from before " since, 10)
  for (i = 1; i <= news; i++)
    for (k = 1; k <= runs; k++)
      if (is_of(k, new_path[i]) && run_at[k] >= since && run_state[k] != "completed")
        return answer("no: run " run_id[k] " of " new_path[i] " on " head " has not finished", 10)
  for (i = 1; i <= news; i++)
    for (k = 1; k <= runs; k++)
      if (is_of(k, new_path[i]) && run_at[k] >= since) print run_id[k]
  return 9
}

# A run without a job has not started. Its checks are not in the list, so green
# checks would be those of an older run. The same goes for a run that ended before
# all its jobs were there, such as one cancelled after the job that chooses the
# systems and before the jobs that run on them: it did not succeed, and none of its
# jobs shows that. A later run of the workflow that succeeded makes up for it.
function made_up(k, path,   i) {
  for (i = 1; i <= runs; i++)
    if (is_of(i, path) && run_end[i] == "success" && (run_at[i] > run_at[k] || (run_at[i] == run_at[k] && run_id[i] + 0 > run_id[k] + 0))) return 1
  return 0
}
function counted(   i, k, list) {
  find_newest()
  for (i = 1; i <= news; i++) {
    for (k = 1; k <= runs; k++) {
      if (!is_of(k, new_path[i]) || run_at[k] < since) continue
      if (!(run_id[k] in jobs_of)) return 9
      if (jobs_of[run_id[k]] + 0 == 0)
        return answer("no: run " run_id[k] " of " new_path[i] " on " head " has no job", 10)
      if (run_end[k] !~ /^(success|skipped|neutral)$/ && shown_of[run_id[k]] + 0 == 0 && !made_up(k, new_path[i]))
        return answer("no: run " run_id[k] " of " new_path[i] " on " head " did not succeed, and no job of it shows that", 10)
    }
    list = list (list == "" ? "" : ", ") new_path[i] " run " new_id[i]
  }
  return answer("yes: " list " on " head " since " since, 12)
}

# --- rerun and never-ran ---

function refuse(why) { return answer((command == "rerun" ? "nothing re-run: " : "no: ") why, 10) }
function first_with(state,   i) {
  for (i = 1; i <= checks; i++) if (bucket[i] == state) return i
  return 0
}

# The exit status of gh pr checks is about the results, so a whole answer counts
# whatever it is. To gh, a commit without any check is an error.
function cancelled(   i, listed) {
  if ((broken || unfinished) && !(status != 0 && !rows && index(said, "no checks reported"))) {
    printf "%s", said
    return 11
  }
  i = first_with("fail")
  if (i) return refuse(check[i] " failed")
  i = first_with("pending")
  if (i) return refuse(check[i] " is pending")
  if (!first_with("cancel")) return refuse("no check is cancelled")
  for (i = 1; i <= checks; i++)
    if (bucket[i] == "cancel" && !(i in of_run)) return refuse(check[i] " is not an Actions job")
  if (command == "never-ran" && !first_with("pass")) return refuse("no check passed")
  for (i = 1; i <= checks; i++)
    if (bucket[i] == "cancel" && !(of_run[i] in listed)) { listed[of_run[i]] = 1; print of_run[i] }
  return 9
}

# The jobs of a run are those of all its attempts. One that ran in an earlier
# attempt did run, so every job of that name must be cancelled before a step.
# Sets first_start to the last start of that name in the first attempt.
function never_in_any_attempt(id,   k, part) {
  first_start = ""
  for (k in job_name) {
    split(k, part, SUBSEP)
    if (part[1] != which || job_name[k] != job_name[which, id]) continue
    if (conclusion[k] != "cancelled" || steps[k] + 0 != 0) return 0
    if (attempt_of[k] == 1 && started[k] > first_start) first_start = started[k]
  }
  return first_start != ""
}

# In the latest attempt, which has every job of the run, each job but the judged
# ones must have passed, and at least one did. The checks do not show this: a
# skipped one is not red, and one of another run can hide a failed one. The job
# "Gimli systems", which only the CI of Gimli has, chooses the systems and passes, so it is
# the one that passed only when a "trace (" check passed too.
function rest_of_run(   i, id, judged, passed, tested) {
  for (i = 1; i <= checks; i++) {
    if (bucket[i] == "cancel" && of_run[i] == which) judged[of_job[i]] = 1
    if (bucket[i] == "pass" && index(check[i], "trace (") == 1) tested = 1
  }
  for (i = 1; i <= jobs; i++) {
    id = job_id[i]
    if (job_run[i] != which || attempt_of[which, id] != attempt + 0) continue
    if (id in judged || job_name[which, id] == "review") continue
    if (conclusion[which, id] != "success") return job_name[which, id] " of run " which " did not pass"
    if (job_name[which, id] !~ /^Gimli systems( \(draft\))?$/ || tested) passed = 1
  }
  return passed ? "" : "no job of run " which " passed"
}

# Did every cancelled job of this run never start? Then prints what to say, for
# rerun once it is re-run.
function never_started(   i, why) {
  for (i = 1; i <= checks; i++) {
    if (bucket[i] != "cancel" || of_run[i] != which) continue
    if (conclusion[which, of_job[i]] != "cancelled") return refuse(check[i] " is no cancelled job of run " which)
    if (steps[which, of_job[i]] + 0 != 0) return refuse("a step of " check[i] " ran")
    if (command == "never-ran" && !never_in_any_attempt(of_job[i]))
      return refuse(check[i] " was not cancelled before any step ran in each attempt of run " which)
    # GitHub copies a job that was not re-run into the next attempt, with a new ID
    # and the old start. So only a later start says that it was re-run.
    if (command == "never-ran" && started[which, of_job[i]] <= first_start)
      return refuse(check[i] " was not re-run in run " which)
    # A run that was just re-run once more can still list its old checks and jobs.
    if (command == "never-ran" && attempt_of[which, of_job[i]] != attempt + 0)
      return refuse(check[i] " is not of the latest attempt of run " which)
  }
  why = command == "never-ran" ? rest_of_run() : ""
  if (why != "") return refuse(why)
  for (i = 1; i <= checks; i++)
    if (bucket[i] == "cancel" && of_run[i] == which)
      print (command == "rerun" ? "re-run" : "never ran") ": run " which ", job " of_job[i] ", " check[i]
  return 9
}

function verdict() {
  if (query == "checks") return cancelled()
  if (broken || unfinished || rows < total + 0) return 11
  if (query == "ready") {
    if (draft == "true") return answer("no: the pull request is a draft", 10)
    return answer(head " " base, 9)
  }
  if (query == "workflows") return which == "base" ? listening() : 9
  if (query == "runs") return since_ready()
  if (query == "count") return counted()
  if (query == "run" && command == "rerun") return answer(attempt == "1" ? "first" : "again", 9)
  if (query == "run") return attempt + 0 >= 2 ? 9 : refuse("run " which " was not re-run yet")
  if (query == "jobs") return never_started()
  return 11
}

BEGIN {
  FS = "\t"
  known["pass"]; known["skipping"]; known["fail"]; known["cancel"]; known["pending"]
}

# gh can end its lines with a CR on Windows.
{ sub(/\r$/, "") }

$1 == "read" && NF == 3 {
  query = $2; which = $3
  unfinished = 1; rows = 0; total = 0
  next
}

# The reads that answer with one row.
query == "ready" {
  if (!unfinished || NF != 5 || ($1 != "true" && $1 != "false")) broken = 1
  if (!is_time($2) || ($3 != "-" && !is_time($3)) || !is_sha($4) || !is_sha($5)) broken = 1
  draft = $1; since = ($3 == "-" ? $2 : $3); head = $4; base = $5
  unfinished = 0
  next
}
query == "count" {
  # One row per page of jobs.
  if (NF != 2 || !is_number($1) || !is_number($2)) broken = 1
  jobs_of[which] = $1; shown_of[which] += $2
  unfinished = 0
  next
}
query == "run" {
  if (!unfinished || NF != 1 || !is_number($1)) broken = 1
  attempt = $1
  unfinished = 0
  next
}

# After the rows of the checks: the exit status of gh, and what it said on
# standard error.
query == "checks" && has_status { said = said $0 "\n"; next }
query == "checks" && $0 == "" { next }
query == "checks" && $1 == "status" && NF == 2 { status = $2; has_status = 1; next }

# The last row of the other reads.
(query == "workflows" || query == "checks") && $1 == "end" && NF == 1 { unfinished = 0; next }
(query == "runs" || query == "jobs") && $1 == "page" && NF == 2 && is_number($2) {
  total = $2; unfinished = 0
  next
}

{ unfinished = 1; rows++ }

query == "workflows" && $1 == "line" && NF == 3 && $2 != "" { read_line($2, $3); next }
query == "runs" && $1 == "run" && NF == 8 && is_number($2) && $3 != "" && is_time($4) && is_sha($5) && $6 != "" {
  if ($5 != head || $6 != "pull_request") next
  run_id[++runs] = $2; run_path[runs] = $3; run_at[runs] = $4; run_state[runs] = $7; run_end[runs] = $8
  next
}
query == "checks" && $1 == "check" && NF == 4 && ($2 in known) {
  # The AI review: the stages have their own rules for it.
  if ($4 == "review") next
  bucket[++checks] = $2; check[checks] = $4
  if ($3 ~ /\/actions\/runs\/[0-9]+\/job\/[0-9]+$/) {
    n = split($3, part, "/")
    of_run[checks] = part[n - 2]; of_job[checks] = part[n]
  }
  next
}
query == "jobs" && $1 == "job" && NF == 7 && is_number($2) && is_number($4) && $5 != "" && is_number($6) {
  # As text: awk compares the names 3.1 and 3.10 as equal numbers.
  conclusion[which, $2] = $3; steps[which, $2] = $4; job_name[which, $2] = $5 ""
  attempt_of[which, $2] = $6 + 0; started[which, $2] = $7 ""
  job_run[++jobs] = which; job_id[jobs] = $2
  next
}
# Also "unread": a workflow file of which GitHub did not give the whole text.
{ broken = 1 }

END { exit verdict() }
'

# --- Helpers ----------------------------------------------------------------

# judge: run the rules over ROWS. On "go on" it sets OUT and returns; every
# other verdict ends the script. WHAT is the last read. ROWS can be too long for
# an argument, so it only goes through a pipe.
judge() {
  OUT=$(printf '%s' "$ROWS" 2>/dev/null | awk -v command="$COMMAND" "$RULES")
  case $? in
    9) return 0 ;;
    10) printf '%s\n' "$OUT" || exit 3
      exit 1 ;;
    12) printf '%s\n' "$OUT" || exit 3
      exit 0 ;;
    11) [ -z "$OUT" ] || printf '%s\n' "$OUT" >&2
      cannot_read ;;
    *) unexpected ;;
  esac
}

cannot_read() {
  printf '%s: could not read %s\n' "$PROG" "$WHAT" >&2
  exit 3
}

unexpected() {
  echo "$PROG: unexpected answer from gh" >&2
  exit 3
}

# fetch <what> <query> <which> <command...>: add the rows the command prints to
# ROWS and judge them, or exit 3 when it fails.
ROWS=""
fetch() {
  WHAT=$1
  _head="read$TAB$2$TAB$3"
  shift 3
  _rows=$("$@") || cannot_read
  ROWS="$ROWS$_head$NL$_rows$NL"
  judge
}

# read_workflows <head|base> <sha>
read_workflows() {
  fetch "the workflow files at $2" workflows "$1" \
    gh api graphql -F owner='{owner}' -F repo='{repo}' -f sha="$2" -f dir="$2:.github/workflows" \
    -f query="$QUERY_WORKFLOWS" --jq "$FILTER_WORKFLOWS"
}

# read_checks <pr>: the rows, then the exit status of gh, then what it said on
# standard error. File descriptor 4 is standard output, past the inner $( ).
read_checks() {
  {
    _said=$(gh pr checks "$1" --json name,bucket,link --jq "$FILTER_CHECKS" 2>&1 >&4)
    printf '\nstatus\t%s\n%s\n' "$?" "$_said"
  } 4>&1
}

# read_cancelled: judge the checks, then every run with a cancelled check. Sets
# TOLD to a line per cancelled job. A rerun leaves out the runs that were re-run
# before: RUNS has the others, and AGAIN the first one left out.
read_cancelled() {
  fetch "the checks of #$PR" checks "$PR" read_checks "$PR"
  _runs=$OUT
  RUNS=""
  AGAIN=""
  TOLD=""
  for _run in $_runs; do
    fetch "run $_run" run "$_run" \
      gh api "repos/{owner}/{repo}/actions/runs/$_run" --jq .run_attempt
    if [ "$OUT" = again ]; then
      AGAIN=${AGAIN:-$_run}
      continue
    fi
    RUNS="$RUNS $_run"
    fetch "the jobs of run $_run" jobs "$_run" \
      gh api --paginate "repos/{owner}/{repo}/actions/runs/$_run/jobs?filter=all&per_page=100" --jq "$FILTER_JOBS"
    TOLD="$TOLD$OUT$NL"
  done
}

# --- Commands ---------------------------------------------------------------

[ $# -eq 2 ] || usage >&2
COMMAND=$1
PR=$2

case "$COMMAND" in
  since-ready)
    require_number "$PR"
    fetch "pull request #$PR" ready "$PR" \
      gh api graphql -F owner='{owner}' -F repo='{repo}' -F n="$PR" \
      -f query="$QUERY_READY" --jq "$FILTER_READY"
    HEAD=${OUT%% *}
    BASE=${OUT#* }
    # GitHub runs the workflow files of the two merged, so a pull request that is
    # behind its base runs the version of the base.
    read_workflows head "$HEAD"
    read_workflows base "$BASE"
    fetch "the runs on $HEAD" runs "$HEAD" \
      gh api --paginate "repos/{owner}/{repo}/actions/runs?head_sha=$HEAD&event=pull_request&per_page=100" \
      --jq "$FILTER_RUNS"
    for _id in $OUT; do
      fetch "the jobs of run $_id" count "$_id" \
        gh api --paginate "repos/{owner}/{repo}/actions/runs/$_id/jobs?per_page=100" --jq "$FILTER_COUNT"
    done
    # The last count ends in an answer, so this is never reached.
    unexpected ;;

  rerun)
    require_number "$PR"
    # Every run is judged before the first is re-run.
    read_cancelled
    if [ -z "$RUNS" ]; then
      echo "nothing re-run: run $AGAIN was re-run before"
      exit 1
    fi
    for _run in $RUNS; do
      gh run rerun "$_run" --failed > /dev/null || {
        echo "$PROG: could not re-run run $_run" >&2
        exit 3
      }
      printf '%s' "$TOLD" | while IFS= read -r _line; do
        case "$_line" in
          "re-run: run $_run, "*) printf '%s\n' "$_line" ;;
        esac
      done
    done
    exit 0 ;;

  never-ran)
    require_number "$PR"
    read_cancelled
    printf '%s' "$TOLD" || exit 3
    exit 0 ;;

  *) usage >&2 ;;
esac
