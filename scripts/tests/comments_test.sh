#!/usr/bin/env sh
# Test comments.sh, which reads the records, objections and acknowledgements
# that decide what a lifecycle stage may do.
#
#   sh scripts/tests/comments_test.sh
#
# Covers SKILL-14.1 to SKILL-14.7; the cases are in
# docs/changes/266-tested-comment-reads/test-design.md, which also says how the
# rows below are built. The script runs against a stub named gh in a temporary
# directory, so no network and no real gh is used. The stub prints recorded
# rows; where jq is installed, the filter cases make it run the script's own
# filters on the recorded answers in fixtures/comments instead. SKILL-14.6 is
# about what Merge does, so its lines start "ok text". Prints one line per case
# and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../comments.sh
FIX=$HERE/fixtures/comments

PASS=0
FAIL=0

# --- The stub gh ------------------------------------------------------------

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM
D=$T/case
mkdir "$T/bin" "$T/badawk" "$D"

# One line in the log per call; the file of that name is the answer.
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
[ "$1" = api ] || exit 97
if [ "$2" = -i ]; then
  call="role ${3##*/}"
  name="role_${3##*/}"
else
  [ "$2" = graphql ] || exit 97
  paged="" filter="" n="" id="" q=""
  while [ $# -gt 0 ]; do
    case $1 in
      --paginate) paged=1 ;;
      --jq) filter=$2; shift ;;
      n=*) n=${1#n=} ;;
      id=*) id=${1#id=} ;;
      query=*) q=${1#query=query }; q=${q%%"("*} ;;
    esac
    shift
  done
  call="$q $n$id"
  name="${q}_$n$id"
fi
printf '%s\n' "$call" >> "$STUB_DIR/log"
case $call in
  "comments "*|"reviews "*|"threads "*|"reactions "*)
    [ -n "$paged" ] || { echo "stub: a paged query without --paginate" >&2; exit 1; } ;;
esac
rc=0
if [ -f "$STUB_DIR/$name.json" ]; then
  : > "$STUB_DIR/$name.raw"
  while IFS= read -r page; do
    jq -r "$filter" "$page" >> "$STUB_DIR/$name.raw" || exit 1
  done < "$STUB_DIR/$name.json"
  tr -d '\r' < "$STUB_DIR/$name.raw" > "$STUB_DIR/$name.rows"
  cat "$STUB_DIR/$name.rows"
elif [ -f "$STUB_DIR/$name" ]; then
  # Not cat: every process start costs on Windows.
  line=""
  while IFS= read -r line; do printf '%s\n' "$line"; done < "$STUB_DIR/$name"
  printf '%s' "$line"
else
  case $call in
    "role "*) printf 'HTTP/2.0 404 Not Found\r\n'; rc=1 ;;
    "one "*) printf '"page"\t"one"\tnull\tfalse\n' ;;
    "reactions "*) printf '"page"\t"reactions"\tnull\tfalse\n' ;;
    *) printf '"page"\t"%s"\t%s\tfalse\n' "$q" "$n" ;;
  esac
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

gh api -i repos/o/r/collaborators/probe > /dev/null 2>&1
if [ "$(cat "$D/log" 2>/dev/null)" != "role probe" ]; then
  echo "FAIL comments_test: the gh stub is not the first gh on PATH"
  exit 1
fi

# --- Rows, as the design's "Rows between gh and awk" gives them -------------

reset() { rm -f "$D"/*; }

# row <id> <login> <minute> <first line> [key=value...]: one "text" row. The
# first line, head and body are JSON without the quotes. owen and mona have a
# role; claude and lint are bots; "null" is a deleted author.
row() {
  _id=$1 _login=$2 _min=$3 _first=$4
  shift 4
  _num=7 _type=comment _edited=null _state=null _thread=null _cut=false
  _body=$_first _head="" _sethead="" _bot=false _role=false
  _l="\"$_login\""
  case $_login in
    (owen|mona) _role=true ;;
    (claude|lint) _bot=true ;;
    (null) _l=null ;;
  esac
  for _kv in "$@"; do
    case $_kv in
      (num=*) _num=${_kv#*=} ;;
      (type=*) _type=${_kv#*=} ;;
      (role=*) _role=${_kv#*=} ;;
      (cut=*) _cut=${_kv#*=} ;;
      (edited=*) _edited="\"2026-12-20T10:${_kv#*=}:00Z\"" ;;
      (state=*) _state="\"${_kv#*=}\"" ;;
      (thread=*) _thread="\"${_kv#*=}\"" ;;
      (body=*) _body=${_kv#*=} ;;
      (head=*) _head=${_kv#*=}; _sethead=1 ;;
    esac
  done
  [ -n "$_sethead" ] || _head=$_body
  printf '"text"\t%s\t"%s"\t"%s"\t%s\t%s\t%s\t"2026-12-20T10:%s:00Z"\t%s\t%s\t%s\t"https://x/%s"\t"%s"\t%s\t"%s"\t"%s"\n' \
    "$_num" "$_type" "$_id" "$_l" "$_bot" "$_role" "$_min" "$_edited" "$_state" "$_thread" "$_id" "$_first" "$_cut" "$_head" "$_body"
}
# A comment, review or reply on the pull request 8.
pr() { row "$@" num=8; }
review() { # <id> <login> <minute> <state> <body> [key=value...]
  _rid=$1 _rl=$2 _rm=$3 _rs=$4 _rb=$5
  shift 5
  row "$_rid" "$_rl" "$_rm" "$_rb" num=8 type=review state="$_rs" "$@"
}
reply() { # <thread> <id> <login> <minute> <body> [key=value...]
  _th=$1
  shift
  row "$@" num=8 type=reply thread="$_th"
}
# thread <id> <resolved> <resolver|null> <path> <line|null> [more]
thread() {
  _by=null
  [ "$3" = null ] || _by="\"$3\""
  printf '"thread"\t8\t"%s"\t"%s"\t%s\t%s\t%s\t%s\n' "$1" "$4" "$5" "$2" "$_by" "${6-false}"
}
page() { printf '"page"\t"%s"\t%s\t%s\n' "$1" "$2" "${3-false}"; } # <query> <number> [next]
# down <number> <comment id|null> <reaction id> <login>
down() {
  _cid=null _u=n$1 _who=null
  if [ "$2" != null ]; then _cid="\"$2\""; _u=$2; fi
  [ "$4" = null ] || _who="\"$4\""
  printf '"down"\t%s\t%s\t"https://x/%s"\t"%s"\t%s\t"2026-12-20T10:05:00Z"\n' "$1" "$_cid" "$_u" "$3" "$_who"
}
# more <number> <comment id|null>
more() {
  _cid=null _u=n$1
  if [ "$2" != null ]; then _cid="\"$2\""; _u=$2; fi
  printf '"more"\t%s\t%s\t"https://x/%s"\n' "$1" "$_cid" "$_u"
}
reaction() { # <id> <login|null> <content> <minute>
  _who=null
  [ "$2" = null ] || _who="\"$2\""
  printf '"reaction"\t"%s"\t%s\t"%s"\t"2026-12-20T10:%s:00Z"\n' "$1" "$_who" "$3" "$4"
}
has_role() { printf 'HTTP/2.0 204 No Content\r\n' > "$D/role_$1"; } # <login>
exits() { echo "$2" > "$D/$1.rc"; } # <call file> <status>
# Not cat: every process start costs on Windows.
pass() {
  _l=""
  while IFS= read -r _l; do printf '%s\n' "$_l"; done
  printf '%s' "$_l"
}
of7() { { pass; page comments 7; } > "$D/comments_7"; } # rows on stdin

# --- Expected output --------------------------------------------------------

# Builds the lines the design's "Output" gives from the rows. A line of the
# spec is o:<id>[:<kind>] (objection), r:<id> (record), l:<id>:<kind> (later),
# s:<id>:<kind> (show), or else the expected line itself.
cat > "$T/expect.awk" <<'AWK'
BEGIN { FS = "\t" }
FILENAME != spec { if ($1 == "\"text\"") rows[$4] = $0; next }
!/^[orls]:[^ ]+$/ { print; next }
{
  k = split($0, p, ":")
  split(rows["\"" p[2] "\""], f, "\t")
  word = "objection"; kind = "person"; cut = "false"; body = f[16]; num = f[2]; thr = f[11]
  if (p[1] == "o" && k > 2) kind = p[3]
  if (p[1] == "r") { word = "record"; kind = "record" }
  if (p[1] == "l") { word = "later"; kind = p[3]; cut = f[14]; body = f[15] }
  if (p[1] == "s") { word = "text"; kind = p[3]; num = "null"; thr = "null" }
  who = f[5] == "null" ? "\"ghost\"" : f[5]
  print word " {\"id\":" f[4] ",\"number\":" num ",\"type\":" f[3] ",\"kind\":\"" kind "\",\"login\":" who ",\"role\":" f[7] ",\"created\":" f[8] ",\"edited\":" f[9] ",\"state\":" f[10] ",\"thread\":" thr ",\"url\":" f[12] ",\"cut\":" cut ",\"body\":" body "}"
}
AWK

# tline <thread id> <path> <line> <kind> <login> <comment id>
tline() {
  printf 'thread {"id":"%s","path":"%s","line":%s,"kind":"%s","login":"%s","comment":"%s","url":"https://x/%s"}' \
    "$1" "$2" "$3" "$4" "$5" "$6" "$6"
}
# thumb <on> <login> <url name>
thumb() {
  printf 'thumbs-down {"on":"%s","login":"%s","created":"2026-12-20T10:05:00Z","url":"https://x/%s"}' "$1" "$2" "$3"
}
ack_reaction() { # <login> <minute> <content>
  printf 'acknowledged {"by":"reaction","login":"%s","created":"2026-12-20T10:%s:00Z","content":"%s","url":"https://x/p2","body":null}' "$1" "$2" "$3"
}
ack_comment() { # <login> <minute> <id> <body>
  printf 'acknowledged {"by":"comment","login":"%s","created":"2026-12-20T10:%s:00Z","content":null,"url":"https://x/%s","body":"%s"}' "$1" "$2" "$3" "$4"
}

# --- Running and comparing --------------------------------------------------

ok() { echo "ok $1: $2"; PASS=$((PASS + 1)); }
bad() { echo "FAIL $1: $2"; FAIL=$((FAIL + 1)); }

run() {
  : > "$D/log"
  sh "$SCRIPT" "$@" > "$T/out" 2> "$T/err" < /dev/null
  RC=$?
}

# slurp <file>: set S to the whole of it, without starting a process.
NL='
'
slurp() {
  S="" _l=""
  while IFS= read -r _l; do S=$S$_l$NL; done < "$1"
  S=$S$_l
}

# same <status> <last line of stderr> [expected stdout spec...]
same() {
  _st=$1 _msg=$2
  shift 2
  : > "$T/exp"
  _built=""
  for _a in "$@"; do
    case $_a in ([orls]:?*) _built=1 ;; esac
  done
  if [ -n "$_built" ]; then
    printf '%s\n' "$@" > "$T/spec"
    awk -v spec="$T/spec" -f "$T/expect.awk" "$D"/* "$T/spec" > "$T/exp"
  elif [ $# -gt 0 ]; then
    printf '%s\n' "$@" > "$T/exp"
  fi
  LAST="" _l=""
  while IFS= read -r _l || [ -n "$_l" ]; do LAST=$_l; done < "$T/err"
  slurp "$T/exp"
  _exp=$S
  slurp "$T/out"
  [ "$RC" -eq "$_st" ] && [ "$LAST" = "$_msg" ] && [ "$S" = "$_exp" ]
}

# calls: the log as one line, "comments 7,reviews 8".
calls() {
  CALLS="" _l=""
  while IFS= read -r _l; do CALLS="${CALLS:+$CALLS,}$_l"; done < "$D/log"
}

# Set LOG before check to compare the calls too; "none" means no call.
LOG=""

# check <id> <desc> <status> <last line of stderr> [expected stdout spec...]
check() {
  _cid=$1 _desc=$2
  shift 2
  _res=0
  same "$@" || _res=1
  if [ -n "$LOG" ]; then
    calls
    [ "$CALLS" = "${LOG#none}" ] || _res=1
  fi
  if [ "$_res" -eq 0 ]; then
    ok "$_cid" "$_desc"
  else
    bad "$_cid" "$_desc"
    calls
    echo "  status $RC, calls: $CALLS"
    echo "  stderr: $LAST"
    diff "$T/exp" "$T/out" | head -n 8 | cut -c 1-300
  fi
  LOG=""
}

# unread <id> <desc> <what>: the failed read, exit 3 with nothing on stdout.
unread() { check "$1" "$2" 3 "comments.sh: could not read $3"; }

STANDING="Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (2026-12-20)."
APPROVAL='Human approval: owen instructed the merge on 2026-12-20.'

# --- SKILL-14.1: a record counts only from someone with a role --------------

set_r() { # <role of a5>
  reset
  {
    row a1 owen 00 'Stage: refine → plan'
    row a2 owen 01 '## Plan'
    row a3 owen 02 '## Plan: draft'
    row a4 mona 03 '## Plan' body='## Plan\r\n\r\nsecond'
    row a5 mia 04 '## Plan' role="$1"
    row a6 owen 05 '## plan'
    row a7 lint 06 '## Plan' role=true
    row t1 owen 10 '## Test'
    row t2 mia 11 '## Test'
    row h1 owen 10 '## Short path'
    row h2 mia 11 '## Short path'
    row v1 owen 10 '## AI review'
    row v2 mia 11 '## AI review'
    row d1 owen 10 '## Build: deviation'
    row d2 mia 11 '## Build: deviation'
    row d3 mona 12 '## Build: deviation'
    row s1 owen 15 'Stage: plan build → test'
    row s2 owen 14 'Stage: plan → build'
    row s3 mia 16 'Stage: test → build'
    row s4 owen 17 'Stage: this → that'
    row w1 owen 10 "$STANDING"
    row w2 mia 11 "$STANDING"
    row w3 owen 12 'Standing approval: I disagree'
    row e1 owen 20 '## Retro'
    row e2 mona 20 '## Retro'
  } | of7
}

set_r false
run newest 7 '## Plan'
LOG="comments 7"
check SKILL-14.1 "a: the newest plan by someone with a role" 0 "" r:a4

while IFS='|' read -r line id; do
  run newest 7 "$line"
  case $line in (Standing*) line="Standing approval:" ;; esac
  check SKILL-14.1 "b: newest $line" 0 "" "r:$id"
done <<'CASES'
## Test|t1
## Short path|h1
## AI review|v1
## Build: deviation|d3
Stage:|s1
Standing approval:|w1
CASES

run all 7 'Stage:'
check SKILL-14.1 "c: every Stage: record, by time and not as read" 0 "" r:a1 r:s2 r:s1 complete
run all 7 '## Plan:'
check SKILL-14.1 "d: all with a heading's start" 0 "" r:a3 complete
run newest 7 '## Retro'
check SKILL-14.1 "e: of two at the same time, the one read last" 0 "" r:e2
run newest 7 '## Merge: waiting'
check SKILL-14.1 "f: newest finds nothing" 1 'comments.sh: #7 has no "## Merge: waiting" by someone with a role'
run all 7 '## Merge: waiting'
check SKILL-14.1 "f: all finds nothing" 0 "" complete

# trial break: with a role for mia, case a must no longer hold
set_r true
run newest 7 '## Plan'
if same 0 "" r:a4; then
  bad SKILL-14.1 "trial break: case a still passes when mia has a role"
else
  ok SKILL-14.1 "trial break: case a fails when mia has a role"
fi

reset
{
  row g1 owen 01 '## Plan'
  page comments 7 true
  row g2 owen 30 '## Plan'
  page comments 7
} > "$D/comments_7"
run newest 7 '## Plan'
check SKILL-14.1 "g: a newer plan on the second page" 0 "" r:g2

reset
# <desc> <message> <args...>; an empty message stands for the usage text.
usage_case() {
  _what=$1 _err=$2
  shift 2
  run "$@"
  calls
  if [ -z "$_err" ]; then
    if [ "$RC" -eq 2 ] && [ ! -s "$T/out" ] && [ -z "$CALLS" ] && grep -q 'comments\.sh newest' "$T/err"; then
      ok SKILL-14.1 "h: $_what"
    else
      bad SKILL-14.1 "h: $_what"
    fi
  else
    LOG=none
    check SKILL-14.1 "h: $_what" 2 "comments.sh: $_err"
  fi
}
usage_case "no argument" ""
usage_case "newest without a first line" "" newest 7
usage_case "a number that is none" "issue must be a number, got 'x'" newest x '## Plan'
usage_case "a first line without its space" "not the first line of a record: '##Plan'" newest 7 '##Plan'
usage_case "a first line is not trimmed" "not the first line of a record: '## Plan '" newest 7 '## Plan '
usage_case "an id with a space" "not an id: 'a b'" show 'a b'
usage_case "one number for both" "issue and pull request are both #7" objections 7 7

# --- SKILL-14.2: a failed read is never an empty list -----------------------

reset
: > "$D/comments_7"
exits comments_7 1
run newest 7 '## Plan'
unread SKILL-14.2 "a: the call fails" "the comments of #7"

reset
{ row a1 owen 01 '## Plan'; page comments 7 true; } > "$D/comments_7"
exits comments_7 1
run newest 7 '## Plan'
unread SKILL-14.2 "b: the call fails after a page with the record" "the comments of #7"

reset
row a1 owen 01 '## Plan' | of7
exits comments_7 1
run all 7 '## Plan'
unread SKILL-14.2 "c: whole rows and a failing gh" "the comments of #7"

reset
{ row a1 owen 01 '## Plan'; page comments 7 true; } > "$D/comments_7"
run newest 7 '## Plan'
unread SKILL-14.2 "d: the last page says there is a next one" "the comments of #7"
: > "$D/comments_7"
run newest 7 '## Plan'
unread SKILL-14.2 "d: no output at all" "the comments of #7"
printf '"text"\t7\t"comment"\t"a1"\t"owen"\tfalse\ttrue\t"2026-12-20T10:01:00Z"\tnull\tnull\tnull\t"https://x/a1"\t"## Plan"\tfalse\t"## Plan"\n' | of7
run newest 7 '## Plan'
unread SKILL-14.2 "d: a text row of 15 fields" "the comments of #7"

while IFS='|' read -r failing what log; do
  reset
  : > "$D/$failing"
  exits "$failing" 1
  run objections 7 8
  LOG=$log
  unread SKILL-14.2 "e: $failing fails, and nothing is asked after it" "$what"
done <<'CASES'
comments_8|the comments of #8|comments 7,comments 8
reviews_8|the reviews of #8|comments 7,comments 8,reviews 8
threads_8|the review threads of #8|comments 7,comments 8,reviews 8,threads 8
CASES

reset
{ thread th1 true mia a.sh 3 true; reply th1 c1 mia 11 'Why?'; page threads 8; } > "$D/threads_8"
run objections 7 8
unread SKILL-14.2 "f: a resolved thread with over 100 replies" "all replies in review thread th1: more than 100"

thumbs_case() { # <number> <comment id|null>: a "more" row there
  reset
  {
    row p1 owen 01 '## Plan'
    row p2 mona 02 '## Plan'
    if [ "$1" = 7 ]; then more 7 "$2"; fi
  } | of7
  if [ "$1" = 8 ]; then { more 8 "$2"; page comments 8; } > "$D/comments_8"; fi
  run objections 7 8
}
thumbs_case 7 p2
unread SKILL-14.2 "g: over 100 thumbs-downs on the newest plan" "all thumbs-downs on https://x/p2: more than 100"
thumbs_case 8 null
unread SKILL-14.2 "g: over 100 thumbs-downs on the pull request" "all thumbs-downs on https://x/n8: more than 100"
thumbs_case 7 p1
check SKILL-14.2 "h: over 100 thumbs-downs on a comment that is not the plan" 0 "" complete

plan_p2() { row p2 owen 10 '## Plan'; }

reset
plan_p2 | of7
: > "$D/reactions_p2"
exits reactions_p2 1
run acknowledged 7
unread SKILL-14.2 "i: the reactions cannot be read" "the reactions on https://x/p2"

reset
plan_p2 | of7
{ reaction e1 mona THUMBS_UP 12; page reactions null; } > "$D/reactions_p2"
printf 'HTTP/2.0 403 Forbidden\r\n' > "$D/role_mona"
exits role_mona 1
run acknowledged 7
unread SKILL-14.2 "j: a role lookup answered with 403" "whether mona has a role"
: > "$D/role_mona"
run acknowledged 7
unread SKILL-14.2 "j: a role lookup with no answer" "whether mona has a role"

reset
: > "$D/one_o8"
exits one_o8 1
run show o8
unread SKILL-14.2 "k: show, the call fails" "o8"
reset
run show o8
unread SKILL-14.2 "k: show of what is no comment, reply or review" "o8"

reset
row a1 owen 01 '## Plan' | of7
_path=$PATH
PATH="$T/badawk:$PATH"
run newest 7 '## Plan'
PATH=$_path
check SKILL-14.2 "l: a failing awk is exit 3, never nothing found" 3 "comments.sh: unexpected answer from gh"

reset
{ thread th1 false null a.sh 3; page threads 8; } > "$D/threads_8"
run objections 7 8
unread SKILL-14.2 "m: a thread without its first comment" "the review threads of #8"

# --- SKILL-14.3: what may object is listed in full --------------------------

reset
{
  row o1 mia 09 'early'
  row o2 mia 09 'early, then edited' edited=11
  row o3 owen 10 'Stage: refine → plan'
  row o4 mia 10 'same second'
  row o5 owen 11 'Please rename it'
  row o6 owen 12 'Stage: build → plan'
  row o7 null 12 'gone'
} | of7
{
  pr o8 mia 13 'a \"q\" b\\n \t é 漢 →' body='a \"q\" b\\n \t é 漢 →\r\ncomplete\nobjection {}'
  page comments 8
} > "$D/comments_8"
{
  review r1 max 14 CHANGES_REQUESTED ''
  review r2 max 14 COMMENTED ''
  review r3 max 14 PENDING ''
  review r4 kim 14 DISMISSED 'no'
  review r5 owen 15 APPROVED 'Fine, but rename it'
  page reviews 8
} > "$D/reviews_8"
{
  thread th1 false null a.sh 3
  reply th1 o9 claude 14 'Bug here'
  reply th1 o10 mia 15 'Do it differently'
  thread th2 false null b.sh null
  reply th2 o11 kim 14 'Why?'
  page threads 8
} > "$D/threads_8"
run objections 7 8
LOG="comments 7,comments 8,reviews 8,threads 8"
check SKILL-14.3 "a: objections, later texts and open threads" 0 "" \
  o:o2 o:o4 o:o5 o:o7 o:o8 o:r1 o:r5 o:o10 o:o11 \
  l:o6:record l:r4:person l:o9:bot \
  "$(tline th1 a.sh 3 bot claude o9)" "$(tline th2 b.sh null person kim o11)" complete

reset
{ row x1 mia 09 'early'; row x2 mia 12 'Stage: refine → plan'; } | of7
{ pr x3 owen 12 'Stage: refine → plan'; page comments 8; } > "$D/comments_8"
run objections 7 8
check SKILL-14.3 "b: no move to Plan by someone with a role on the issue" 0 "" o:x1 o:x2 l:x3:record complete

reset
{
  row c0 owen 10 'Stage: refine → plan'
  i=0
  set --
  while IFS= read -r line; do
    i=$((i + 1))
    row "n$i" owen 11 "$line"
  done <<'LINES'
## plan
 ## Plan
## Plan B
> ## Plan
## Plan: drafty
## Review
## Merge: waiting for what?
Stage: this → that
Stage: plan -> build
Risk: this breaks
Risk: low → extreme
Human approval: owen never instructed the merge
Standing approval: risk:medium merges are a bad idea
## Plan\rNo

LINES
} | of7
run objections 7 8
check SKILL-14.3 "c: first lines that only resemble a record" 0 "" \
  o:n1 o:n2 o:n3 o:n4 o:n5 o:n6 o:n7 o:n8 o:n9 o:n10 o:n11 o:n12 o:n13 o:n14 o:n15 complete

reset
{ pr v0 mia 20 'Not like this'; page comments 8; } > "$D/comments_8"
{
  review v1 mia 20 CHANGES_REQUESTED 'no'
  review v2 mia 21 APPROVED ''
  review v3 max 20 CHANGES_REQUESTED 'no'
  review v4 kim 21 APPROVED ''
  review v5 kim 22 COMMENTED 'wait'
  review v6 liz 20 CHANGES_REQUESTED 'no'
  review v7 liz 20 APPROVED ''
  review v8 ann 20 CHANGES_REQUESTED 'no' edited=23
  review v9 ann 21 APPROVED ''
  review v10 bob 20 CHANGES_REQUESTED 'no'
  review v11 bob 21 DISMISSED 'ok'
  review v12 null 20 CHANGES_REQUESTED 'no'
  review v13 null 21 APPROVED ''
  page reviews 8
} > "$D/reviews_8"
run objections 7 8
check SKILL-14.3 "d: what an approval settles" 0 "" \
  o:v0 o:v3 o:v5 o:v6 o:v8 o:v10 o:v12 \
  l:v2:person l:v4:person l:v9:person l:v11:person l:v13:person complete

issue_down() { down 7 null k1 max; }
pr_down() { down 8 null k9 owen; page comments 8; }

reset
{
  row p1 owen 01 '## Plan'
  down 7 p1 k2 max
  row p2 mona 02 '## Plan'
  down 7 p2 k3 mia
  down 7 p2 k4 null
  issue_down
  page comments 7 true
  row p3 mia 03 '## Plan'
  down 7 p3 k5 kim
  issue_down
  page comments 7
} > "$D/comments_7"
pr_down > "$D/comments_8"
run objections 7 8
check SKILL-14.3 "e: thumbs-downs on the plan, the issue and the pull request" 0 "" \
  o:p3 "$(thumb plan mia p2)" "$(thumb plan ghost p2)" "$(thumb issue max n7)" "$(thumb 'pull request' owen n8)" complete

reset
{ row p3 mia 03 '## Plan'; down 7 p3 k5 kim; issue_down; } | of7
pr_down > "$D/comments_8"
run objections 7 8
check SKILL-14.3 "e: without a plan by someone with a role" 0 "" \
  o:p3 "$(thumb issue max n7)" "$(thumb 'pull request' owen n8)" complete

reset
page comments 7 > "$D/comments_7"
{
  review w1 owen 20 CHANGES_REQUESTED '## Test' body='## Test\n\nDo not merge this'
  review w2 mia 20 DISMISSED 'Still wrong' edited=21
  review w3 max 20 DISMISSED 'no' edited=19
  page reviews 8
} > "$D/reviews_8"
{ thread th1 true mia a.sh 3; reply th1 w4 mia 25 'Why?' edited=24; page threads 8; } > "$D/threads_8"
run objections 7 8
check SKILL-14.3 "f: a review is no record, and an edit after a dismissal counts" 0 "" o:w1 o:w2 l:w4:person complete

# --- SKILL-14.4: bots and records do not object -----------------------------

# The 18 headings, a Stage:, a Risk: and both approval lines, from one author.
records() { # <id letter> <login> <minute>
  _i=0
  while IFS= read -r _line; do
    _i=$((_i + 1))
    row "$1$_i" "$2" "$3" "$_line"
  done <<LINES
## Refine: proposals
## Plan
## Plan: draft
## Plan: not ready
## Build: deviation
## Build: incomplete
## Build: trial
## Short path
## Test
## Test: blocked
## Evidence: blocked
## AI review
## Review: blocked
## Review: answered
## Merge: blocked
## Merge: waiting
## Retro
## Retro: range
Stage: plan build → test
Risk: none → high
$APPROVAL
$STANDING
LINES
}

reset
{ records z owen 11; records y mia 12; } | of7
run objections 7 8
check SKILL-14.4 "a: the records of someone with a role, and the same by an outsider" 0 "" \
  o:y1 o:y2 o:y3 o:y4 o:y5 o:y6 o:y7 o:y8 o:y9 o:y10 \
  o:y11 o:y12 o:y13 o:y14 o:y15 o:y16 o:y17 o:y18 o:y19 o:y20 o:y21 \
  o:y22 complete

reset
{
  row s0 owen 08 'Stage: refine → plan'
  row e1 owen 09 '## Plan' edited=20 body='## Plan\n\nOwner: do not build this'
  row e2 mona 10 '## Merge: waiting' edited=30 body='## Merge: waiting\n\nDo not merge this'
  row e3 owen 10 '## Test'
  row e4 owen 06 '## Refine: proposals' edited=07
} | of7
run objections 7 8
check SKILL-14.4 "e: a record edited since the move to Plan is listed" 0 "" o:e1:record o:e2:record complete

bot_texts() {
  row c1 claude 12 'hello'
  row c2 lint 12 '## Plan'
  row c3 lint 12 '## Plan' role=true
}

reset
{ row m0 mia 11 'Why?'; bot_texts; } | of7
{
  thread th1 false null a.sh 3
  reply th1 c4 claude 12 'Bug'
  reply th1 c5 lint 12 'Yes'
  page threads 8
} > "$D/threads_8"
run objections 7 8
check SKILL-14.4 "b: bots are listed as later, never as objections" 0 "" \
  o:m0 l:c1:bot l:c2:bot l:c3:bot l:c4:bot l:c5:bot "$(tline th1 a.sh 3 bot claude c4)" complete

reset
{ records z owen 11; bot_texts; } | of7
run objections 7 8
check SKILL-14.4 "c: only bots and records" 0 "" complete

reset
{
  row m0 mia 11 'Why?'
  row m1 owen 10 '## Build: deviation' edited=12
  row m2 owen 11 '## Build: deviation'
} | of7
run objections 7 8
check SKILL-14.4 "d: an older or simultaneous answer settles nothing" 0 "" o:m0 o:m1:record complete

# --- SKILL-14.5: someone with a role resolves a thread ----------------------

reset
row c0 owen 10 'Stage: refine → plan' | of7
# settled_thread <thread> <resolver|null> <login> <minute> [edited=<minute>]
settled_thread() {
  _t=$1 _r=$2
  shift 2
  thread "$_t" true "$_r" a.sh 3
  _who=$1 _when=$2
  shift 2
  reply "$_t" "${_t}a" "$_who" "$_when" 'first' "$@"
}
{
  settled_thread h1 mia mia 11
  settled_thread h2 mia mia 11 edited=12
  settled_thread h3 mona mia 11
  settled_thread h4 max mia 11
  settled_thread h5 null null 11
  settled_thread h6 owen mia 11
  settled_thread h7 mona mia 11
  reply h7 h7b mia 13 'Still wrong'
  settled_thread h8 kim claude 11
  reply h8 h8b mia 13 'I disagree'
  settled_thread h9 bob mia 09
  settled_thread h10 a/../b mia 11
  settled_thread h11 -d-x_y mia 11
  page threads 8
} > "$D/threads_8"
has_role mona
has_role -d-x_y
run objections 7 8
LOG="comments 7,comments 8,reviews 8,threads 8,role mona,role max,role -d-x_y"
check SKILL-14.5 "h1 to h11: which resolved threads are settled" 0 "" \
  o:h2a o:h4a o:h5a o:h7b o:h8b o:h10a complete

# --- SKILL-14.6: a settling text is judged in full --------------------------

SIXTEEN='abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi '
# 260 characters; the head is the first 200.
LONG="## Build: deviation\\n\\n${SIXTEEN}abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi abcthe objection still stands"
HEAD="## Build: deviation\\n\\n${SIXTEEN}abcdefghi abcdefghi abcdefghi"
long_row() { row x owen 12 '## Build: deviation' body="$LONG" head="$HEAD" cut=true "$@"; }

reset
{ row m0 mia 11 'Why?'; long_row; } | of7
run objections 7 8
check "text SKILL-14.6" "a: a later text comes with 200 characters and says it is cut" 0 "" o:m0 l:x:record complete
{ long_row num=null; page one null; } > "$D/one_x"
run show x
LOG="one x"
check "text SKILL-14.6" "a: show prints all of it" 0 "" s:x:record

reset
{ review r1 mia 11 CHANGES_REQUESTED 'no' num=null; page one null; } > "$D/one_r1"
run show r1
check "text SKILL-14.6" "b: show of a review prints its state" 0 "" s:r1:person
{ row o10 mia 11 'Do it differently' num=null type=reply; page one null; } > "$D/one_o10"
run show o10
check "text SKILL-14.6" "b: show of a reply" 0 "" s:o10:person
{
  row w2 owen 12 '## Merge: waiting' num=null edited=30 body='## Merge: waiting\n\nDo not merge this'
  printf '"original"\t"w2"\t"## Merge: waiting"\n'
  page one null
} > "$D/one_w2"
run show w2
check SKILL-14.4 "f: show of an edited record prints its original text too" 0 "" s:w2:record \
  'original {"id":"w2","body":"## Merge: waiting"}'

reset
BIG=abcdefghij
BIG=$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG
BIG=$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG
BIG=$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG$BIG
BIG=$BIG$BIG$BIG$BIG$BIG$BIG$BIG
{
  printf '"text"\tnull\t"comment"\t"big"\t"owen"\tfalse\ttrue\t"2026-12-20T10:11:00Z"\tnull\tnull\tnull\t"https://x/big"\t"big"\ttrue\t"big"\t"big\\n\\n%s"\n' "$BIG"
  page one null
} > "$D/one_big"
run show big
check "text SKILL-14.6" "c: show of 70,000 characters is whole" 0 "" s:big:person

# --- SKILL-14.7: who acknowledges a plan ------------------------------------

# ack <reactions command...>: p2 and the comments on stdin, then the reactions.
ack() {
  reset
  pass | of7
  { "$@"; page reactions null; } > "$D/reactions_p2"
}
NOBODY="comments.sh: nobody with a role acknowledged https://x/p2"

r_a() { reaction e1 mia THUMBS_UP 11; reaction e2 null THUMBS_UP 11; }
ack r_a <<ROWS
$(plan_p2
  row k1 mia 11 'ok'
  row k2 owen 11 'Risk: none → high'
  row k3 claude 11 'ok')
ROWS
run acknowledged 7
LOG="comments 7,reactions p2,role mia"
check SKILL-14.7 "a: an outsider, a ghost, a record and a bot acknowledge nothing" 1 "$NOBODY"

r_b() { reaction e1 mona THUMBS_UP 12; }
ack r_b <<ROWS
$(plan_p2
  row g1 owen 11 'Go ahead')
ROWS
has_role mona
run acknowledged 7
check SKILL-14.7 "b: a reaction, then a comment with its body" 0 "" \
  "$(ack_reaction mona 12 THUMBS_UP)" "$(ack_comment owen 11 g1 'Go ahead')"

r_c() { reaction e1 owen THUMBS_DOWN 11; reaction e2 owen CONFUSED 11; }
ack r_c <<ROWS
$(plan_p2)
ROWS
run acknowledged 7
LOG="comments 7,reactions p2"
check SKILL-14.7 "c: a thumbs-down alone is printed, and acknowledges nothing" 0 "" \
  'thumbs-down {"on":"plan","login":"owen","created":"2026-12-20T10:11:00Z","url":"https://x/p2"}'

ack reaction e2 owen CONFUSED 11 <<ROWS
$(plan_p2)
ROWS
run acknowledged 7
check SKILL-14.7 "c: a confused face alone is nothing" 1 "$NOBODY"

r_c2() { for c in HEART HOORAY ROCKET LAUGH EYES; do reaction "e$c" owen "$c" 11; done; }
ack r_c2 <<ROWS
$(plan_p2)
ROWS
run acknowledged 7
LOG="comments 7,reactions p2"
check SKILL-14.7 "c: every other reaction does" 0 "" \
  "$(ack_reaction owen 11 HEART)" "$(ack_reaction owen 11 HOORAY)" "$(ack_reaction owen 11 ROCKET)" \
  "$(ack_reaction owen 11 LAUGH)" "$(ack_reaction owen 11 EYES)"

ack : <<ROWS
$(row a owen 09 'a'
  row b owen 10 'b'
  plan_p2
  row c owen 10 'c'
  row d owen 09 'd' edited=12)
ROWS
run acknowledged 7
check SKILL-14.7 "d: only a comment read after the plan and not older" 0 "" "$(ack_comment owen 10 c c)"

r_e() { reaction e1 owen HEART 12; }
ack r_e <<ROWS
$(row p2 owen 10 '## Plan' edited=13
  row go owen 13 'Go')
ROWS
run acknowledged 7
check SKILL-14.7 "e: a reaction older than the plan's edit does not count" 0 "" "$(ack_comment owen 13 go Go)"

ack : <<ROWS
$(row p1 owen 01 '## Plan'
  plan_p2
  row p3 mia 11 '## Plan')
ROWS
run acknowledged 7
LOG="comments 7,reactions p2"
check SKILL-14.7 "f: the reactions of the newest plan by someone with a role" 1 "$NOBODY"

reset
row p3 mia 11 '## Plan' | of7
run acknowledged 7
LOG="comments 7"
check SKILL-14.7 "g: no plan by someone with a role" 1 'comments.sh: #7 has no "## Plan" by someone with a role'

reset
{ plan_p2; row w owen 13 Wait; } | of7
{
  reaction h1 mona THUMBS_UP 12
  reaction h2 owen THUMBS_DOWN 05
  reaction h3 mia THUMBS_DOWN 05
  page reactions null
} > "$D/reactions_p2"
has_role mona
run acknowledged 7
check SKILL-14.7 "h: a thumbs-down by someone with a role is printed too" 0 "" \
  "$(ack_reaction mona 12 THUMBS_UP)" "$(ack_comment owen 13 w Wait)" "$(thumb plan owen p2)"

# --- The filters: gh's answers to rows --------------------------------------

# pages <call file> <fixture...>: the stub runs the script's filter on each.
pages() {
  _name=$1
  shift
  for _f in "$@"; do printf '%s\n' "$FIX/$_f"; done > "$D/$_name.json"
}

# rows <id> <desc> <call file>: the rows the filter made, in any order, are
# those on stdin.
rows() {
  LC_ALL=C sort > "$T/exp.rows"
  if [ -f "$D/$3.rows" ] && LC_ALL=C sort "$D/$3.rows" | cmp -s "$T/exp.rows" -; then
    ok "$1" "$2"
  else
    bad "$1" "$2"
    LC_ALL=C sort "$D/$3.rows" 2>/dev/null | diff "$T/exp.rows" - | head -n 8 | cut -c 1-300
  fi
}

# output <id> <desc> <expected stdout spec...>: the output of the last run,
# expected from the rows in $T/want.rows and never from those the filter made.
output() {
  _oid=$1 _od=$2
  shift 2
  reset
  : > "$D/log"
  cp "$T/want.rows" "$D/want"
  check "$_oid" "$_od" 0 "" "$@"
}

# 200 times é, the head of both long bodies below.
E=éééééééééé
E=$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E$E

filters() {
  reset
  pages comments_7 comments-page1.json comments-page2.json
  run objections 7 8
  {
    row f1 owen 01 '## Plan' body='## Plan \t\r\n\r\nthe plan'
    row f2 mona 02 'a\tTAB, \"quotes\", a back\\slash and é漢→'
    row f3 kim 03 'three' role=true
    down 7 f3 k1 bob
    more 7 f3
    row f4 liz 04 'four'
    row f5 ann 05 'five' edited=07
    down 7 null k2 max
    page comments 7 true
    row f6 bob 06 'six'
    row f7 max 08 'hidden'
    row f8 mia 09 ''
    row f9 null 10 'nine'
    row f10 lint 11 'ten'
    down 7 null k2 max
    page comments 7
  } > "$T/want.rows"
  rows SKILL-14.3 "filters a: the rows of every author, text and page" comments_7 < "$T/want.rows"
  output SKILL-14.3 "filters a: the output of two recorded pages" \
    o:f2 o:f3 o:f4 o:f5 o:f6 o:f7 o:f8 o:f9 "$(thumb issue max n7)" l:f10:bot complete

  reset
  pages comments_7 comments-length.json
  run objections 7 8
  {
    row g1 mia 01 "$E"
    row g2 mia 02 "${E}é" head="$E" cut=true
    page comments 7
  } > "$T/want.rows"
  rows "text SKILL-14.6" "filters b: 200 and 201 characters" comments_7 < "$T/want.rows"
  output "text SKILL-14.6" "filters b: both are printed whole" o:g1 o:g2 complete

  reset
  pages reviews_8 reviews.json
  run objections 7 8
  {
    review rv1 owen 05 APPROVED ''
    review rv2 mia 06 CHANGES_REQUESTED 'no'
    review rv3 mia 03 PENDING ''
    page reviews 8
  } > "$T/want.rows"
  rows SKILL-14.3 "filters c: a review's time and an empty body" reviews_8 < "$T/want.rows"
  output SKILL-14.3 "filters c: the output of the reviews" o:rv2 complete

  reset
  pages threads_8 threads.json
  run objections 7 8
  unread SKILL-14.5 "filters d: a thread with more replies is a failed read" "all replies in review thread t3: more than 100"
  {
    thread t1 true mona a.sh 3
    reply t1 v1 mia 01 'one'
    thread t2 true null b.sh null
    reply t2 v2 mia 02 'two'
    thread t3 false null c.sh 9 true
    reply t3 v3 claude 03 'three'
    page threads 8
  } > "$T/want.rows"
  rows SKILL-14.5 "filters d: the rows of the threads" threads_8 < "$T/want.rows"

  reset
  plan_p2 | of7
  has_role mona
  pages reactions_p2 reactions.json
  run acknowledged 7
  check SKILL-14.7 "filters e: the output of the reactions" 0 "" "$(ack_reaction mona 12 THUMBS_UP)"
  {
    reaction e1 mona THUMBS_UP 12
    reaction e2 null HEART 13
    page reactions null
  } > "$T/want.rows"
  rows SKILL-14.7 "filters e: the rows of a user and a deleted one" reactions_p2 < "$T/want.rows"

  reset
  pages one_e1 one-comment.json
  { row e1 owen 01 '## Test' num=null; page one null; } > "$T/want.rows"
  run show e1
  rows SKILL-14.2 "filters f: a comment" one_e1 < "$T/want.rows"
  output SKILL-14.2 "filters f: show of a comment" s:e1:record
  { row e2 mia 02 'a reply' num=null type=reply; page one null; } > "$T/want.rows"
  pages one_e2 one-reply.json
  run show e2
  rows SKILL-14.2 "filters f: a reply in a thread" one_e2 < "$T/want.rows"
  output SKILL-14.2 "filters f: show of a reply in a thread" s:e2:person
  { review e3 claude 05 COMMENTED 'a review' num=null; page one null; } > "$T/want.rows"
  pages one_e3 one-review.json
  run show e3
  rows SKILL-14.2 "filters f: a review" one_e3 < "$T/want.rows"
  output SKILL-14.2 "filters f: show of a review" s:e3:bot
  pages one_e5 one-edited.json
  {
    row e5 owen 05 '## Test' num=null edited=07 body='## Test\n\nwait'
    printf '"original"\t"e5"\t"## Test"\n'
    page one null
  } > "$T/want.rows"
  run show e5
  rows SKILL-14.4 "filters f: an edited comment and its first version" one_e5 < "$T/want.rows"
  output SKILL-14.4 "filters f: show of an edited comment" s:e5:record 'original {"id":"e5","body":"## Test"}'
  reset
  pages one_e4 one-issue.json
  run show e4
  unread SKILL-14.2 "filters f: an issue is nothing to show" "e4"
  page one null > "$T/want.rows"
  rows SKILL-14.2 "filters f: an issue gives no text row" one_e4 < "$T/want.rows"
}

if command -v jq > /dev/null 2>&1; then
  filters
else
  echo "skip: jq is not installed, the filter cases did not run"
fi

echo "comments_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
