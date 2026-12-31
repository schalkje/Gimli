#!/usr/bin/env sh
# Say for each criterion of Merge whether a pull request meets it. Only reads.
#
#   merge-check.sh <issue> <pr>
#
# Prints, in this order:
#   head: <sha>                    the head commit all of it is about
#   tier: <tier>                   the highest risk:* label on the two, or none
#   adr: <path> free               per ADR the pull request adds
#   adr: <path> taken by <file on main>
#   met: <criterion>               or its lines for "## Merge: blocked", which
#   - <what is missing>            start "- ", with two spaces before a detail
#   complete
# The criteria: Draft, Risk, AI review, CI, Review threads, Mergeable, Short path.
# A cancelled check that "ci.sh never-ran" says never ran does not stop CI: its
# line "never ran: ..." is a detail below "met: CI".
# Short path asks something only of a pull request with a "## Short path" record
# and no newer "## Test" record: "short-path.sh names" still says short for its
# files, both names of a renamed one, and the tier is low.
#
# Exit 0: every criterion is met. Exit 1: at least one is not. A taken ADR number
# does not count for either. Exit 2: usage error. Exit 3: a read failed or was
# incomplete, or the head moved meanwhile; nothing is printed and the last line
# on standard error says which.
# See scripts/README.md.

# No set -e: every exit here is explicit, so a stray failure can never surface
# as exit 1 and be read as an answer.
set -u

DIR=$(dirname "$0")
[ -r "$DIR/lib.sh" ] || { echo "merge-check.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$DIR/lib.sh"

# Bytes, not characters: the ranges below mean ASCII, and awk compares times the
# same way everywhere.
LC_ALL=C
export LC_ALL

NL='
'
CR=$(printf '\t\r')
TAB=${CR%?}
CR=${CR#?}

# --- What gh asks -----------------------------------------------------------

Q_LABELS='labels(first:100) { pageInfo { hasNextPage } nodes { name } }'
QUERY_MERGE="query merge(\$owner:String! \$repo:String! \$n:Int! \$pr:Int!) { repository(owner:\$owner name:\$repo) { pullRequest(number:\$pr) { state isDraft headRefOid baseRefName mergeable changedFiles commits(last:1) { nodes { commit { oid committedDate } } } $Q_LABELS } issue(number:\$n) { $Q_LABELS } } }"
QUERY_ADRS='query adrs($owner:String! $repo:String!) { repository(owner:$owner name:$repo) { main: object(expression:"refs/heads/main") { __typename } dir: object(expression:"refs/heads/main:docs/adr") { ... on Tree { entries { name } } } } }'
QUERY_HEAD='query head($owner:String! $repo:String! $pr:Int!) { repository(owner:$owner name:$repo) { pullRequest(number:$pr) { headRefOid } } }'

# The filters only make rows, with a TAB between the fields; the rules on them
# are in awk below. @tsv escapes a TAB or newline inside a field, so no name can
# make a field or a row of its own. "end" says that nothing was missing.
FILTER_MERGE='.data.repository
| (.pullRequest | select(. != null)
   | ["pr", .state, .isDraft, .headRefOid, .baseRefName, .mergeable, .changedFiles,
      (.commits.nodes[0].commit | .oid, .committedDate)]
   | @tsv),
  ((["pr", .pullRequest], ["issue", .issue])
   | .[0] as $on | .[1] | select(. != null) | .labels
   | (.nodes[] | ["label", $on, .name]), (select(.pageInfo.hasNextPage) | ["more", $on])
   | @tsv),
  (select(.pullRequest != null and .issue != null) | "end")'
FILTER_CHECKS='(.[] | ["check", .bucket, .state, .link, .name] | @tsv), "end"'
FILTER_FILES='.[] | ["file", .status, .filename, .previous_filename // ""] | @tsv'
FILTER_ADRS='.data.repository
| ((.dir.entries // [])[] | ["name", .name] | @tsv),
  (select(.main.__typename == "Commit") | "end")'
FILTER_HEAD='.data.repository.pullRequest.headRefOid'

# --- The rules --------------------------------------------------------------

# Input: the rows of every read so far, each read after a line "read <query>
# <status>". They are judged after each read, so that nothing is asked after a
# read that was not whole.
#
# The exit status is the verdict. None is one that a failing awk gives, or one
# that did nothing:
#    9 go on; after "merge" the head commit is on stdout
#   10 go on, one more read is needed first: after "short" the newest "## Test",
#      after "checks" ci.sh never-ran, after "files" or "names" the ADRs on main
#   11 the last read was not whole
#   12 the answer is on stdout, every criterion is met
#   13 the answer is on stdout, at least one is not
#   14 after "files": short-path.sh must judge the names on stdout first
RULES='
function is_number(s) { return s ~ /^[0-9]+$/ }
function is_sha(s) { return (length(s) == 40 || length(s) == 64) && s !~ /[^0-9a-f]/ }
function is_time(s) {
  return s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/
}
function fill(list, into,   words, k) {
  for (k = split(list, words, " "); k > 0; k--) into[words[k]]
}

# --- JSON of comments.sh ---

# The value as it stands there, a string with its quotes; "" without one. Inside
# a string every quote is escaped, so the words of a comment are never a key.
function field(json, key,   at) {
  at = index(json, "\"" key "\":")
  if (!at) return ""
  json = substr(json, at + length(key) + 3)
  if (match(json, /^"([^"\\]|\\.)*"/) || match(json, /^(null|[0-9]+)/)) return substr(json, 1, RLENGTH)
  return ""
}
function is_string(value) { return substr(value, 1, 1) == "\"" }
function bare(value) { return substr(value, 2, length(value) - 2) }
# Only \" and \\ are decoded: a newline stays \n, so it cannot make a line.
function plain(value,   s, out) {
  s = bare(value)
  while (match(s, /\\["\\]/)) {
    out = out substr(s, 1, RSTART - 1) substr(s, RSTART + 1, 1)
    s = substr(s, RSTART + 2)
  }
  return out s
}

# Which head does the review name, and did a local review read the whole diff?
function read_review(body,   line, k, s) {
  # An escaped backslash first: the n after it is no newline. JSON never holds
  # the byte that stands in for it.
  gsub(/\\\\/, "\001", body)
  gsub(/\\[nr]/, "\n", body)
  gsub(/\\t/, " ", body)
  for (k = split(body, line, "\n"); k > 0; k--) {
    s = line[k]
    gsub(/[`*]/, "", s)
    sub(/^ +/, "", s); sub(/^- /, "", s); sub(/^ +/, "", s); sub(/ +$/, "", s)
    if (index(s, "Head: " head) == 1 && substr(s, 7 + length(head), 1) !~ /[A-Za-z0-9]/) named = 1
    if (s ~ /^Round [0-9]+: local review, whole diff[.]$/) whole_diff = 1
  }
}

# --- The answer ---

# The lines go into a comment, where an at-sign before that name starts a workflow.
function say(s,   k) {
  while (match(tolower(s), /@+claude/))
    for (k = RLENGTH - 6; k > 0; k--) s = substr(s, 1, RSTART + k - 2) "?" substr(s, RSTART + k)
  print s
}
function missing(s) { say("- " s); lines++ }
# Closes a criterion: met only when none of its lines was printed.
function criterion(name) {
  if (lines) unmet = 1
  else say("met: " name)
  lines = 0
}

function find_tier(   i, top) {
  tier = "none"
  for (i = 1; i <= labels; i++)
    if ((label[i] in rank) && rank[label[i]] > top + 0) { top = rank[label[i]]; tier = substr(label[i], 6) }
}
function unknown_labels(on,   i) {
  for (i = 1; i <= labels; i++) {
    if (label_on[i] != on || (label[i] in rank) || (label[i] in told)) continue
    told[label[i]]
    missing("Risk: unknown label " label[i])
  }
}
function taken_by(path,   i) {
  for (i = 1; i <= names; i++)
    if (substr(name[i], 1, 4) == substr(path, 10, 4) && "docs/adr/" name[i] != path) return "docs/adr/" name[i]
  return ""
}

# Is there for each cancelled check one line of ci.sh, and no other line? What
# this script read of the checks itself must allow it too.
function never_ran(   line) {
  if (!nevers || nevers != count["cancel"] || !count["pass"] || count["fail"] || count["pending"]) return 0
  for (line in owed) if (owed[line] != 0) return 0
  return 1
}

# Does the pull request rest on its short path record? A newer test record says
# that the full path was done after all.
function on_short_path() { return short_made != "" && !(test_made > short_made) }

function answer(   i, by) {
  find_tier()
  say("head: " head)
  say("tier: " tier)
  for (i = 1; i <= adrs; i++) {
    by = taken_by(adr[i])
    say("adr: " adr[i] (by == "" ? " free" : " taken by " by))
  }

  if (draft == "true") missing("Draft: the pull request is a draft")
  criterion("Draft")

  if (!on_pr) missing("Risk: the pull request has no risk:* label")
  unknown_labels("pr")
  unknown_labels("issue")
  criterion("Risk")

  if (!(named && reviewed > committed)) missing("AI review: no ## AI review comment newer than and naming the head commit " head)
  if ((tier == "medium" || tier == "high" || tier == "critical") && !whole_diff)
    missing("AI review: no local review of the whole diff, which risk:" tier " needs")
  criterion("AI review")

  if (no_run != "") {
    missing("CI: no run on " head " since the pull request was marked ready")
    say("  " no_run)
  }
  # In the CI of Gimli itself a job "Gimli systems" chooses the systems to test on. One that no
  # run tested on, whatever the reason, has no check that could be red.
  if (chosen) for (i = 1; i <= split("ubuntu-latest windows-latest", os, " "); i++)
    if (!(("trace (" os[i] ")") in checked)) missing("CI: no check trace (" os[i] ") on " head)
  # Then every red check is a cancelled one.
  if (never_ran()) reds = 0
  for (i = 1; i <= reds; i++) missing("CI: " red[i])
  if (lines) nevers = 0
  criterion("CI")
  for (i = 1; i <= nevers; i++) say("  " never[i])

  for (i = 1; i <= threads; i++) missing("Unresolved review thread: " thread[i])
  criterion("Review threads")

  if (state != "OPEN") missing("Mergeable: the pull request is not open")
  if (mergeable == "CONFLICTING") missing("Mergeable: the pull request conflicts with " base)
  if (!lines && mergeable == "UNKNOWN") by = "  GitHub has not worked out yet whether it conflicts"
  else by = ""
  criterion("Mergeable")
  if (by != "") say(by)

  if (on_short_path()) {
    if (full != "") missing("Short path: " full)
    if (tier != "low") missing("Short path: the tier is " (tier == "none" ? "" : "risk:") tier ", not risk:low")
  }
  criterion("Short path")

  say("complete")
  return unmet ? 13 : 12
}

function verdict() {
  if (broken) return 11
  if (query in is_record) {
    if (status == 1) return 9
    if (rows != 1) return 11
    return query == "short" ? 10 : 9
  }
  if (query == "never-ran") return rows == 1 || (rows && status == 0) ? 9 : 11
  if (query == "files") {
    if (rows != changed + 0) return 11
    if (on_short_path()) { printf "%s", paths; return 14 }
    return adrs ? 10 : answer()
  }
  if (query == "names") {
    if (rows != 1) return 11
    return adrs ? 10 : answer()
  }
  if (!ended) return 11
  if (query == "merge") print head
  if (query == "checks" && count["cancel"]) return 10
  return query == "adrs" ? answer() : 9
}

BEGIN {
  FS = "\t"
  last["merge"] = last["checks"] = last["adrs"] = "end"; last["objections"] = "complete"
  rank["risk:low"] = 1; rank["risk:medium"] = 2; rank["risk:high"] = 3; rank["risk:critical"] = 4
  # What the reads "newest" ask for, in the order of the script.
  split("review short test", record, " ")
  fill("review short test", is_record)
  fill("OPEN CLOSED MERGED", states)
  fill("MERGEABLE CONFLICTING UNKNOWN", mergeables)
  fill("pass skipping fail cancel pending", buckets)
  fill("added removed modified renamed copied changed unchanged", changes)
}

# gh can end its lines with a CR on Windows.
{ sub(/\r$/, "") }

$1 == "read" && NF == 3 {
  query = $2 == "newest" ? record[++newests] : $2
  status = $3; rows = 0; ended = 0
  next
}

# ci.sh: one line, which the shell has looked at.
query == "since-ready" { if (status == 1) no_run = $0; next }
(query in is_record) && status == 1 { next }
# After the rows of gh pr checks: it said that there is no check.
query == "checks" && $0 == "none" { if (!rows) ended = 1; next }

# Nothing may come after the last row.
ended { broken = 1 }
{ rows++ }
(query in last) && $0 == last[query] { ended = 1; next }

query == "merge" && $1 == "pr" && NF == 9 && rows == 1 {
  state = $2; draft = $3; head = $4; base = $5; mergeable = $6; changed = $7; committed = $9
  if (!(state in states) || (draft != "true" && draft != "false") || !(mergeable in mergeables)) broken = 1
  if (!is_sha(head) || $8 "" != head "" || base == "" || !is_number(changed) || !is_time(committed)) broken = 1
  next
}
query == "merge" && $1 == "label" && NF == 3 && rows > 1 && ($2 == "pr" || $2 == "issue") {
  if (tolower($3) !~ /^risk:/) next
  label[++labels] = $3; label_on[labels] = $2
  if ($2 == "pr") on_pr = 1
  next
}
(query in is_record) && index($0, "record {") == 1 {
  made = bare(field($0, "created"))
  body = field($0, "body")
  if (!is_time(made) || !is_string(body)) broken = 1
  if (query == "short") short_made = made
  else if (query == "test") test_made = made
  else { reviewed = made; read_review(bare(body)) }
  next
}
query == "checks" && $1 == "check" && NF == 5 && ($2 in buckets) && $3 != "" && $5 != "" {
  # The AI review has its own criterion.
  if ($5 == "review") next
  if ($5 == "Gimli systems (draft)" || $5 == "Gimli systems") chosen = 1
  checked[$5]
  count[$2]++
  if ($2 != "pass" && $2 != "skipping") red[++reds] = $5 " " $3 ($4 == "" ? "" : ", " $4)
  if ($2 != "cancel") next
  # The line ci.sh must give for it. No line is empty, so without the IDs none fits.
  line = ""
  if ($4 ~ /\/actions\/runs\/[0-9]+\/job\/[0-9]+$/) {
    n = split($4, part, "/")
    line = "never ran: run " part[n - 2] ", job " part[n] ", " $5
  }
  owed[line]++
  next
}
query == "never-ran" && status == 1 && /^no: / { next }
query == "never-ran" && status == 0 && /^never ran: run [0-9]+, job [0-9]+, ./ {
  never[++nevers] = $0; owed[$0]--
  next
}
# These are for the skill to judge.
query == "objections" && /^(objection|thumbs-down|later) / { next }
query == "objections" && /^thread / {
  path = field($0, "path"); at = field($0, "line"); login = field($0, "login")
  if (!is_string(path) || !is_string(login) || (at != "null" && !is_number(at))) broken = 1
  thread[++threads] = plain(path) (at == "null" ? "" : ":" at) ", started by " plain(login)
  next
}
query == "files" && $1 == "file" && NF == 4 && ($2 in changes) && $3 != "" {
  # For short-path.sh. It does not count the file a copy was made from.
  paths = paths $3 "\n"
  if ($2 == "renamed") {
    if ($4 == "") broken = 1
    paths = paths $4 "\n"
  }
  if ($3 !~ /^docs\/adr\/[0-9][0-9][0-9][0-9]-[^\/]+[.]md$/) next
  if ($2 == "added" || (($2 == "renamed" || $2 == "copied") && $4 != $3)) adr[++adrs] = $3
  next
}
query == "names" && status == 0 && /^short: ./ { next }
query == "names" && status == 1 && /^full: ./ { full = substr($0, 7); next }
query == "adrs" && $1 == "name" && NF == 2 { name[++names] = $2; next }
# Also "more": labels beyond the first page.
{ broken = 1 }

END { exit verdict() }
'

# --- Helpers ----------------------------------------------------------------

fail() {
  printf '%s: %s\n' "$PROG" "$1" >&2
  exit 3
}

# add <query> <status> <rows>
ROWS=""
add() {
  ROWS="${ROWS}read$TAB$1$TAB$2$NL${3:+$3$NL}"
}

# judge: run the rules over ROWS and set OUT and VERDICT. A read that was not
# whole ends the script with WRONG. ROWS can be too long for an argument, so it
# only goes through a pipe.
judge() {
  OUT=$(printf '%s' "$ROWS" 2>/dev/null | awk "$RULES")
  VERDICT=$?
  case $VERDICT in
    9|10|12|13|14) ;;
    11) fail "$WRONG" ;;
    *) fail "the rules did not run" ;;
  esac
}

# fetch <query> <what> <command...>: the rows of a read with gh, judged.
fetch() {
  _query=$1
  WRONG="could not read $2"
  shift 2
  _rows=$("$@") || fail "$WRONG"
  add "$_query" 0 "$_rows"
  judge
}

# ask <highest status with an answer> <script> <command> <argument...>: add what
# a script next to this one says, with INPUT on its standard input. It names a
# failed read itself.
INPUT=""
ask() {
  _most=$1
  _script=$2
  shift 2
  _rows=$(printf '%s' "$INPUT" 2>/dev/null | sh "$DIR/$_script" "$@")
  _status=$?
  [ "$_status" -ne 3 ] || exit 3
  [ "$_status" -le "$_most" ] || fail "$_script $1 ended with status $_status"
  WRONG="unexpected answer from $_script $1"
  add "$1" "$_status" "$_rows"
}

graphql() { # <query> <filter> <variable...>
  _q=$1
  _f=$2
  shift 2
  gh api graphql -F owner='{owner}' -F repo='{repo}' "$@" -f query="$_q" --jq "$_f"
}

# read_checks: the rows, and "none" when gh says that there is no check, which is
# an error to gh. Any other exit status is about the results, so only the rows
# count. File descriptor 4 is standard output, past the inner $( ).
read_checks() {
  {
    _said=$(gh pr checks "$PR" --json name,bucket,state,link --jq "$FILTER_CHECKS" 2>&1 >&4)
    _status=$?
    [ -z "$_said" ] || printf '%s\n' "$_said" >&2
    [ "$_status" -ne 0 ] || return 0
    case "$_said" in
      *"no checks reported"*) echo none ;;
    esac
    return 0
  } 4>&1
}

# --- The reads --------------------------------------------------------------

[ $# -eq 2 ] || usage >&2
require_number "$1"
require_number "$2"
[ "$1" -ne "$2" ] || { echo "$PROG: issue and pull request are both #$1" >&2; exit 2; }
ISSUE=$1
PR=$2

fetch merge "pull request #$PR and issue #$ISSUE" \
  graphql "$QUERY_MERGE" "$FILTER_MERGE" -F n="$ISSUE" -F pr="$PR"
HEAD=$OUT

ask 1 comments.sh newest "$PR" "## AI review"
judge
ask 1 comments.sh newest "$PR" "## Short path"
judge
if [ "$VERDICT" -eq 10 ]; then
  ask 1 comments.sh newest "$PR" "## Test"
  judge
fi

ask 1 ci.sh since-ready "$PR"
case "$_status$_rows" in
  *"$NL"*) fail "$WRONG" ;;
  "0yes: "*|"0not applicable: "*|"1no: "*) ;;
  *) fail "$WRONG" ;;
esac

fetch checks "the checks of #$PR" read_checks
if [ "$VERDICT" -eq 10 ]; then
  ask 1 ci.sh never-ran "$PR"
  judge
fi

ask 0 comments.sh objections "$ISSUE" "$PR"
judge

fetch files "the files of #$PR" \
  gh api --paginate "repos/{owner}/{repo}/pulls/$PR/files?per_page=100" --jq "$FILTER_FILES"
if [ "$VERDICT" -eq 14 ]; then
  INPUT=${OUT:+$OUT$NL}
  ask 1 short-path.sh names
  INPUT=""
  judge
fi
[ "$VERDICT" -ne 10 ] || fetch adrs "the ADRs on main" graphql "$QUERY_ADRS" "$FILTER_ADRS"

# All of it is about one head commit only when that is still the head.
WRONG="could not read the head of #$PR"
_now=$(graphql "$QUERY_HEAD" "$FILTER_HEAD" -F pr="$PR") || fail "$WRONG"
_now=${_now%"$CR"}
case "${#_now}:$_now" in
  *:*[!0-9a-f]*) fail "$WRONG" ;;
  40:*|64:*) ;;
  *) fail "$WRONG" ;;
esac
[ "$_now" = "$HEAD" ] || fail "the head of #$PR moved from $HEAD to $_now"

printf '%s\n' "$OUT" || exit 3
[ "$VERDICT" -eq 12 ] || exit 1
exit 0
