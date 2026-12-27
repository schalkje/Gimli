#!/usr/bin/env sh
# Test guard.sh, which decides whether an unattended run may post a comment.
#
#   sh scripts/tests/guard_test.sh
#
# The rule is in scripts/README.md, section guard.sh. The script runs against a
# stub named gh in a temporary directory, so no network and no real gh is used.
# The first cases give the script the facts its query gives, and check what the
# shell makes of them. The filter cases let the stub run the script's own --jq
# filter on a recorded answer, because the filter decides whose role counts and
# whether the body changed later; without jq they are skipped, and they run in
# CI. The trial breaks run a copy of guard.sh with the role rule changed, and
# hold when the cases notice it. No spec has a scenario for this rule, so the
# lines name no ID. Prints one line per case and a summary; exits 1 if any case
# fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPTS=$HERE/..

PASS=0
FAIL=0

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$T/bin" "$T/shell" "$T/filter" "$T/alone"

# The stub logs each call. $STUB_DIR/rc makes it fail, $STUB_DIR/json is an
# answer for the filter, and $STUB_DIR/facts is what the filter would print.
cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
[ "$1 $2" = "api graphql" ] || exit 97
filter="" n=""
while [ $# -gt 0 ]; do
  case $1 in
    --jq) filter=$2; shift ;;
    n=*) n=${1#n=} ;;
  esac
  shift
done
echo "read $n" >> "$STUB_DIR/log"
if [ -f "$STUB_DIR/rc" ]; then
  echo "gh: no such issue" >&2
  exit 1
elif [ -f "$STUB_DIR/json" ]; then
  jq -r "$filter" "$STUB_DIR/json" > "$STUB_DIR/raw" || exit 1
  tr -d '\r' < "$STUB_DIR/raw"
else
  cat "$STUB_DIR/facts"
fi
STUB
chmod 755 "$T/bin/gh"
PATH="$T/bin:$PATH"
STUB_DIR=$T/case
export PATH STUB_DIR

URL=https://x/c1
H='## Plan: draft'
NL='
'
T1=2026-12-20T10:00:00Z
T2=2026-12-20T10:05:00Z
T3=2026-12-20T10:09:00Z

reset() {
  rm -rf "$STUB_DIR"
  mkdir "$STUB_DIR"
  : > "$STUB_DIR/log"
}

# facts <posted> <body changed> <edited> <body later> <role> <first line>
facts() {
  reset
  printf '%s\n' comment "$URL" "$@" > "$STUB_DIR/facts"
}

# answer <type> <created> <body edited|null> <comment edited> <role> <body>:
# the answer to the query, with one comment posted at T2. The body is JSON
# without the quotes.
answer() {
  reset
  _e=null
  [ "$3" = null ] || _e="\"$3\""
  printf '{"data":{"repository":{"issueOrPullRequest":{"__typename":"%s","createdAt":"%s","lastEditedAt":%s,"comments":{"nodes":[{"body":"%s","createdAt":"%s","includesCreatedEdit":%s,"url":"%s","authorAssociation":"%s"}]}}}}}\n' \
    "$1" "$2" "$_e" "$6" "$T2" "$4" "$URL" "$5" > "$STUB_DIR/json"
}

# gives <guard.sh> <status> <stdout> [heading]: true when the script exits with
# the status and prints exactly the line, after one read of issue 7.
gives() {
  _g=$1
  _want=$2
  _line=$3
  _out=$(sh "$_g" 7 "${4-$H}" 2> "$T/err")
  _rc=$?
  read -r _log < "$STUB_DIR/log" || _log=""
  [ "$_rc" -eq "$_want" ] && [ "$_out" = "$_line" ] && [ "$_log" = "read 7" ]
}

# report <group> <description> <status>
report() {
  if [ "$3" -eq 0 ]; then
    echo "ok $1: $2"
    PASS=$((PASS + 1))
  else
    echo "FAIL $1: $2"
    echo "  status ${_rc-}, output: ${_out-}"
    FAIL=$((FAIL + 1))
  fi
}

# check <group> <description> <status> <stdout> [heading]: gives on guard.sh.
check() {
  _grp=$1
  _desc=$2
  shift 2
  gives "$SCRIPTS/guard.sh" "$@"
  report "$_grp" "$_desc" $?
}

skipped() { echo "skip: $URL posted $T2; body last changed $1, not after it"; }
OTHER="post: latest comment $URL is not headed '$H'"
NOROLE="post: latest comment $URL is headed '$H' but its author has no role in the repository"
ANSWERED="post: latest comment $URL is headed '$H' but was edited after it was posted"
BODY="post: body last changed $T3, after $URL was posted $T2"

# ------------------------------------------------- what the shell decides

G=guard_test
facts "$T2" "$T1" false false true "$H"
check $G "an untouched comment under the heading holds the repeat back" 1 "$(skipped "$T1")"
check $G "white space after the given heading does not matter" 1 "$(skipped "$T1")" "$H  "

reset; echo none > "$STUB_DIR/facts"
check $G "no comments: post" 0 "post: no comments"

facts "$T2" "$T1" false false true 'Thanks, go on.'
check $G "a newer comment with another first line: post" 0 "$OTHER"
facts "$T2" "$T1" false false true "$H 2"
check $G "a heading that only starts the same: post" 0 "$OTHER"

facts "$T2" "$T1" false false false "$H"
check $G "a comment by someone without a role: post" 0 "$NOROLE"
facts "$T2" "$T1" true false true "$H"
check $G "an edited comment: post" 0 "$ANSWERED"
facts "$T2" "$T3" false true true "$H"
check $G "an issue body edited after the comment: post" 0 "$BODY"

# ------------------------------------------------- errors, never 0 or 1

# errs <description> <status> <gh calls> <stderr text> <script> [argument...]
errs() {
  _desc=$1
  _want=$2
  _calls=$3
  _text=$4
  shift 4
  _out=$(sh "$@" 2> "$T/err")
  _rc=$?
  _o=0
  [ "$_rc" -eq "$_want" ] && [ -z "$_out" ] || _o=1
  [ "$(grep -c '' "$STUB_DIR/log")" -eq "$_calls" ] || _o=1
  grep -q -F -- "$_text" "$T/err" || _o=1
  report $G "$_desc" "$_o"
}
reset
echo 1 > "$STUB_DIR/rc"
errs "gh fails: exit 3" 3 1 'could not read issue or pull request #7' "$SCRIPTS/guard.sh" 7 "$H"
reset; : > "$STUB_DIR/facts"
errs "gh gives nothing: exit 3" 3 1 'unexpected gh output' "$SCRIPTS/guard.sh" 7 "$H"
reset
cp "$SCRIPTS/guard.sh" "$T/alone/guard.sh"
errs "no lib.sh beside the script: exit 3" 3 0 'lib.sh not found' "$T/alone/guard.sh" 7 "$H"
errs "an issue that is no number: exit 2" 2 0 'issue must be a number' "$SCRIPTS/guard.sh" x7 "$H"
errs "an empty heading: exit 2" 2 0 'heading must not be empty' "$SCRIPTS/guard.sh" 7 ' '
errs "a heading of two lines: exit 2" 2 0 'single line' "$SCRIPTS/guard.sh" 7 "a${NL}b"
# The usage text goes to standard output, so these two check only the status.
_o=0
for _args in "7" "7 a b"; do
  # shellcheck disable=SC2086
  sh "$SCRIPTS/guard.sh" $_args > "$T/out" 2>&1
  _rc=$?
  [ "$_rc" -eq 2 ] || _o=1
done
[ -s "$STUB_DIR/log" ] && _o=1
report $G "one or three arguments: exit 2, no read" "$_o"

# ------------------------------------------------- trial break in the shell

cp "$SCRIPTS/lib.sh" "$T/shell/lib.sh"
sed 's/\[ "\$ROLE" != "true" \]/[ "$ROLE" = "any" ]/' "$SCRIPTS/guard.sh" > "$T/shell/guard.sh"
facts "$T2" "$T1" false false false "$H"
_o=0
cmp -s "$SCRIPTS/guard.sh" "$T/shell/guard.sh" && _o=1
gives "$T/shell/guard.sh" 0 "$NOROLE" && _o=1
report trial-break "a shell that ignores the role is noticed" "$_o"

# ------------------------------------------------- what the filter decides

F="guard_test filter"
if command -v jq > /dev/null 2>&1; then
  for _r in OWNER MEMBER COLLABORATOR; do
    answer Issue "$T1" null false $_r "$H"
    check "$F" "a comment by $_r holds the repeat back" 1 "$(skipped "$T1")"
  done
  for _r in CONTRIBUTOR FIRST_TIME_CONTRIBUTOR NONE; do
    answer Issue "$T1" null false $_r "$H"
    check "$F" "a comment by $_r does not" 0 "$NOROLE"
  done
  answer Issue "$T1" null true OWNER "$H"
  check "$F" "an edited comment: post" 0 "$ANSWERED"
  answer Issue "$T1" "$T3" false OWNER "$H"
  check "$F" "an issue body edited after the comment: post" 0 "$BODY"
  answer Issue "$T1" "$T1" false OWNER "$H"
  check "$F" "an issue body edited before the comment: skip" 1 "$(skipped "$T1")"
  answer Issue "$T1" "$T2" false OWNER "$H"
  check "$F" "an issue body edited in the same second: skip" 1 "$(skipped "$T2")"
  answer Issue "$T1" null false OWNER 'Thanks\n## Plan: draft'
  check "$F" "the heading on a later line does not count: post" 0 "$OTHER"
  answer PullRequest "$T1" null false OWNER "$H \\t\\r\\n\\r\\nThe plan."
  check "$F" "on a pull request, white space after the first line is dropped: skip" 1 "$(skipped "$T1")"
  reset
  echo '{"data":{"repository":{"issueOrPullRequest":{"createdAt":"2026-12-20T10:00:00Z","lastEditedAt":null,"comments":{"nodes":[]}}}}}' > "$STUB_DIR/json"
  check "$F" "no comments: post" 0 "post: no comments"

  cp "$SCRIPTS/lib.sh" "$T/filter/lib.sh"
  sed 's/ or \. == "COLLABORATOR"/ or . == "COLLABORATOR" or . == "NONE"/' "$SCRIPTS/guard.sh" > "$T/filter/guard.sh"
  answer Issue "$T1" null false NONE "$H"
  _o=0
  cmp -s "$SCRIPTS/guard.sh" "$T/filter/guard.sh" && _o=1
  gives "$T/filter/guard.sh" 0 "$NOROLE" && _o=1
  report trial-break "a filter that gives everyone a role is noticed" "$_o"
else
  echo "skip: jq is not installed, the filter cases did not run"
fi

echo "guard_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
