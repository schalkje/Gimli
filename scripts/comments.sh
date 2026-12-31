#!/usr/bin/env sh
# Read the comments, reviews, review threads and reactions that decide what a
# lifecycle stage may do. Only reads; it never writes to GitHub.
#
#   comments.sh newest <number> <first line>   the newest record with that first line
#   comments.sh all <number> <first line>      every such record, oldest first
#   comments.sh acknowledged <issue>           who acknowledged the newest plan,
#                                              and the thumbs-downs on it
#   comments.sh objections <issue> <pr>        possible objections and open threads
#   comments.sh show <id>                      one comment, reply or review in full
#
# <number> is an issue or a pull request. <first line> is one the skills and
# scripts write, such as "## Plan"; ending in ":" it matches every such line
# that starts with it, such as "Stage:". <id> is the "id" this script prints.
#
# Prints one line per item: a word and a JSON object. The last line of "all"
# and "objections" is "complete".
# Exit 0: done. Exit 1: "newest" or "acknowledged" found nothing. Exit 2: usage
# error. Exit 3: a read failed or was incomplete, and nothing is printed.
# See scripts/README.md.

# No set -e: every exit here is explicit, so a stray failure can never
# surface as exit 1 and be read as "nothing found".
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "comments.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

# Bytes, not characters: the ranges below mean ASCII, and awk compares times
# and long texts the same way everywhere.
LC_ALL=C
export LC_ALL

NL='
'
TAB=$(printf '\t')

# The first lines the skills and scripts write, besides those that is_record()
# below takes apart. The stages are those of stage.sh, the tiers of risk.sh.
HEADINGS='## Refine: proposals|## Plan|## Plan: draft|## Plan: not ready|## Build: deviation|## Build: incomplete|## Build: trial|## Short path|## Test|## Test: blocked|## Evidence: blocked|## AI review|## Review: blocked|## Review: answered|## Merge: blocked|## Merge: waiting|## Retro|## Retro: range'
STAGES='refine|plan|build|test|evidence|assess|review|merge'
TIERS='low|medium|high|critical'

# --- What gh asks -----------------------------------------------------------

# The paged list's pageInfo stands before its nodes and before any other
# pageInfo with both fields: gh --paginate follows the first one it meets.
Q_TEXT='id url body createdAt lastEditedAt authorAssociation author { login __typename }'
Q_PAGE='pageInfo { hasNextPage endCursor }'
Q_DOWN='down: reactions(content:THUMBS_DOWN first:100) { pageInfo { hasNextPage } nodes { id createdAt user { login } } }'
Q_COMMENTS="number url comments(first:100 after:\$endCursor) { $Q_PAGE nodes { $Q_TEXT $Q_DOWN } } $Q_DOWN"
Q_PAGED='($owner:String! $repo:String! $n:Int! $endCursor:String) { repository(owner:$owner name:$repo) {'

QUERY_COMMENTS="query comments$Q_PAGED issueOrPullRequest(number:\$n) { ... on Issue { $Q_COMMENTS } ... on PullRequest { $Q_COMMENTS } } } }"
QUERY_REVIEWS="query reviews$Q_PAGED pullRequest(number:\$n) { number reviews(first:100 after:\$endCursor) { $Q_PAGE nodes { $Q_TEXT state submittedAt } } } } }"
QUERY_THREADS="query threads$Q_PAGED pullRequest(number:\$n) { number reviewThreads(first:100 after:\$endCursor) { $Q_PAGE nodes { id path line isResolved resolvedBy { login } comments(first:100) { pageInfo { hasNextPage } nodes { $Q_TEXT publishedAt } } } } } } }"
QUERY_REACTIONS="query reactions(\$id:ID! \$endCursor:String) { node(id:\$id) { ... on IssueComment { reactions(first:100 after:\$endCursor) { $Q_PAGE nodes { id content createdAt user { login } } } } } }"
# The oldest entry of the edit history holds the whole text as first posted.
Q_FIRST='versions: userContentEdits(last:1) { nodes { diff } }'
QUERY_ONE="query one(\$id:ID!) { node(id:\$id) { __typename ... on IssueComment { $Q_TEXT $Q_FIRST } ... on PullRequestReviewComment { $Q_TEXT publishedAt $Q_FIRST } ... on PullRequestReview { $Q_TEXT state submittedAt $Q_FIRST } } }"

# A review and its replies can wait as a draft: what counts is when they became
# visible, submittedAt and publishedAt, not when they were written.

# One row per text, thread or reaction: each field as JSON, a TAB between them.
# JSON escapes a TAB or newline in someone's words, so no text can make a field
# or a row of its own. A "page" row ends every page.
JQ_ROWS='def row: map(tojson) | join("\t");
def text($n; $type; $created; $state; $thread):
  ["text", $n, $type, .id, .author.login, (.author.__typename == "Bot"),
   (.authorAssociation | . == "OWNER" or . == "MEMBER" or . == "COLLABORATOR"),
   $created, .lastEditedAt, $state, $thread, .url,
   ((.body | split("\n")[0]) // "" | sub("[ \t\r]+$"; "")),
   (.body | length > 200), .body[0:200], .body] | row;
def down($n; $id):
  .url as $url
  | (.down.nodes[] | ["down", $n, $id, $url, .id, .user.login, .createdAt]),
    (select(.down.pageInfo.hasNextPage) | ["more", $n, $id, $url])
  | row;'

FILTER_COMMENTS="$JQ_ROWS"'
.data.repository.issueOrPullRequest | .number as $n
| (.comments.nodes[] | text($n; "comment"; .createdAt; null; null), down($n; .id)),
  down($n; null),
  (["page", "comments", $n, .comments.pageInfo.hasNextPage] | row)'
FILTER_REVIEWS="$JQ_ROWS"'
.data.repository.pullRequest | .number as $n
| (.reviews.nodes[] | text($n; "review"; .submittedAt // .createdAt; .state; null)),
  (["page", "reviews", $n, .reviews.pageInfo.hasNextPage] | row)'
FILTER_THREADS="$JQ_ROWS"'
.data.repository.pullRequest | .number as $n
| (.reviewThreads.nodes[] | .id as $id
   | (["thread", $n, $id, .path, .line, .isResolved, .resolvedBy.login, .comments.pageInfo.hasNextPage] | row),
     (.comments.nodes[] | text($n; "reply"; .publishedAt // .createdAt; null; $id))),
  (["page", "threads", $n, .reviewThreads.pageInfo.hasNextPage] | row)'
FILTER_REACTIONS="$JQ_ROWS"'
.data.node.reactions
| (.nodes[] | ["reaction", .id, .user.login, .content, .createdAt] | row),
  (["page", "reactions", null, .pageInfo.hasNextPage] | row)'
FILTER_ONE="$JQ_ROWS"'
(.data.node
 | if .__typename == "IssueComment" then text(null; "comment"; .createdAt; null; null)
   elif .__typename == "PullRequestReviewComment" then text(null; "reply"; .publishedAt // .createdAt; null; null)
   elif .__typename == "PullRequestReview" then text(null; "review"; .submittedAt // .createdAt; .state; null)
   else empty end),
(.data.node | select(.lastEditedAt != null) | .id as $id | .versions.nodes[0].diff // empty | ["original", $id, .] | row),
(["page", "one", null, false] | row)'

# --- The rules --------------------------------------------------------------

# Input: the rows of every read so far, each read after a line "read <query>
# <issue|pr>", and before them the lines "want <first line>" and "role <login>
# <true|false>". gh's rows start with a quote, these do not.
# A field is compared and printed as it came, with its quotes, never decoded.
#
# The exit status is the verdict. None is one that a failing awk gives, or one
# that did nothing:
#    9 done, the result on stdout     10 nothing found
#   11 a read was not whole           12 the logins on stdout need a lookup
#   13 more than one read returns; stdout says what
RULES='
function fill(list, into,   words, k, i) {
  k = split(list, words, "|")
  for (i = 1; i <= k; i++) into[words[i]] = 1
}

# Is this "<old> <arrow> <new>"? <old> is "none" or one or more names, <new> a
# name or one of ends. Sets moved_to to <new>.
function is_move(s, names, ends,   arrow, old, words, k, i) {
  arrow = index(s, " → ")
  if (!arrow) return 0
  old = substr(s, 1, arrow - 1)
  moved_to = substr(s, arrow + length(" → "))
  if (!(moved_to in names) && !(moved_to in ends)) return 0
  if (old == "none") return 1
  k = split(old, words, / /)
  if (!k) return 0
  for (i = 1; i <= k; i++) if (!(words[i] in names)) return 0
  return 1
}

# Is this first line one the skills and scripts write? Sets moved_to for a
# move to another stage or tier.
function is_record(first,   s) {
  moved_to = ""
  s = substr(first, 2, length(first) - 2)
  if (s in heading) return 1
  if (index(s, "Stage: ") == 1) return is_move(substr(s, 8), stage, stage_end)
  if (index(s, "Risk: ") == 1) return is_move(substr(s, 7), tier, tier)
  if (index(s, "Human approval: ") == 1)
    return s ~ /^Human approval: [^ \\]+ instructed the merge on [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\.$/
  if (index(s, STANDING) == 1)
    return substr(s, length(STANDING) + 1) ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\)\.$/
  return 0
}

function bare(field) { return substr(field, 2, length(field) - 2) }
function name(login) { return login == "null" ? "\"ghost\"" : login }
# Was it edited since it was posted? An edit of a draft is none.
function was_edited(i) { return edited[i] != "null" && edited[i] > created[i] }
# Its last edit, or when it was posted.
function changed(i) { return was_edited(i) ? edited[i] : created[i] }

function wanted(i, line) {
  if (kind[i] != "record") return 0
  if (line ~ /:$/) return index(first[i], "\"" line) == 1
  return first[i] == "\"" line "\""
}

# The newest record on this side; of two at the same time, the one read last.
function newest(line, on,   i, best) {
  best = 0
  for (i = 1; i <= texts; i++)
    if (side[i] == on && wanted(i, line) && (!best || created[i] >= created[best])) best = i
  return best
}

function put(word, i, n, thr, is_cut, words) {
  print word " {\"id\":" id[i] ",\"number\":" n ",\"type\":" type[i] ",\"kind\":\"" kind[i] "\",\"login\":" name(login[i]) ",\"role\":" role[i] ",\"created\":" created[i] ",\"edited\":" edited[i] ",\"state\":" state[i] ",\"thread\":" thr ",\"url\":" url[i] ",\"cut\":" is_cut ",\"body\":" words "}"
}
function put_whole(word, i) { put(word, i, number[i], thread[i], "false", body[i]) }

# 1 or 0 when it is known whether the login has a role, -1 when it must be
# looked up. A login GitHub would not hand out is never part of a request.
function has_role(who) {
  if (who == "null") return 0
  if (who in known) return known[who]
  if (who !~ /^"[-A-Za-z0-9_]+"$/) return 0
  return -1
}
function ask(who) {
  if (who in asked) return
  asked[who] = 1
  asks = asks bare(who) "\n"
}

function every(line,   i, k, n, order) {
  n = 0
  for (i = 1; i <= texts; i++) {
    if (!wanted(i, line)) continue
    for (k = n; k > 0 && created[order[k]] > created[i]; k--) order[k + 1] = order[k]
    order[k + 1] = i
    n++
  }
  for (k = 1; k <= n; k++) put_whole("record", order[k])
  print "complete"
  return 9
}

function acknowledged(   i, plan, since, r, found, lines, against, no) {
  plan = newest("## Plan", "issue")
  if (!plan) return 10
  since = changed(plan)
  for (i = 1; i <= reactions; i++) {
    if (mark[i] == "\"THUMBS_DOWN\"") {
      r = has_role(marker[i])
      if (r < 0) ask(marker[i])
      if (r > 0) no[++against] = "{\"on\":\"plan\",\"login\":" marker[i] ",\"created\":" marked[i] ",\"url\":" url[plan] "}"
      continue
    }
    if (mark[i] == "\"CONFUSED\"" || marked[i] < since) continue
    r = has_role(marker[i])
    if (r < 0) ask(marker[i])
    if (r > 0) lines[++found] = "{\"by\":\"reaction\",\"login\":" marker[i] ",\"created\":" marked[i] ",\"content\":" mark[i] ",\"url\":" url[plan] ",\"body\":null}"
  }
  if (asks != "") { printf "%s", asks; return 12 }
  for (i = 1; i <= found; i++) print "acknowledged " lines[i]
  for (i = plan + 1; i <= texts; i++)
    if (kind[i] == "person" && role[i] == "true" && login[i] != "null" && created[i] >= since) {
      print "acknowledged {\"by\":\"comment\",\"login\":" login[i] ",\"created\":" created[i] ",\"content\":null,\"url\":" url[i] ",\"body\":" body[i] "}"
      found++
    }
  for (i = 1; i <= against; i++) print "thumbs-down " no[i]
  return found || against ? 9 : 10
}

# Is a list cut off that must be whole? Prints which.
function cut_off(plan,   i) {
  for (i = 1; i <= threads; i++)
    if (t_more[i] != "false") {
      print "all replies in review thread " bare(t_id[i]) ": more than 100"
      return 1
    }
  for (i = 1; i <= mores; i++)
    if (more_on[i] == "null" || (plan && more_side[i] == "issue" && more_on[i] == id[plan])) {
      print "all thumbs-downs on " bare(more_url[i]) ": more than 100"
      return 1
    }
  return 0
}

function thumbs(on, where, target,   i) {
  for (i = 1; i <= downs; i++)
    if (down_side[i] == where && down_on[i] == target && !(down_id[i] in counted)) {
      counted[down_id[i]] = 1
      print "thumbs-down {\"on\":\"" on "\",\"login\":" name(down_by[i]) ",\"created\":" down_at[i] ",\"url\":" down_url[i] "}"
    }
}

# A review that says nothing: no text, and it asks for no change.
function says_nothing(i) {
  return type[i] == "\"review\"" && body[i] ~ /^"( |\\[tnrf])*"$/ && (state[i] == "\"COMMENTED\"" || state[i] == "\"APPROVED\"" || state[i] == "\"PENDING\"")
}

# Does a rule settle what this person wrote? 1, 0, or -1: look up a role.
function settled(i,   t) {
  if (says_nothing(i)) return 1
  if (move != "" && changed(i) < move) return 1
  if (type[i] == "\"review\"") {
    if (state[i] == "\"DISMISSED\"" && !was_edited(i)) return 1
    if (login[i] in approved && approved[login[i]] > changed(i)) return 1
  }
  if (i in opens) {
    t = opens[i]
    if (!was_edited(i) && t_resolved[t] == "true" && t_by[t] != "null")
      return t_by[t] == login[i] ? 1 : has_role(t_by[t])
  }
  return 0
}

function objections(plan,   i, s, t, objects, oldest) {
  move = ""
  for (i = 1; i <= texts; i++) {
    if (side[i] == "issue" && to_plan[i] && (move == "" || created[i] < move)) move = created[i]
    if (kind[i] == "person" && type[i] == "\"review\"" && state[i] == "\"APPROVED\"" && login[i] != "null")
      if (!(login[i] in approved) || created[i] > approved[login[i]]) approved[login[i]] = created[i]
  }
  oldest = ""
  for (i = 1; i <= texts; i++) {
    # A record edited after it was posted may hold a word of a person: listed.
    if (kind[i] == "bot" || (kind[i] == "record" && !was_edited(i))) continue
    s = settled(i)
    if (s < 0) ask(t_by[opens[i]])
    if (s) continue
    objects[i] = 1
    if (oldest == "" || changed(i) < oldest) oldest = changed(i)
  }
  if (asks != "") { printf "%s", asks; return 12 }
  for (i = 1; i <= texts; i++) if (i in objects) put_whole("objection", i)
  if (plan) thumbs("plan", "issue", id[plan])
  thumbs("issue", "issue", "null")
  thumbs("pull request", "pr", "null")
  for (i = 1; i <= texts; i++) {
    if (oldest == "" || (i in objects) || created[i] <= oldest) continue
    if (says_nothing(i) && state[i] != "\"APPROVED\"") continue
    put("later", i, number[i], thread[i], cut[i], head[i])
  }
  for (t = 1; t <= threads; t++) {
    if (t_resolved[t] == "true") continue
    i = opener[t]
    print "thread {\"id\":" t_id[t] ",\"path\":" t_path[t] ",\"line\":" t_line[t] ",\"kind\":\"" kind[i] "\",\"login\":" name(login[i]) ",\"comment\":" id[i] ",\"url\":" url[i] "}"
  }
  print "complete"
  return 9
}

function verdict(   i, plan) {
  if (broken || unfinished || !reads) return 11
  for (i = 1; i <= threads; i++) if (!(i in opener)) return 11
  if (mode == "all") return every(want)
  if (mode == "acknowledged") return acknowledged()
  if (mode == "show") {
    if (texts != 1) return 11
    put("text", 1, "null", "null", "false", body[1])
    if (original != "") print "original {\"id\":" id[1] ",\"body\":" original "}"
    return 9
  }
  if (mode == "newest" || mode == "plan") {
    i = newest(want, "issue")
    if (!i) return 10
    if (mode == "plan") print bare(id[i]) "\n" bare(url[i])
    else put_whole("record", i)
    return 9
  }
  plan = newest("## Plan", "issue")
  if (cut_off(plan)) return 13
  if (mode == "check") return 9
  if (mode == "objections") return objections(plan)
  return 11
}

BEGIN {
  FS = "\t"
  STANDING = "Standing approval: risk:medium merges under the project\047s rule when every check holds; no person instructed this merge ("
  fill(HEADINGS, heading)
  fill(STAGES, stage)
  fill(TIERS, tier)
  fill("close|parent", stage_end)
  size["\"text\""] = 16; size["\"thread\""] = 8; size["\"down\""] = 7
  size["\"more\""] = 4; size["\"reaction\""] = 5; size["\"page\""] = 4
  size["\"original\""] = 3
}

$1 == "want" { want = $2; next }
$1 == "role" { known[$2] = ($3 == "true"); next }
$1 == "read" {
  if (unfinished) broken = 1
  query = $2; where = $3; reads++; unfinished = 1
  next
}
!($1 in size) || NF != size[$1] { broken = 1; next }

# The last row of a read is a page row that says there is no next page.
$1 == "\"page\"" {
  if ($2 != "\"" query "\"") broken = 1
  unfinished = ($4 != "false")
  next
}
{ unfinished = 1 }

$1 == "\"text\"" {
  i = ++texts
  side[i] = where; number[i] = $2; type[i] = $3; id[i] = $4; login[i] = $5
  role[i] = $7; created[i] = $8; edited[i] = $9; state[i] = $10; thread[i] = $11
  url[i] = $12; first[i] = $13; cut[i] = $14; head[i] = $15; body[i] = $16
  if ($7 == "true" && $5 != "null") known[$5] = 1
  kind[i] = "person"
  if ($6 == "true") kind[i] = "bot"
  # The skills write no review, so none is a record, whatever its first line.
  else if ($7 == "true" && $3 != "\"review\"" && is_record($13)) {
    kind[i] = "record"
    to_plan[i] = (moved_to == "plan")
  }
  if (query == "threads" && ($11 in slot) && !(slot[$11] in opener)) {
    opener[slot[$11]] = i
    opens[i] = slot[$11]
  }
}
$1 == "\"original\"" { original = $3 }
$1 == "\"thread\"" {
  t = ++threads
  slot[$3] = t; t_id[t] = $3; t_path[t] = $4; t_line[t] = $5
  t_resolved[t] = $6; t_by[t] = $7; t_more[t] = $8
}
$1 == "\"down\"" {
  d = ++downs
  down_side[d] = where; down_on[d] = $3; down_url[d] = $4
  down_id[d] = $5; down_by[d] = $6; down_at[d] = $7
}
$1 == "\"more\"" {
  m = ++mores
  more_side[m] = where; more_on[m] = $3; more_url[m] = $4
}
$1 == "\"reaction\"" {
  r = ++reactions
  marker[r] = $3; mark[r] = $4; marked[r] = $5
}

END { exit verdict() }
'

# --- Helpers ----------------------------------------------------------------

# cannot_read <what>: exit 3.
cannot_read() {
  printf '%s: could not read %s\n' "$PROG" "$1" >&2
  exit 3
}

unexpected() {
  echo "$PROG: unexpected answer from gh" >&2
  exit 3
}

nothing() {
  printf '%s: %s\n' "$PROG" "$1" >&2
  exit 1
}

# fetch <issue|pr> <query name> <number or id> <what>: add the rows of one read
# to ROWS, or exit 3. WHAT stays the last read, for judge. Bodies are too long
# for an argument, so ROWS only ever goes through a pipe.
ROWS=""
WHAT=""
fetch() {
  WHAT=$4
  case "$2" in
    comments) _query=$QUERY_COMMENTS; _filter=$FILTER_COMMENTS ;;
    reviews) _query=$QUERY_REVIEWS; _filter=$FILTER_REVIEWS ;;
    threads) _query=$QUERY_THREADS; _filter=$FILTER_THREADS ;;
    reactions) _query=$QUERY_REACTIONS; _filter=$FILTER_REACTIONS ;;
    *) _query=$QUERY_ONE; _filter=$FILTER_ONE ;;
  esac
  case "$2" in
    one) _rows=$(gh api graphql -f id="$3" -f query="$_query" --jq "$_filter") ;;
    reactions) _rows=$(gh api graphql --paginate -f id="$3" -f query="$_query" --jq "$_filter") ;;
    *) _rows=$(gh api graphql --paginate -F owner='{owner}' -F repo='{repo}' -F n="$3" -f query="$_query" --jq "$_filter") ;;
  esac || cannot_read "$WHAT"
  ROWS="${ROWS}read$TAB$2$TAB$1$NL$_rows$NL"
}

# judge <mode> [first line]: run the rules over ROWS. Sets OUT and VERDICT (9,
# 10 or 12). Exits 3 when a read was not whole or awk itself failed.
ROLES=""
judge() {
  OUT=$(printf 'want\t%s\n%s%s' "${2:-}" "$ROLES" "$ROWS" 2>/dev/null |
    awk -v mode="$1" -v HEADINGS="$HEADINGS" -v STAGES="$STAGES" -v TIERS="$TIERS" "$RULES")
  VERDICT=$?
  case $VERDICT in
    9|10|12) ;;
    11) cannot_read "$WHAT" ;;
    13) cannot_read "$OUT" ;;
    *) unexpected ;;
  esac
}

# judge_roles <mode>: judge, look up the roles it asks for, and judge again.
judge_roles() {
  judge "$1"
  [ "$VERDICT" -eq 12 ] || return 0
  for _login in $OUT; do
    look_up "$_login"
  done
  judge "$1"
  [ "$VERDICT" -ne 12 ] || unexpected
}

# look_up <login>: add to ROLES whether the login has a role, or exit 3. gh
# exits 1 on "no role" too, so only the status line of the answer counts.
look_up() {
  _answer=$(gh api -i "repos/{owner}/{repo}/collaborators/$1" 2>/dev/null)
  _line=${_answer%%"$NL"*}
  _status=""
  case "$_line" in
    HTTP/*' '*) _status=${_line#* }; _status=${_status%%[!0-9]*} ;;
  esac
  case "$_status" in
    204) _has=true ;;
    404) _has=false ;;
    *)
      [ -z "$_line" ] || printf '%s\n' "$_line" >&2
      cannot_read "whether $1 has a role" ;;
  esac
  ROLES="${ROLES}role$TAB\"$1\"$TAB$_has$NL"
}

# print_result: print OUT and exit 0. OUT can be megabytes: dash runs out of
# stack on a pattern match over it, so nothing here uses "case" or "%%" on it.
print_result() {
  printf '%s\n' "$OUT" || exit 3
  exit 0
}

require_id() {
  case "$1" in
    ''|*[!A-Za-z0-9_=+/-]*)
      printf "%s: not an id: '%s'\n" "$PROG" "$1" >&2
      exit 2 ;;
  esac
}

# require_first_line <arg>: exit 2 unless a record can have this first line.
require_first_line() {
  case "$1" in
    Stage:|Risk:|'Human approval:'|'Standing approval:') return 0 ;;
  esac
  _ifs=$IFS
  IFS='|'
  for _heading in $HEADINGS; do
    case "$1" in
      "$_heading") IFS=$_ifs; return 0 ;;
      *:)
        case "$_heading" in
          "$1"*) IFS=$_ifs; return 0 ;;
        esac ;;
    esac
  done
  IFS=$_ifs
  printf "%s: not the first line of a record: '%s'\n" "$PROG" "$1" >&2
  exit 2
}

# --- Commands ---------------------------------------------------------------

[ $# -ge 1 ] || usage >&2
COMMAND=$1
shift

case "$COMMAND" in
  newest|all)
    [ $# -eq 2 ] || usage >&2
    require_number "$1"
    require_first_line "$2"
    fetch issue comments "$1" "the comments of #$1"
    judge "$COMMAND" "$2"
    [ "$VERDICT" -ne 10 ] || nothing "#$1 has no \"$2\" by someone with a role"
    print_result ;;

  acknowledged)
    [ $# -eq 1 ] || usage >&2
    require_number "$1"
    fetch issue comments "$1" "the comments of #$1"
    judge plan "## Plan"
    [ "$VERDICT" -ne 10 ] || nothing "#$1 has no \"## Plan\" by someone with a role"
    PLAN_ID=${OUT%%"$NL"*}
    PLAN_URL=${OUT#*"$NL"}
    [ -n "$PLAN_ID" ] || unexpected
    fetch issue reactions "$PLAN_ID" "the reactions on $PLAN_URL"
    judge_roles acknowledged
    [ "$VERDICT" -ne 10 ] || nothing "nobody with a role acknowledged $PLAN_URL"
    print_result ;;

  objections)
    [ $# -eq 2 ] || usage >&2
    require_number "$1"
    require_number "$2"
    if [ "$1" -eq "$2" ]; then
      echo "$PROG: issue and pull request are both #$1" >&2
      exit 2
    fi
    # Judge each read before the next, so that nothing is asked after a
    # failure and the message names the read that failed.
    fetch issue comments "$1" "the comments of #$1"
    judge check
    fetch pr comments "$2" "the comments of #$2"
    judge check
    fetch pr reviews "$2" "the reviews of #$2"
    judge check
    fetch pr threads "$2" "the review threads of #$2"
    judge_roles objections
    print_result ;;

  show)
    [ $# -eq 1 ] || usage >&2
    require_id "$1"
    fetch issue one "$1" "$1"
    judge show
    print_result ;;

  *) usage >&2 ;;
esac
