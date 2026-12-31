#!/usr/bin/env sh
# Test merge-check.sh, which says for each criterion of Merge whether a pull
# request meets it.
#
#   sh scripts/tests/merge-check_test.sh
#
# Covers the script cases of SKILL-8.18 and SKILL-8.19; they are in
# docs/changes/376-merge-check/test-design.md. Those of SKILL-8.20 are in
# docs/changes/375-check-never-ran/test-design.md, and those for the systems of
# ci.yml and a run that has not finished in
# docs/changes/434-skip-passed-systems/test-design.md, less macOS, which #485 took
# out: there o and q want its check, here they do not. Proves SKILL-15.6 and
# SKILL-15.7, whose cases are in docs/changes/492-short-path/test-design.md. The
# script runs from a folder of copies, against a stub named gh and stubs of ci.sh
# and comments.sh, so no network and no real gh is used; short-path.sh is the real
# one but in the cases of its failed reads, and the R cases and SKILL-15.6 r run the
# real ci.sh and comments.sh. The
# stubs print recorded rows; where jq is installed, the filter cases make the gh
# stub run the script's own filters on JSON instead. Every case has a folder
# with the answers that differ from the base fixture; the cases run at most 8 at
# a time and are compared and reported afterwards, in order. But for those of
# SKILL-15, which start "ok SKILL-15.<n>:", the cases do not prove a scenario,
# only the runs do, so the lines start "ok text". Prints one line per case and a
# summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPTS=$HERE/..

PASS=0
FAIL=0
NL='
'

# --- The folders ------------------------------------------------------------

T=$(mktemp -d)
trap 'wait; rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM

# The folders of the cases, made with one mkdir.
CASES=260
set --
i=0
while [ $i -lt $CASES ]; do
  i=$((i + 1))
  set -- "$@" "$T/c/$i"
done
mkdir "$T/c" "$T/bin" "$T/badawk" "$T/base" "$T/fake" "$T/real" "$T/nolib" "$T/q" "$@"

cp "$SCRIPTS/merge-check.sh" "$SCRIPTS/lib.sh" "$SCRIPTS/short-path.sh" "$T/fake/"
cp "$SCRIPTS/merge-check.sh" "$SCRIPTS/lib.sh" "$SCRIPTS/ci.sh" "$SCRIPTS/comments.sh" \
  "$SCRIPTS/short-path.sh" "$T/real/"
cp "$SCRIPTS/merge-check.sh" "$T/nolib/"

# --- The stubs --------------------------------------------------------------

# answer <call> <file>: log the call and give its answer: the file of that name
# in the case's folder, else in the base folder; status and standard error only
# from the case. Sourced by the stubs, which so start no process but for jq.
cat > "$T/answer.sh" <<'STUB'
bad() { printf 'unknown call: %s\n' "$*" >> "$STUB_DIR/log"; exit 97; }
answer() {
  printf '%s\n' "$1" >> "$STUB_DIR/log"
  name=$2 rc=0 file=$STUB_DIR/$2
  [ -f "$file" ] || file=$BASE_DIR/$name
  if [ -f "$STUB_DIR/$name.json" ]; then
    jq -r "$filter" "$STUB_DIR/$name.json" > "$STUB_DIR/$name.raw" || exit 1
    tr -d '\r' < "$STUB_DIR/$name.raw" > "$STUB_DIR/$name.rows"
    file=$STUB_DIR/$name.rows
  fi
  [ -f "$file" ] || bad "no answer for $1"
  line=""
  while IFS= read -r line; do printf '%s\n' "$line"; done < "$file"
  printf '%s' "$line"
  if [ -f "$STUB_DIR/$name.err" ]; then
    read -r line < "$STUB_DIR/$name.err"
    printf '%s\n' "$line" >&2
  fi
  if [ -f "$STUB_DIR/$name.rc" ]; then read -r rc < "$STUB_DIR/$name.rc"; fi
  exit "$rc"
}
STUB

# The reads of merge-check.sh, and for the R cases those of ci.sh and
# comments.sh. Any other call or argument exits 97.
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
. "$ANSWER"
filter="" paged="" owner="" repo="" n="" pr="" sha="" dir="" query="" url=""
case "$1 ${2-}" in
  "pr checks")
    # The fields tell the read of merge-check.sh from that of ci.sh.
    [ $# -eq 7 ] && [ "$4 $6" = "--json --jq" ] || bad "$@"
    filter=$7
    case $5 in
      name,bucket,state,link) answer "checks $3" "checks_$3" ;;
      name,bucket,link) answer "checks $3" "ci-checks_$3" ;;
      *) bad "$@" ;;
    esac ;;
  "api "*) shift ;;
  *) bad "$@" ;;
esac
while [ $# -gt 0 ]; do
  case $1 in
    --paginate) paged=1 ;;
    --jq) filter=$2; shift ;;
    -f|-F)
      case $2 in
        "owner={owner}") owner=1 ;;
        "repo={repo}") repo=1 ;;
        n=*) n=${2#n=} ;;
        pr=*) pr=${2#pr=} ;;
        sha=*) sha=${2#sha=} ;;
        dir=*) dir=${2#dir=} ;;
        query=*) query=${2#query=} ;;
        *) bad "$2" ;;
      esac
      shift ;;
    graphql|repos/*) url=$1 ;;
    *) bad "$1" ;;
  esac
  shift
done
if [ "$url" = graphql ]; then
  [ "$owner$repo" = 11 ] || bad "graphql without owner and repo"
fi
case $url in
  graphql)
    case $query in
      "query merge("*) answer "merge $n $pr" "merge_${n}_$pr" ;;
      "query adrs("*) [ -z "$n$pr" ] || bad "adrs $n $pr"; answer adrs adrs ;;
      "query head("*) [ -z "$n" ] || bad "head $n"; answer "head $pr" "head_$pr" ;;
      "query ready("*) answer "ready $n" "ready_$n" ;;
      "query workflows("*) answer "workflows $sha" "workflows_$sha" ;;
      "query comments("*) answer "comments $n" "comments_$n" ;;
      "query reviews("*) answer "reviews $n" "reviews_$n" ;;
      "query threads("*) answer "threads $n" "threads_$n" ;;
      *) bad "$query" ;;
    esac ;;
  "repos/{owner}/{repo}/pulls/7/files?per_page=100")
    [ -n "$paged" ] || bad "files without --paginate"
    answer "files 7" files_7 ;;
  "repos/{owner}/{repo}/actions/runs?head_sha="*"&event=pull_request&per_page=100")
    id=${url#*head_sha=}
    id=${id%%"&"*}
    answer "runs $id" "runs_$id" ;;
  "repos/{owner}/{repo}/actions/runs/"*"/jobs?per_page=100")
    id=${url%/jobs*}
    id=${id##*/}
    answer "count $id" "count_$id" ;;
  "repos/{owner}/{repo}/actions/runs/"*"/jobs?filter=all&per_page=100")
    [ -n "$paged" ] || bad "jobs without --paginate"
    id=${url%/jobs*}
    id=${id##*/}
    answer "jobs $id" "jobs_$id" ;;
  "repos/{owner}/{repo}/actions/runs/"*)
    id=${url##*/}
    case $id in (''|*[!0-9]*) bad "$url" ;; esac
    [ "$filter" = .run_attempt ] || bad "$url $filter"
    answer "run $id" "run_$id" ;;
  *) bad "$url" ;;
esac
STUB

cat > "$T/fake/ci.sh" <<'STUB'
#!/bin/sh
. "$ANSWER"
case "$# $*" in
  "2 since-ready "* | "2 never-ran 7") answer "$1 $2" "${1}_$2" ;;
  *) bad "ci.sh $*" ;;
esac
STUB
cat > "$T/fake/comments.sh" <<'STUB'
#!/bin/sh
. "$ANSWER"
case "$# ${1-}" in
  "3 newest")
    case $3 in
      "## AI review") answer "newest $2" "newest_$2" ;;
      "## Short path") kind=newest-short ;;
      "## Test") kind=newest-test ;;
      *) bad "comments.sh $*" ;;
    esac
    # There is such a record only in a case that has its file.
    if [ ! -f "$STUB_DIR/${kind}_$2" ]; then echo "$kind $2" >> "$STUB_DIR/log"; exit 1; fi
    answer "$kind $2" "${kind}_$2" ;;
  "3 objections") answer "objections $2 $3" "objections_$2_$3" ;;
  *) bad "comments.sh $*" ;;
esac
STUB
printf '#!/bin/sh\nexit 1\n' > "$T/badawk/awk"
chmod 755 "$T/bin/gh" "$T/badawk/awk"
# For the failed reads of short-path.sh: the folder "fake" with a stub of it.
cp "$T"/fake/*.sh "$T/q/"
cat > "$T/q/short-path.sh" <<'STUB'
#!/bin/sh
. "$ANSWER"
[ "$*" = names ] || bad "short-path.sh $*"
answer names names
STUB

PATH="$T/bin:$PATH"
ANSWER=$T/answer.sh
BASE_DIR=$T/base
STUB_DIR=$T/base
export PATH ANSWER BASE_DIR STUB_DIR

gh probe > /dev/null 2>&1
_probe=""
[ -f "$T/base/log" ] && read -r _probe < "$T/base/log"
if [ "$_probe" != "unknown call: probe" ]; then
  echo "FAIL merge-check_test: the gh stub is not the first gh on PATH"
  exit 1
fi

# --- Rows -------------------------------------------------------------------

H=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
O=cccccccccccccccccccccccccccccccccccccccc
P=2026-12-28T
AT10=${P}10:00:00Z
AT11=${P}11:00:00Z

defaults() {
  state=OPEN draft=false head=$H base=main mergeable=MERGEABLE changed=1 oid=$H date=$AT10
  pr_labels="risk:low enhancement" issue_labels="risk:low bug"
  end=end prs=1 more="" pr_row=""
}
# merge: the rows of the merge read from the variables of defaults().
merge() {
  {
    _k=0
    while [ $_k -lt $prs ]; do
      if [ -n "$pr_row" ]; then
        printf '%s\n' "$pr_row"
      else
        printf 'pr\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
          "$state" "$draft" "$head" "$base" "$mergeable" "$changed" "$oid" "$date"
      fi
      _k=$((_k + 1))
    done
    for _l in $pr_labels; do printf 'label\tpr\t%s\n' "$_l"; done
    [ "$more" != pr ] || printf 'more\tpr\n'
    for _l in $issue_labels; do printf 'label\tissue\t%s\n' "$_l"; done
    [ "$more" != issue ] || printf 'more\tissue\n'
    [ -z "$end" ] || printf '%s\n' "$end"
  } > "${1:-$D}/merge_5_7"
}
# labels <of the pull request> <of the issue>: space separated.
labels() {
  pr_labels="$1 enhancement" issue_labels="$2 bug"
  merge
}

# record <created> <body, as in JSON> [edited, as in JSON]
record() {
  printf 'record {"id":"C1","number":7,"type":"comment","kind":"record","login":"mona","role":true,"created":"%s","edited":%s,"state":null,"thread":null,"url":"u","cut":false,"body":"%s"}\n' \
    "$1" "${3:-null}" "$2"
}
BODY="## AI review\\n\\nHead: $H.\\n\\nNo findings."
ROUND="\\nRound 2: local review, whole diff."
comment() { record "$@" > "$D/newest_7"; } # <created> <body> [edited]

check() { printf 'check\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4"; } # <bucket> <state> <link> <name>
checks() { { "$@"; echo end; } > "$D/checks_7"; }                  # <command...>
failed_check() { check fail FAILURE https://ci/1 trace; }

file() { printf 'file\t%s\t%s\t%s\n' "$1" "$2" "${3:-}"; } # <status> <path> [previous]
# files <command...>: the rows, and changedFiles to match.
files() {
  "$@" > "$D/files_7"
  changed=0
  while read -r _line; do changed=$((changed + 1)); done < "$D/files_7"
  merge
}
entries() { { for _n in "$@"; do printf 'name\t%s\n' "$_n"; done; echo end; } > "$D/adrs"; }
new_adr() { files file added "docs/adr/$1"; } # <name>

exits() { echo "$2" > "$D/$1.rc"; }   # <call file> <status>
says() { echo "$2" > "$D/$1.err"; }   # <call file> <standard error>
answers() { printf '%s\n' "$2" > "$D/$1"; } # <call file> <line>
silent() { : > "$D/$1"; }             # <call file>
since_no() { answers since-ready_7 "$1"; exits since-ready_7 1; }

# The base fixture.
D=$T/base
defaults
merge
comment "$AT11" "$BODY"
answers since-ready_7 "yes: x"
checks check pass SUCCESS https://ci/0 trace
answers objections_5_7 complete
files file modified README.md
answers head_7 "$H"
entries 0001-a.md 0015-x.md README.md template.md

# --- The cases --------------------------------------------------------------

N=0

# new <id> <case>: a folder of its own, the base fixture and OK as expected.
new() {
  N=$((N + 1))
  [ $N -le $CASES ] || { echo "FAIL merge-check_test: more than $CASES cases"; exit 1; }
  D=$T/c/$N
  printf '%s: %s\n' "$1" "$2" > "$D/title"
  defaults
  w_head="head: $H" w_tier="tier: low" w_adr=""
  w_draft="met: Draft" w_risk="met: Risk" w_review="met: AI review" w_ci="met: CI"
  w_threads="met: Review threads" w_merge="met: Mergeable" w_short="met: Short path"
  w_status="" w_err="" w_calls=""
}

# expected: OK with the lines the case replaced, in WANT, and its status in ST.
expected() {
  WANT="$w_head$NL$w_tier$NL${w_adr:+$w_adr$NL}$w_draft$NL$w_risk$NL$w_review$NL$w_ci$NL$w_threads$NL$w_merge$NL$w_short${NL}complete"
  ST=0
  case $NL$WANT in
    *"$NL- "*) ST=1 ;;
  esac
  [ -z "$w_status" ] || ST=$w_status
}

# start <folder of the script> <argument...>: queue the run of the case; run_all
# runs the queue. No argument holds a space.
start() {
  _dir=$1
  shift
  printf '%s\n%s\n' "$_dir" "$*" > "$D/run"
}

# run_case: run the case in $D. With a folder "second" in it, its files replace
# the answers after the first run, and the script runs again.
run_case() {
  { read -r _dir; read -r _args; } < "$D/run"
  STUB_DIR=$D
  _path=$PATH
  [ ! -f "$D/badawk" ] || PATH="$T/badawk:$PATH"
  # shellcheck disable=SC2086 # the arguments are split on purpose
  sh "$_dir/merge-check.sh" $_args > "$D/out" 2> "$D/err"
  echo $? > "$D/rc"
  if [ -d "$D/second" ]; then
    mv "$D/out" "$D/out1"
    mv "$D/rc" "$D/rc1"
    rm -f "$D/log"
    mv "$D"/second/* "$D"/ 2> /dev/null
    sh "$_dir/merge-check.sh" $_args > "$D/out" 2> "$D/err"
    echo $? > "$D/rc"
  fi
  PATH=$_path
}

# 8 workers, each with every eighth case: no more than 8 at a time, and none
# waits for the slowest of a batch.
run_all() {
  _w=0
  while [ $_w -lt 8 ]; do
    _w=$((_w + 1))
    {
      _c=$_w
      while [ $_c -le $N ]; do
        D=$T/c/$_c
        run_case
        _c=$((_c + 8))
      done
    } &
  done
  wait
}

save() { # what is expected, for the report
  echo "$ST" > "$D/want.status"
  printf '%s' "${WANT:+$WANT$NL}" > "$D/want.out"
  [ -z "$w_err" ] || printf '%s\n' "$w_err" > "$D/want.err"
  [ -z "$w_calls" ] || printf '%s' "$w_calls" > "$D/want.calls"
}

# ok [folder of the script]: the case answers, with OK and what it replaced.
ok() {
  expected
  save
  start "${1:-$T/fake}" 5 7
}

R1="merge 5 7${NL}newest 7${NL}newest-short 7${NL}since-ready 7${NL}"
R2="checks 7${NL}objections 5 7${NL}files 7${NL}"
ALL="$R1$R2"
# upto <call>: the calls of the base fixture up to this one.
upto() {
  case $1 in
    adrs) w_calls="$ALL${1}$NL" ;;
    "head 7") w_calls="$ALL$1$NL" ;;
    *) w_calls="${ALL%%"$1$NL"*}$1$NL" ;;
  esac
}
# no [last line of standard error]: exit 3 and nothing on standard output.
no() {
  WANT="" ST=3
  [ $# -eq 0 ] || w_err=$1
  save
  start "$T/fake" 5 7
}
cannot() { no "merge-check.sh: could not read $1"; }
unexpected() { no "merge-check.sh: unexpected answer from $1"; }

REVIEW="- AI review: no ## AI review comment newer than and naming the head commit $H"
LOCAL_medium="- AI review: no local review of the whole diff, which risk:medium needs"
LOCAL_high="- AI review: no local review of the whole diff, which risk:high needs"
LOCAL_critical="- AI review: no local review of the whole diff, which risk:critical needs"
RUN="- CI: no run on $H since the pull request was marked ready"
NOLABEL="- Risk: the pull request has no risk:* label"
FAILED="- CI: trace FAILURE, https://ci/1"
DRAFT="- Draft: the pull request is a draft"

K=SKILL-8.18

# Met, and the tier.
new $K "a: the base fixture"
w_calls="${ALL}head 7$NL"
A=$N
ok
new $K "b: risk:medium on both, no local review"
labels risk:medium risk:medium
w_tier="tier: medium" w_review=$LOCAL_medium
ok
for _t in medium high critical; do
  new $K "c: risk:$_t on both, a local review"
  labels risk:$_t risk:$_t
  comment "$AT11" "$BODY$ROUND"
  w_tier="tier: $_t"
  ok
done
new $K "d: low on the pull request, high on the issue"
labels risk:low risk:high
comment "$AT11" "$BODY$ROUND"
w_tier="tier: high"
ok
new $K "d: high on the pull request, low on the issue"
labels risk:high risk:low
comment "$AT11" "$BODY$ROUND"
w_tier="tier: high"
ok
new $K "d: low on the pull request, medium on the issue"
labels risk:low risk:medium
w_tier="tier: medium" w_review=$LOCAL_medium
ok
new $K "e: low and medium on the pull request, none on the issue"
labels "risk:low risk:medium" ""
comment "$AT11" "$BODY$ROUND"
w_tier="tier: medium"
ok

# One criterion not met.
new $K "f: a draft"
draft=true
merge
since_no "no: the pull request is a draft"
w_draft=$DRAFT
w_ci="$RUN$NL  no: the pull request is a draft"
ok
new $K "g: no risk label on the pull request"
labels "" risk:medium
comment "$AT11" "$BODY$ROUND"
w_tier="tier: medium" w_risk=$NOLABEL
ok
new $K "h: no risk label on either"
labels "" ""
w_tier="tier: none" w_risk=$NOLABEL
ok
new $K "i: unknown labels, once each, the pull request's first"
labels "risk:low risk:huge" "risk:huge Risk:High"
w_risk="- Risk: unknown label risk:huge$NL- Risk: unknown label Risk:High"
ok
new $K "j: only an unknown label on the pull request"
labels risk:huge ""
w_tier="tier: none" w_risk="- Risk: unknown label risk:huge"
ok
new $K "k: no AI review comment"
silent newest_7
exits newest_7 1
w_review=$REVIEW
ok
new $K "l: created the same second as the head commit"
comment "$AT10" "$BODY"
w_review=$REVIEW
ok
new $K "l: created before the head commit, edited after it"
comment "${P}09:00:00Z" "$BODY" "\"$AT11\""
w_review=$REVIEW
ok

A7=aaaaaaa
for _body in "Head: $O." "Head: $A7" "Head: a$H" "Commit: $H" "Ahead: $H" "The Head: $H" \
  "Head:\\n$H" "- x.sh:1: fixed in $H"; do
  new $K "m: a body with $_body"
  comment "$AT11" "## AI review\\n\\n$_body"
  w_review=$REVIEW
  ok
done
new $K "n: Head in bold, the sha in code marks"
comment "$AT11" "## AI review\\n\\n**Head:** \`$H\`"
ok
new $K "n: a list line after CRLF"
comment "$AT11" "## AI review\\r\\n- Head: $H. Round 1: x."
ok
new $K "o: a backslash and an n in the text are no new line"
comment "$AT11" "## AI review\\n\\nx \\\\nHead: $H"
w_review=$REVIEW
ok
new $K "o: the word created in the body is not the field"
comment "${P}09:00:00Z" "$BODY\\n\\\"created\\\":\\\"$AT11\\\""
w_review=$REVIEW
ok

new $K "p: risk:high without a local review"
labels risk:high risk:high
w_tier="tier: high" w_review=$LOCAL_high
ok
new $K "p: risk:critical on the issue alone without a local review"
labels risk:low risk:critical
w_tier="tier: critical" w_review=$LOCAL_critical
ok
new $K "q: rounds that are no local review of the whole diff"
labels risk:high risk:high
comment "$AT11" "$BODY\\nRound 1: the workflow's review, x.\\nRound 2: local review of the fixes.\\nRound 3: no local review, whole diff."
w_tier="tier: high" w_review=$LOCAL_high
ok
new $K "r: the round as a list line in code marks"
labels risk:high risk:high
comment "$AT11" "$BODY\\n- \`Round 1: local review, whole diff.\`"
w_tier="tier: high"
ok
new $K "s: risk:high without a comment"
labels risk:high risk:high
silent newest_7
exits newest_7 1
w_tier="tier: high" w_review="$REVIEW$NL$LOCAL_high"
ok
new $K "s: risk:high, a local review in a comment older than the head"
labels risk:high risk:high
comment "${P}09:00:00Z" "$BODY$ROUND"
w_tier="tier: high" w_review=$REVIEW
ok

new $K "t: no CI run since ready"
since_no "no: no run of x on $H"
w_ci="$RUN$NL  no: no run of x on $H"
ok
new $K "t: no CI run since ready and a failed check"
since_no "no: no run of x on $H"
checks failed_check
w_ci="$RUN$NL  no: no run of x on $H$NL$FAILED"
ok

u_checks() {
  check fail FAILURE https://ci/1 a
  check pass SUCCESS https://ci/0 p
  check cancel CANCELLED https://ci/2 b
  check pending IN_PROGRESS "" "c d"
}
U="- CI: a FAILURE, https://ci/1$NL- CI: b CANCELLED, https://ci/2$NL- CI: c d IN_PROGRESS"
new $K "u: failed, cancelled and pending checks, gh exits 1"
checks u_checks
exits checks_7 1
answers never-ran_7 "no: a failed"; exits never-ran_7 1
w_ci=$U
ok
v_checks() {
  check fail FAILURE https://ci/1 review
  check cancel CANCELLED https://ci/2 review
  check pending IN_PROGRESS https://ci/3 review
  check skipping SKIPPED https://ci/4 x
}
new $K "v: the review check and a skipped one, gh exits 8"
checks v_checks
exits checks_7 8
ok
new $K "v: gh says no checks reported"
silent checks_7
exits checks_7 1
says checks_7 "no checks reported on the 'x' branch"
ok
new $K "v: end alone"
checks :
ok
new $K "v: CI not applicable"
answers since-ready_7 "not applicable: x"
ok
new $K "w: a check named review / x is not left out"
checks check fail FAILURE https://ci/1 "review / x"
w_ci="- CI: review / x FAILURE, https://ci/1"
ok

# thread <path, as in JSON> <line> <login>
thread() {
  printf 'thread {"id":"T1","path":"%s","line":%s,"kind":"person","login":"%s","comment":"C1","url":"u"}\n' "$1" "$2" "$3"
}
others() {
  echo 'objection {"id":"C2","login":"mona","body":"thread {\"path\":\"z\",\"line\":1,\"login\":\"z\"}"}'
  echo 'thumbs-down {"on":"issue","login":"mona"}'
  echo 'later {"id":"C3","login":"mona","body":"x"}'
}
two_threads() {
  others
  thread 'a \"b\".md' 3 mona
  thread x.sh null ghost
  others
  echo complete
}
THREAD1='- Unresolved review thread: a "b".md:3, started by mona'
new $K "x: two unresolved threads"
two_threads > "$D/objections_5_7"
w_threads="$THREAD1$NL- Unresolved review thread: x.sh, started by ghost"
ok
new $K "y: an objection, a thumbs-down and a later are for the skill"
{ others; echo complete; } > "$D/objections_5_7"
ok

new $K "z: conflicts with the base"
mergeable=CONFLICTING base=release/1
merge
w_merge="- Mergeable: the pull request conflicts with release/1"
ok
new $K "z: closed"
state=CLOSED
merge
w_merge="- Mergeable: the pull request is not open"
ok
new $K "z: merged, mergeability unknown"
state=MERGED mergeable=UNKNOWN
merge
w_merge="- Mergeable: the pull request is not open"
ok
new $K "aa: mergeability unknown"
mergeable=UNKNOWN
merge
w_merge="met: Mergeable$NL  GitHub has not worked out yet whether it conflicts"
ok
new $K "ab: all at once"
draft=true mergeable=CONFLICTING base=release/1
labels "" ""
silent newest_7
exits newest_7 1
since_no "no: the pull request is a draft"
checks failed_check
two_threads > "$D/objections_5_7"
w_tier="tier: none" w_draft=$DRAFT w_risk=$NOLABEL w_review=$REVIEW
w_ci="$RUN$NL  no: the pull request is a draft$NL$FAILED"
w_threads="$THREAD1$NL- Unresolved review thread: x.sh, started by ghost"
w_merge="- Mergeable: the pull request conflicts with release/1"
ok
_at='@'
new $K "ac: an at-sign before the name of Claude in a check's name"
checks check fail FAILURE https://ci/1 "${_at}Claude x"
w_ci="- CI: ?Claude x FAILURE, https://ci/1"
ok

# ADRs. The base adrs answer is main with 0001-a.md, 0015-x.md and two others.
WITH_ADRS="${ALL}adrs${NL}head 7$NL"
new $K "ad: a free ADR number"
new_adr 0016-new.md
w_adr="adr: docs/adr/0016-new.md free" w_calls=$WITH_ADRS
ok
new $K "ad: main without docs/adr"
new_adr 0016-new.md
answers adrs end
w_adr="adr: docs/adr/0016-new.md free" w_calls=$WITH_ADRS
ok
TAKEN="adr: docs/adr/0015-new.md taken by docs/adr/0015-x.md"
new $K "ae: a taken ADR number"
new_adr 0015-new.md
w_adr=$TAKEN w_calls=$WITH_ADRS
ok
af_files() {
  file renamed docs/adr/0016-b.md docs/adr/0014-b.md
  file copied docs/adr/0015-c.md docs/x.md
}
new $K "af: a renamed and a copied ADR"
files af_files
w_adr="adr: docs/adr/0016-b.md free${NL}adr: docs/adr/0015-c.md taken by docs/adr/0015-x.md"
ok
ag_files() {
  file modified docs/adr/0015-x.md
  file changed docs/adr/0015-x.md
  file removed docs/adr/0015-x.md
  file added docs/adr/README.md
  file added docs/adr/template.md
  file added docs/adr/16-x.md
  file added docs/adr/0016-x/y.md
  file added x/docs/adr/0016-x.md
  file renamed docs/adr/0016-x.md docs/adr/0016-x.md
}
new $K "ag: no added ADR"
files ag_files
w_calls="${ALL}head 7$NL"
ok
new $K "ah: the same file is on main"
new_adr 0015-x.md
w_adr="adr: docs/adr/0015-x.md free"
ok
new $K "ai: a taken number and a failed check"
new_adr 0015-new.md
checks failed_check
w_adr=$TAKEN w_ci=$FAILED
ok

# Failed reads.
M="pull request #7 and issue #5"
merge_fails() { upto "merge 5 7"; cannot "$M"; } # after new and the change
new $K "aj: merge, gh exits 1 after whole rows"; exits merge_5_7 1; merge_fails
new $K "aj: merge, no output"; silent merge_5_7; merge_fails
new $K "aj: merge, no end"; end=""; merge; merge_fails
new $K "aj: merge, no pr row"; prs=0; merge; merge_fails
new $K "aj: merge, two pr rows"; prs=2; merge; merge_fails
new $K "aj: merge, a row with a field less"
pr_row=$(printf 'pr\tOPEN\tfalse\t%s\tMERGEABLE\t1\t%s\t%s' "$H" "$H" "$AT10"); merge; merge_fails
new $K "aj: merge, more labels on the pull request"; more=pr; merge; merge_fails
new $K "aj: merge, more labels on the issue"; more=issue; merge; merge_fails
new $K "aj: merge, draft null"; draft=null; merge; merge_fails
new $K "aj: merge, mergeable NEW"; mergeable=NEW; merge; merge_fails
new $K "aj: merge, state NEW"; state=NEW; merge; merge_fails
new $K "aj: merge, a head that is no sha"; head=main oid=main; merge; merge_fails
new $K "aj: merge, a commit that is not the head"; oid=$O; merge; merge_fails
new $K "aj: merge, an empty time"; date=""; merge; merge_fails

new $K "ak: comments.sh newest exits 3"
silent newest_7; exits newest_7 3; says newest_7 "comments.sh: could not read the comments of #7"
upto "newest 7"
no "comments.sh: could not read the comments of #7"
new $K "ak: comments.sh objections exits 3"
silent objections_5_7; exits objections_5_7 3; says objections_5_7 "comments.sh: could not read the reviews of #7"
upto "objections 5 7"
no "comments.sh: could not read the reviews of #7"
new $K "ak: ci.sh since-ready exits 3"
silent since-ready_7; exits since-ready_7 3; says since-ready_7 "ci.sh: could not read the runs on $H"
upto "since-ready 7"
no "ci.sh: could not read the runs on $H"

new $K "al: comments.sh newest exits 2"
silent newest_7; exits newest_7 2
upto "newest 7"
no "merge-check.sh: comments.sh newest ended with status 2"
new $K "al: comments.sh objections exits 1"
silent objections_5_7; exits objections_5_7 1
upto "objections 5 7"
no "merge-check.sh: comments.sh objections ended with status 1"
new $K "al: ci.sh since-ready exits 127"
silent since-ready_7; exits since-ready_7 127
upto "since-ready 7"
no "merge-check.sh: ci.sh since-ready ended with status 127"

bad_newest() { upto "newest 7"; unexpected "comments.sh newest"; }
new $K "am: newest without output"; silent newest_7; bad_newest
new $K "am: two records"
{ record "$AT11" "$BODY"; record "$AT11" "$BODY"; } > "$D/newest_7"; bad_newest
new $K "am: a record with created null"
answers newest_7 'record {"id":"C1","created":null,"body":"x"}'; bad_newest
bad_since() { upto "since-ready 7"; unexpected "ci.sh since-ready"; }
new $K "am: since-ready exits 0 without output"; silent since-ready_7; bad_since
new $K "am: since-ready exits 0 with a no"; answers since-ready_7 "no: x"; bad_since
new $K "am: since-ready exits 1 without output"; silent since-ready_7; exits since-ready_7 1; bad_since
new $K "am: since-ready exits 1 with a yes"; since_no "yes: x"; bad_since
bad_objections() { upto "objections 5 7"; unexpected "comments.sh objections"; }
new $K "am: objections without output"; silent objections_5_7; bad_objections
new $K "am: a thread without complete"; thread a.md 3 mona > "$D/objections_5_7"; bad_objections
new $K "am: an unknown line of objections"
printf 'new {}\ncomplete\n' > "$D/objections_5_7"; bad_objections

checks_fail() { upto "checks 7"; cannot "the checks of #7"; }
new $K "an: checks, rows without end"; check pass SUCCESS https://ci/0 trace > "$D/checks_7"; checks_fail
new $K "an: checks, no output and another message"
silent checks_7; exits checks_7 1; says checks_7 "HTTP 502: Bad Gateway"; checks_fail
new $K "an: checks, bucket new"; checks check new SUCCESS https://ci/0 trace; checks_fail
new $K "an: checks, an empty state"; checks check pass "" https://ci/0 trace; checks_fail
new $K "an: checks, a row, no checks reported, no end"
check pass SUCCESS https://ci/0 trace > "$D/checks_7"
exits checks_7 1; says checks_7 "no checks reported on the 'x' branch"; checks_fail

files_fail() { upto "files 7"; cannot "the files of #7"; }
new $K "ao: files, gh exits 1 after all rows"; exits files_7 1; files_fail
new $K "ao: files, 1 row of 2"; changed=2; merge; files_fail
two_files() { file modified a; file modified b; }
new $K "ao: files, 2 rows of 1"; two_files > "$D/files_7"; files_fail
new $K "ao: files, status new"; file new README.md > "$D/files_7"; files_fail

adrs_fail() { upto adrs; cannot "the ADRs on main"; }
new $K "ap: adrs, gh exits 1"; new_adr 0016-new.md; exits adrs 1; adrs_fail
new $K "ap: adrs, no end"; new_adr 0016-new.md; printf 'name\t0001-a.md\n' > "$D/adrs"; adrs_fail

head_fails() { upto "head 7"; cannot "the head of #7"; }
new $K "aq: head, gh exits 1"; exits head_7 1; head_fails
new $K "aq: head, no output"; silent head_7; head_fails
new $K "aq: head, no sha"; answers head_7 main; head_fails
new $K "ar: a criterion not met and the head read fails"
checks u_checks; exits checks_7 1; exits head_7 1
answers never-ran_7 "no: a failed"; exits never-ran_7 1
w_calls="${R1}checks 7${NL}never-ran 7${NL}objections 5 7${NL}files 7${NL}head 7$NL"
cannot "the head of #7"

new $K "as: awk fails"
upto "merge 5 7"
WANT="" ST=3
save
: > "$D/badawk"
start "$T/fake" 5 7
new $K "as: no lib.sh beside the script"
WANT="" ST=3 w_err="merge-check.sh: lib.sh not found next to the script"
save
start "$T/nolib" 5 7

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
} < "$SCRIPTS/merge-check.sh"

# usage_case <case> <standard error> <argument...>: exit 2 and no call.
usage_case() {
  new $K "at: $1"
  WANT="" ST=2 w_err=$2
  : > "$D/want.nocall"
  shift 2
  save
  start "$T/fake" "$@"
}
usage_case "no argument" "$USAGE"
usage_case "one argument" "$USAGE" 5
usage_case "three arguments" "$USAGE" 5 7 8
usage_case "x 7" "merge-check.sh: issue must be a number, got 'x'" x 7
usage_case "5 x" "merge-check.sh: issue must be a number, got 'x'" 5 x
# A ready run that left out what passed: a system is one check, whichever run
# it passed in.
systems_checks() { # <bucket> <state> <link of the Windows check>
  check pass SUCCESS https://ci/0 'trace (ubuntu-latest)'
  check "$1" "$2" "$3" 'trace (windows-latest)'
  check pass SUCCESS https://ci/0 'Gimli systems'
  check skipping SKIPPED https://ci/0 'trace (${{ matrix.os }})'
}
new SKILL-7.15 "m: every system passed and the skipped placeholder"
checks systems_checks pass SUCCESS https://ci/0
ok
new SKILL-7.15 "n: one system failed"
checks systems_checks fail FAILURE https://ci/1
w_ci="- CI: trace (windows-latest) FAILURE, https://ci/1"
ok
# The systems passed on the draft, and the ready run tests nothing again.
draft_checks() { # [<name of a further job>]
  check pass SUCCESS https://ci/0 'trace (ubuntu-latest)'
  check pass SUCCESS https://ci/0 'trace (windows-latest)'
  check pass SUCCESS https://ci/0 'Gimli systems (draft)'
  [ $# -eq 0 ] || check "$@"
}
new SKILL-7.15 "o: only a draft run chose the systems"
checks draft_checks
ok
# One system was never tested on, so it has no check that could be red.
one_system() { check pass SUCCESS https://ci/0 'Gimli systems'; check pass SUCCESS https://ci/0 "trace ($1)"; }
new SKILL-7.15 "o1: no run tested on Windows"
checks one_system ubuntu-latest
w_ci="- CI: no check trace (windows-latest) on $H"
ok
new SKILL-7.15 "o2: no run tested on Linux"
checks one_system windows-latest
w_ci="- CI: no check trace (ubuntu-latest) on $H"
ok
new SKILL-7.15 "p: the ready run's job failed beside a draft's that passed"
checks draft_checks fail FAILURE https://ci/2 'Gimli systems'
w_ci="- CI: Gimli systems FAILURE, https://ci/2"
ok
new SKILL-7.15 "q: no matrix and nothing is red; that the run ended well is for ci.sh, see R5"
checks draft_checks skipping SKIPPED https://ci/2 'trace (${{ matrix.os }})'
ok
new SKILL-7.15 "r: another project has a job called systems, and no trace"
foreign_checks() { check pass SUCCESS https://ci/0 systems; check pass SUCCESS https://ci/0 test; }
checks foreign_checks
ok

usage_case "7 7" "merge-check.sh: issue and pull request are both #7" 7 7

# --- With the real ci.sh and comments.sh ------------------------------------

# The rows of the reads of ci.sh and comments.sh in folder $D.
ready_at() { # <mm of hour 10 when it was marked ready> <mm of the run> [status] [conclusion]
  printf 'false\t%s\t%s\t%s\t%s\n' "${P}09:00:00Z" "${P}10:$1:00Z" "$H" "$O" > "$D/ready_7"
  for _sha in "$H" "$O"; do
    {
      printf 'line\tci.yml\t%s\n' 'on:' '  pull_request:' '    types: [opened, ready_for_review]'
      echo end
    } > "$D/workflows_$_sha"
  done
  printf 'run\t102\t.github/workflows/ci.yml\t%s\t%s\tpull_request\t%s\t%s\npage\t1\n' \
    "${P}10:$2:00Z" "$H" "${3-completed}" "${4-success}" > "$D/runs_$H"
  printf '3\t0\n' > "$D/count_102"
}
page() { printf '"page"\t"%s"\t%s\tfalse\n' "$1" "$2"; } # <query> <number>
# text <number> <type> <id> <thread, as JSON> <first line> <body, as in JSON>
text() {
  printf '"text"\t%s\t"%s"\t"%s"\t"mona"\tfalse\ttrue\t"%s"\tnull\tnull\t%s\t"u"\t"%s"\tfalse\t"%s"\t"%s"\n' \
    "$1" "$2" "$3" "$AT11" "$4" "$5" "$6" "$6"
}
no_texts() {
  page comments 5 > "$D/comments_5"
  page comments 7 > "$D/comments_7"
  page reviews 7 > "$D/reviews_7"
  page threads 7 > "$D/threads_7"
}

new $K "R1: the base fixture with the real siblings"
ready_at 05 06
no_texts
{ text 7 comment C1 null "## AI review" "$BODY"; page comments 7; } > "$D/comments_7"
ok "$T/real"
new $K "R2: a run from before ready, no review, an unresolved thread"
ready_at 30 05
no_texts
{
  printf '"thread"\t7\t"T1"\t"a.md"\t3\tfalse\tnull\tfalse\n'
  text 7 reply C9 '"T1"' x x
  page threads 7
} > "$D/threads_7"
w_review=$REVIEW
w_ci="$RUN$NL  no: run 102, the newest of .github/workflows/ci.yml on $H, is from before ${P}10:30:00Z"
w_threads="- Unresolved review thread: a.md:3, started by mona"
ok "$T/real"
new $K "R3: ci.sh cannot read the runs"
ready_at 05 06
no_texts
exits "runs_$H" 1
WANT="" ST=3 w_err="ci.sh: could not read the runs on $H"
save
start "$T/real" 5 7

new SKILL-8.17 "R4: a run since ready that has not finished"
ready_at 05 06 in_progress
no_texts
{ text 7 comment C1 null "## AI review" "$BODY"; page comments 7; } > "$D/comments_7"
w_ci="$RUN$NL  no: run 102 of .github/workflows/ci.yml on $H has not finished"
ok "$T/real"

new SKILL-8.17 "R5: a run since ready that was cancelled before its matrix, beside green checks"
ready_at 05 06 completed cancelled
no_texts
{ text 7 comment C1 null "## AI review" "$BODY"; page comments 7; } > "$D/comments_7"
w_ci="$RUN$NL  no: run 102 of .github/workflows/ci.yml on $H did not succeed, and no job of it shows that"
ok "$T/real"

# --- SKILL-8.20: a check that never ran -------------------------------------

K=SKILL-8.20
LINUX='trace (ubuntu-latest)'
MAC='trace (macos-latest)'
RUNS_URL=https://github.com/o/r/actions/runs
NEVER="never ran: run 201, job 12, $MAC"
NEVER_LINT="never ran: run 202, job 21, lint"
CANCELLED="- CI: $MAC CANCELLED, $RUNS_URL/201/job/12"
CANCELLED_LINT="- CI: lint CANCELLED, $RUNS_URL/202/job/21"
TO_NEVER="${R1}checks 7${NL}never-ran 7$NL"
NR_ALL="${TO_NEVER}objections 5 7${NL}files 7${NL}head 7$NL"

passed() { check pass SUCCESS $RUNS_URL/201/job/11 "$LINUX"; }
cancelled() { check cancel CANCELLED $RUNS_URL/201/job/12 "${1:-$MAC}"; } # [name]
lint() { check cancel CANCELLED $RUNS_URL/202/job/21 lint; }
nr_checks() { passed; cancelled; }
two_checks() { nr_checks; lint; }
# said <status> [line...]: what never-ran says.
said() {
  _rc=$1
  shift
  : > "$D/never-ran_7"
  [ $# -eq 0 ] || printf '%s\n' "$@" > "$D/never-ran_7"
  exits never-ran_7 "$_rc"
}
# nr <case>: a new case with the fixture NR.
nr() {
  new $K "$1"
  checks nr_checks
  said 0 "$NEVER"
}

nr "a: a check that never ran meets CI"
w_ci="met: CI$NL  $NEVER" w_calls=$NR_ALL
ok
nr "b: two, in the order ci.sh gives"
checks two_checks
said 0 "$NEVER_LINT" "$NEVER"
w_ci="met: CI$NL  $NEVER_LINT$NL  $NEVER"
ok
c_checks() {
  check pass SUCCESS https://ci/0 trace
  check cancel CANCELLED $RUNS_URL/300/job/1 review
}
new $K "c: only the review check is cancelled, so never-ran is not asked"
checks c_checks
w_calls="${ALL}head 7$NL"
ok
nr "d: the run was not re-run"
said 1 "no: run 201 was not re-run yet"
w_ci=$CANCELLED
ok
e_case() { # <bucket> <state>
  nr "e: a $1 check beside it, though never-ran says yes"
  { nr_checks; check "$1" "$2" https://ci/1 a; echo end; } > "$D/checks_7"
  w_ci="$CANCELLED$NL- CI: a $2, https://ci/1"
  ok
}
e_case fail FAILURE
e_case pending IN_PROGRESS
skipped_checks() { check skipping SKIPPED $RUNS_URL/201/job/11 "$LINUX"; cancelled; }
review_passed() { check pass SUCCESS $RUNS_URL/300/job/1 review; cancelled; }
for _f in skipped_checks review_passed; do
  nr "f: no check passed, $_f"
  checks $_f
  w_ci=$CANCELLED
  ok
done
g_case() { # <case> <line of never-ran...>
  nr "g: $1"
  shift
  said 0 "$@"
  w_ci=$CANCELLED
  ok
}
g_case "the line has another job" "never ran: run 201, job 13, $MAC"
g_case "the line has another run" "never ran: run 202, job 12, $MAC"
g_case "the line has another name" "never ran: run 201, job 12, $LINUX"
g_case "a line too many" "$NEVER" "$NEVER_LINT"
nr "h: a line too few"
checks two_checks
w_ci="$CANCELLED$NL$CANCELLED_LINT"
ok
nr "i: no CI run since ready, and no line for the check"
since_no "no: no run of x on $H"
w_ci="$RUN$NL  no: no run of x on $H" w_calls=$NR_ALL
ok
nr "j: ci.sh never-ran exits 3"
said 3
says never-ran_7 "ci.sh: could not read run 201"
w_calls=$TO_NEVER
no "ci.sh: could not read run 201"
nr "k: ci.sh never-ran exits 2"
said 2
w_calls=$TO_NEVER
no "merge-check.sh: ci.sh never-ran ended with status 2"
l_case() { # <case> <status> [line...]
  nr "l: $1"
  shift
  said "$@"
  w_calls=$TO_NEVER
  unexpected "ci.sh never-ran"
}
l_case "exit 0 without output" 0
l_case "exit 0, a line without IDs" 0 "never ran: $MAC"
l_case "exit 0 with a no" 0 "no: x"
l_case "exit 1 without output" 1
l_case "exit 1 with a yes" 1 "$NEVER"
claude_checks() { passed; cancelled "${_at}Claude x"; }
nr "m: an at-sign before the name of Claude"
checks claude_checks
said 0 "never ran: run 201, job 12, ${_at}Claude x"
w_ci="met: CI$NL  never ran: run 201, job 12, ?Claude x"
ok

new $K "R4: NR with the real siblings"
ready_at 05 06
no_texts
{ text 7 comment C1 null "## AI review" "$BODY"; page comments 7; } > "$D/comments_7"
checks nr_checks
{
  printf 'check\tpass\t%s\t%s\n' "$RUNS_URL/201/job/11" "$LINUX"
  printf 'check\tcancel\t%s\t%s\n' "$RUNS_URL/201/job/12" "$MAC"
  echo end
} > "$D/ci-checks_7"
echo 2 > "$D/run_201"
{
  printf 'job\t%s\tsuccess\t5\t%s\t%s\t10:01\n' 1 "$LINUX" 1 11 "$LINUX" 2
  printf 'job\t%s\tcancelled\t0\t%s\t%s\t%s\n' 2 "$MAC" 1 10:01 12 "$MAC" 2 10:20
  printf 'page\t4\n'
} > "$D/jobs_201"
w_ci="met: CI$NL  $NEVER"
ok "$T/real"

# --- SKILL-8.19: checked again right before the merge -----------------------

K=SKILL-8.19

# again <id case>: a new case that runs twice; later answers go to $D/second.
# The first run is expected to answer as the case stands at "first".
again() {
  new $K "$1"
  mkdir "$D/second"
}
first() { expected; printf '%s\n' "$WANT" > "$D/want.out1"; echo "$ST" > "$D/want.status1"; }

again "a: nothing changed"
first
ok
again "b: risk:high on the issue"
first
issue_labels="risk:high bug"
merge "$D/second"
w_tier="tier: high" w_review=$LOCAL_high
ok
again "c: a new head that the comment does not name"
first
head=$O oid=$O
merge "$D/second"
echo "$O" > "$D/second/head_7"
w_head="head: $O"
w_review="- AI review: no ## AI review comment newer than and naming the head commit $O"
ok
again "c: a new head that the comment names"
first
head=$O oid=$O
merge "$D/second"
echo "$O" > "$D/second/head_7"
record "$AT11" "## AI review\\n\\nHead: $O." > "$D/second/newest_7"
w_head="head: $O"
ok
again "d: the number is taken meanwhile"
new_adr 0016-new.md
w_adr="adr: docs/adr/0016-new.md free"
first
printf 'name\t0016-y.md\nend\n' > "$D/second/adrs"
w_adr="adr: docs/adr/0016-new.md taken by docs/adr/0016-y.md"
ok
again "e: a check is pending"
first
{ check pending PENDING https://ci/3 trace; echo end; } > "$D/second/checks_7"
w_ci="- CI: trace PENDING, https://ci/3"
ok
new $K "f: the head moves during the run"
answers head_7 "$O"
w_calls="${ALL}head 7$NL"
no "merge-check.sh: the head of #7 moved from $H to $O"

# --- SKILL-15.6 and SKILL-15.7: the short path ------------------------------

# at_record <short|test> <created> <heading> [edited, as in JSON]
at_record() { record "$2" "$3" "${4-null}" > "$D/newest-${1}_7"; }
# short <scenario> <case>: the base of these cases, a pull request with a short
# path record, no test record, both tiers low and one document changed.
short() { new "SKILL-15.$1" "$2"; at_record short "$AT11" "## Short path"; }
two_paths() { file modified README.md; file modified scripts/x.sh; }
with_x() { files two_paths; }
# Above low the AI review has its round, so only the line under test differs.
tiers() { # <of the pull request> <of the issue> <the highest>
  labels "$1" "$2"
  comment "$AT11" "$BODY$ROUND"
  w_tier="tier: $3"
}
XL="- Short path: scripts/x.sh: not an .md file"
tier_line() { printf '%s' "- Short path: the tier is $1, not risk:low"; }
TO_SHORT="merge 5 7${NL}newest 7${NL}newest-short 7${NL}"
TO_TEST="${TO_SHORT}newest-test 7${NL}"

short 6 "a, a record and documents only"
w_calls="${TO_TEST}since-ready 7$NL${R2}head 7$NL"
ok
new SKILL-15.6 "b, no record, a script and risk:medium"
tiers risk:medium risk:medium medium
with_x
w_calls="${TO_SHORT}since-ready 7$NL${R2}head 7$NL"
ok
short 6 "c, a script in the diff"
with_x
w_short=$XL
C=$N
ok
short 6 "d, renamed out of skills/"
files file renamed docs/a.md skills/a.md
w_short="- Short path: skills/a.md: under skills/"
ok
short 6 "e, renamed from skills/ to docs/specs/, the new name first"
files file renamed docs/specs/a.md skills/a.md
w_short="- Short path: docs/specs/a.md: under docs/specs/"
ok
short 6 "f, a script removed"
files file removed scripts/x.sh
w_short=$XL
ok
short 6 "g, the file a copy was made from does not count"
files file copied docs/a.md skills/a.md
ok
short 6 "h, risk:medium on both"
tiers risk:medium risk:medium medium
w_short=$(tier_line risk:medium)
ok
short 6 "i, risk:high on the issue alone"
tiers risk:low risk:high high
w_short=$(tier_line risk:high)
ok
short 6 "j, no risk label on either"
labels "" ""
w_tier="tier: none" w_risk=$NOLABEL w_short=$(tier_line none)
ok
short 6 "k, a script and risk:medium"
tiers risk:medium risk:medium medium
with_x
w_short="$XL$NL$(tier_line risk:medium)"
ok
for _at_time in "$AT10" "$AT11"; do
  short 6 "l, a test record that is not newer, created $_at_time"
  with_x
  at_record test "$_at_time" "## Test"
  w_short=$XL w_calls="${TO_TEST}since-ready 7$NL${R2}head 7$NL"
  ok
done
short 6 "m, a name gh had to escape"
files file modified 'docs/a\\b.md'
w_short='- Short path: docs/a\\b.md: an escaped name'
ok
short 6 "m, no file changed"
files :
w_short="- Short path: no file changed"
ok
short 6 "n, an at-sign before the name of Claude in a file's name"
files file modified "scripts/${_at}claude.sh"
w_short="- Short path: scripts/?claude.sh: not an .md file"
ok

# failing <short|test> <case>: the base, up to the read of that record.
failing() {
  short 6 "$2, the read of the $1 record"
  silent "newest-${1}_7"
  w_calls=$TO_SHORT
  [ "$1" = short ] || w_calls=$TO_TEST
}
for _r in short test; do
  failing $_r "o, exits 3"
  exits newest-${_r}_7 3
  says newest-${_r}_7 "comments.sh: could not read the comments of #7"
  no "comments.sh: could not read the comments of #7"
  failing $_r "p, exits 2"
  exits newest-${_r}_7 2
  no "merge-check.sh: comments.sh newest ended with status 2"
  failing $_r "p, no output at 0"
  unexpected "comments.sh newest"
  failing $_r "p, created null"
  answers newest-${_r}_7 'record {"id":"C1","created":null,"body":"x"}'
  unexpected "comments.sh newest"
done

# judged <case>: the base with a stub of short-path.sh; judged_no [last line].
judged() {
  short 6 "q, $1"
  silent names
  w_calls="${TO_TEST}since-ready 7$NL${R2}names$NL"
}
judged_no() {
  no "$1"
  start "$T/q" 5 7
}
BAD_NAMES="merge-check.sh: unexpected answer from short-path.sh names"
judged "short-path.sh exits 3"
exits names 3
says names "short-path.sh: the rules did not run"
judged_no "short-path.sh: the rules did not run"
judged "short-path.sh exits 2"
exits names 2
judged_no "merge-check.sh: short-path.sh names ended with status 2"
judged "short-path.sh says full at 0"
answers names "full: x"
judged_no "$BAD_NAMES"
judged "short-path.sh says nothing at 1"
exits names 1
judged_no "$BAD_NAMES"

new SKILL-15.6 "r, the real comments.sh and short-path.sh"
ready_at 05 06
no_texts
{
  text 7 comment C1 null "## AI review" "$BODY"
  text 7 comment C2 null "## Short path" "## Short path"
  page comments 7
} > "$D/comments_7"
with_x
w_short=$XL
ok "$T/real"
short 6 "an added ADR, so the ADRs on main are still read"
new_adr 0016-new.md
w_adr="adr: docs/adr/0016-new.md free"
w_short="- Short path: docs/adr/0016-new.md: under docs/adr/"
w_calls="${TO_TEST}since-ready 7$NL${R2}adrs${NL}head 7$NL"
ok
short 6 "a renamed file without its previous name"
files file renamed docs/a.md
w_calls="${TO_TEST}since-ready 7$NL$R2"
cannot "the files of #7"

# done_after <case>: the base with a test record one second newer.
done_after() {
  short 7 "$1"
  at_record test "${P}11:00:01Z" "## Test"
  w_calls="${TO_TEST}since-ready 7$NL${R2}head 7$NL"
}
done_after "a, a newer test record, a script and risk:high"
tiers risk:high risk:high high
with_x
ok
done_after "b, a newer test record and documents only"
ok
done_after "c, the short path record edited after the test record"
at_record short "$AT11" "## Short path" "\"${P}12:00:00Z\""
with_x
ok

# --- The filters of the script, with jq -------------------------------------

K=SKILL-8.18

# json <call file> <json>: jq runs the script's filter on it.
json() { printf '%s\n' "$2" > "$D/$1.json"; }
# rows <call file> <command...>: the rows the filter must make are those the
# command prints.
rows() {
  echo "$1" > "$D/want.rowsof"
  shift
  "$@" > "$D/want.rows"
}
label_json() { # <hasNextPage> <name...>
  _n=$1
  shift
  _list=""
  for _l in "$@"; do _list="$_list${_list:+,}{\"name\":\"$_l\"}"; done
  printf '{"pageInfo":{"hasNextPage":%s},"nodes":[%s]}' "$_n" "$_list"
}
merge_json() { # <hasNextPage of the pull request> <issue, as JSON>
  json merge_5_7 "{\"data\":{\"repository\":{\"pullRequest\":{\"state\":\"OPEN\",\"isDraft\":false,\"headRefOid\":\"$H\",\"baseRefName\":\"main\",\"mergeable\":\"MERGEABLE\",\"changedFiles\":1,\"commits\":{\"nodes\":[{\"commit\":{\"oid\":\"$H\",\"committedDate\":\"$AT10\"}}]},\"labels\":$(label_json "$1" risk:low enhancement)},\"issue\":$2}}}"
}
pr_rows() {
  printf 'pr\tOPEN\tfalse\t%s\tmain\tMERGEABLE\t1\t%s\t%s\n' "$H" "$H" "$AT10"
  printf 'label\tpr\trisk:low\nlabel\tpr\tenhancement\n'
}
whole_rows() { pr_rows; printf 'label\tissue\trisk:low\nlabel\tissue\tbug\nend\n'; }
more_rows() { pr_rows; printf 'more\tpr\nlabel\tissue\trisk:low\nlabel\tissue\tbug\nend\n'; }
adr_json() { # <main, as JSON>
  json adrs "{\"data\":{\"repository\":{\"main\":$1,\"dir\":null}}}"
}

filters() {
  ISSUE_JSON="{\"labels\":$(label_json false risk:low bug)}"
  new $K "filter: merge, whole"
  merge_json false "$ISSUE_JSON"
  rows merge_5_7 whole_rows
  ok
  new $K "filter: merge, more labels"
  merge_json true "$ISSUE_JSON"
  rows merge_5_7 more_rows
  merge_fails
  new $K "filter: merge, a null issue gives no end"
  merge_json false null
  rows merge_5_7 pr_rows
  merge_fails
  new $K "filter: a check with an empty link"
  json checks_7 '[{"name":"trace","bucket":"fail","state":"FAILURE","link":""}]'
  rows checks_7 checks_rows
  w_ci="- CI: trace FAILURE"
  ok
  new $K "filter: files with and without previous_filename"
  changed=2
  merge
  json files_7 '[{"status":"modified","filename":"README.md"},{"status":"renamed","filename":"b.md","previous_filename":"a.md"}]'
  rows files_7 files_rows
  ok
  new $K "filter: adrs, a null dir gives end alone"
  new_adr 0016-new.md
  adr_json '{"__typename":"Commit"}'
  rows adrs echo end
  w_adr="adr: docs/adr/0016-new.md free"
  ok
  new $K "filter: adrs, a null main gives no end"
  new_adr 0016-new.md
  adr_json null
  rows adrs :
  adrs_fail
}
checks_rows() { check fail FAILURE "" trace; echo end; }
files_rows() { file modified README.md; file renamed b.md a.md; }

if command -v jq > /dev/null 2>&1; then
  filters
  SKIP=""
else
  SKIP="skip: jq is not installed, the filter cases did not run"
fi
run_all

# --- The report -------------------------------------------------------------

# slurp <file>: the whole file in TEXT, without starting a process.
slurp() {
  TEXT=""
  [ -f "$1" ] || return 0
  _line=""
  while IFS= read -r _line; do TEXT="$TEXT$_line$NL"; done < "$1"
  TEXT="$TEXT$_line"
}

report() { # <title> <what differs, empty for a pass>
  # A case of SKILL-15 proves its scenario.
  case $1 in
    (SKILL-15.*) _text="" ;;
    (*) _text="text " ;;
  esac
  if [ -z "$2" ]; then
    PASS=$((PASS + 1))
    printf 'ok %s%s\n' "$_text" "$1"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL %s%s\n%s\n' "$_text" "$1" "$2"
  fi
}

# same <name> <got file> <wanted file>: add to WHY when the two differ.
same() {
  slurp "$2"
  _got=$TEXT
  slurp "$3"
  [ "$_got" = "$TEXT" ] ||
    WHY="$WHY  $1: ${_got:-(nothing)}$NL  wanted: ${TEXT:-(nothing)}$NL"
}

i=0
while [ $i -lt $N ]; do
  i=$((i + 1))
  D=$T/c/$i
  WHY=""
  same status "$D/rc" "$D/want.status"
  same stdout "$D/out" "$D/want.out"
  if [ -f "$D/want.status1" ]; then
    same "first status" "$D/rc1" "$D/want.status1"
    same "first stdout" "$D/out1" "$D/want.out1"
  fi
  if [ -f "$D/want.err" ]; then
    slurp "$D/want.status"
    if [ "$TEXT" = "3$NL" ]; then
      # The last line only.
      slurp "$D/err"
      TEXT=${TEXT%"$NL"}
      printf '%s\n' "${TEXT##*"$NL"}" > "$D/err.last"
      same "last line of stderr" "$D/err.last" "$D/want.err"
    else
      same stderr "$D/err" "$D/want.err"
    fi
  fi
  [ ! -f "$D/want.calls" ] || same calls "$D/log" "$D/want.calls"
  if [ -f "$D/want.nocall" ] && [ -f "$D/log" ]; then
    slurp "$D/log"
    WHY="$WHY  calls: $TEXT  wanted: none$NL"
  fi
  if [ -f "$D/want.rowsof" ]; then
    read -r _of < "$D/want.rowsof"
    same rows "$D/$_of.rows" "$D/want.rows"
  fi
  read -r _title < "$D/title"
  report "$_title" "$WHY"

  # Trial break: without its met: CI line, OK must not be what case a printed.
  if [ $i -eq "$A" ]; then
    slurp "$D/want.out"
    _broken=${TEXT%%"met: CI$NL"*}${TEXT#*"met: CI$NL"}
    slurp "$D/out"
    WHY=""
    [ "$TEXT" != "$_broken" ] || WHY="  it still holds"
    report "$K: trial break: case a does not hold without its met: CI line" "$WHY"
  fi
  # Trial break: with "met: Short path" for its line, case c of SKILL-15.6 must
  # not be what the script printed.
  if [ $i -eq "$C" ]; then
    slurp "$D/want.out"
    _broken=${TEXT%%"$XL$NL"*}"met: Short path$NL"${TEXT#*"$XL$NL"}
    slurp "$D/out"
    WHY=""
    [ "$TEXT" != "$_broken" ] || WHY="  it still holds"
    report "SKILL-15.6: trial break: case c does not hold with met: Short path" "$WHY"
  fi
done

[ -z "$SKIP" ] || echo "$SKIP"
echo "merge-check_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
