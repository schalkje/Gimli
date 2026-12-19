#!/usr/bin/env sh
# Test scripts/route.sh against the routing table in the task routing spec.
#
#   sh scripts/tests/route_test.sh
#
# Covers ROUTE-1.1 to ROUTE-1.4, ROUTE-2.1 to ROUTE-2.3 and ROUTE-7.1 to
# ROUTE-7.4 in docs/specs/task-routing/spec.md. Prints one line per check and
# a summary; exits 1 if any check fails. Uses no network and no gh.

set -u

HERE=$(dirname "$0")
ROUTE="$HERE/../route.sh"
SPEC="$HERE/../../docs/specs/task-routing/spec.md"

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  echo "ok   $1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  echo "FAIL $1"
}

# check_route <label> <kind> <complexity> <expected stdout>
check_route() {
  _out=$(sh "$ROUTE" "$2" "$3" 2>/dev/null)
  _status=$?
  if [ "$_status" -eq 0 ] && [ "$_out" = "$4" ]; then
    ok "$1: $2 $3 -> $_out"
  else
    not_ok "$1: $2 $3 -> '$_out' (status $_status), expected '$4'"
  fi
}

# check_invalid <label> <expected on stderr> <args...>: status 2, nothing on
# standard output, and standard error contains the expected text, or equals
# it exactly when the expected text starts with "=".
check_invalid() {
  _label=$1
  _want=$2
  shift 2
  _err=$(sh "$ROUTE" "$@" 2>&1 >/dev/null)
  _out=$(sh "$ROUTE" "$@" 2>/dev/null)
  _status=$?
  case "$_want" in
    "=$_err") _named=yes ;;
    =*) _named=no ;;
    *) case "$_err" in
         *"$_want"*) _named=yes ;;
         *) _named=no ;;
       esac ;;
  esac
  if [ "$_status" -eq 2 ] && [ -z "$_out" ] && [ "$_named" = yes ]; then
    ok "$_label: route.sh $* -> status 2, no output, names '$_want'"
  else
    not_ok "$_label: route.sh $* -> '$_out' (status $_status), stderr '$_err'; expected status 2, no output, and '$_want'"
  fi
}

# check_usage <label> <args...>: status 2, nothing on standard output, and
# standard error contains both usage lines.
check_usage() {
  _label=$1
  shift
  _err=$(sh "$ROUTE" "$@" 2>&1 >/dev/null)
  _out=$(sh "$ROUTE" "$@" 2>/dev/null)
  _status=$?
  _both=no
  case "$_err" in
    *"route.sh <kind> <complexity>"*)
      case "$_err" in
        *"route.sh --next <kind> <complexity>"*) _both=yes ;;
      esac ;;
  esac
  if [ "$_status" -eq 2 ] && [ -z "$_out" ] && [ "$_both" = yes ]; then
    ok "$_label: route.sh $* -> status 2, no output, usage has both forms"
  else
    not_ok "$_label: route.sh $* -> '$_out' (status $_status), stderr '$_err'; expected status 2, no output, and both usage lines"
  fi
}

# check_next <label> <kind> <complexity> <expected stdout> <expected status>:
# route.sh --next compared exactly on standard output and status. Returns 1
# on failure, so a subshell can show that the check itself fails.
check_next() {
  _out=$(sh "$ROUTE" --next "$2" "$3" 2>/dev/null)
  _status=$?
  if [ "$_status" -eq "$5" ] && [ "$_out" = "$4" ]; then
    ok "$1: route.sh --next $2 $3 -> '$_out' (status $_status)"
  else
    not_ok "$1: route.sh --next $2 $3 -> '$_out' (status $_status), expected '$4' (status $5)"
    return 1
  fi
}

# The rows of the table under Requirement ROUTE-1, as
# "<kind> <model> <effort> <model> <effort> <model> <effort>" per line.
ROWS=$(awk '
  /^### Requirement ROUTE-1:/ { inreq = 1; next }
  inreq && /^#/ { exit }
  inreq && /^\| *[a-z]/ && !/^\| *Kind *\|/ {
    line = $0
    gsub(/^\| *| *\|$/, "", line)
    n = split(line, cell, / *\| */)
    if (n == 4) print cell[1], cell[2], cell[3], cell[4]
  }
' "$SPEC")

CELLS=0
# ROUTE-1.4: every cell of the spec's table.
while read -r kind lm le mm me hm he; do
  [ -n "$kind" ] || continue
  check_route "ROUTE-1.4" "$kind" low "gimli:$kind $lm $le"
  check_route "ROUTE-1.4" "$kind" medium "gimli:$kind $mm $me"
  check_route "ROUTE-1.4" "$kind" high "gimli:$kind $hm $he"
  CELLS=$((CELLS + 3))
done <<EOF
$ROWS
EOF

# The kinds in the spec's table, in order. A parse that finds no rows, or
# rows without three cells, must not pass.
SPEC_KINDS=$(echo "$ROWS" | awk 'NF { printf "%s%s", sep, $1; sep = " " }')
NKINDS=$(echo "$SPEC_KINDS" | wc -w | tr -d ' ')
# Every body row of the table, parsed or not, so a row with a missing cell
# cannot drop out unnoticed.
TABLE_ROWS=$(awk '
  /^### Requirement ROUTE-1:/ { inreq = 1; next }
  inreq && /^#/ { exit }
  inreq && /^\| *[a-z]/ && !/^\| *Kind *\|/ { n++ }
  END { print n + 0 }
' "$SPEC")
if [ "$NKINDS" -gt 0 ] && [ "$NKINDS" -eq "$TABLE_ROWS" ] && [ "$CELLS" -eq $((NKINDS * 3)) ]; then
  ok "ROUTE-1.4: the spec's table has $CELLS cells for $NKINDS kinds"
else
  not_ok "ROUTE-1.4: the spec's table has $TABLE_ROWS rows, $NKINDS of them with three cells"
fi

check_route "ROUTE-1.1" implement high "gimli:implement opus high"
check_route "ROUTE-1.2" docs low "gimli:docs haiku low"
check_route "ROUTE-1.3" review low "gimli:review sonnet high"

# ROUTE-2.1 compares the whole message, so route.sh naming a kind the spec
# lacks, or lacking one it has, fails here.
check_invalid "ROUTE-2.1" "=route.sh: unknown kind 'deploy'. Valid: $SPEC_KINDS" deploy low
check_invalid "ROUTE-2.2" "Valid: low medium high" implement extreme

# ROUTE-2.3: the wrong number of arguments prints both usage lines. The
# --next form is the one three-argument form, so --next with two arguments is
# a usage error, not an unknown kind.
check_usage "ROUTE-2.3"
check_usage "ROUTE-2.3" implement
check_usage "ROUTE-2.3" implement high extra
check_usage "ROUTE-2.3" --next
check_usage "ROUTE-2.3" --next implement
check_usage "ROUTE-2.3" --next implement high extra
check_usage "ROUTE-2.3" implement --next high
check_invalid "ROUTE-2.3" "=route.sh: unknown complexity '--next'. Valid: low medium high" implement --next

# ROUTE-7.1 to ROUTE-7.3, for every kind of the spec's table (ROWS): low goes
# to the medium cell, medium to the high cell, and high to opus high unless
# the high cell already is opus high, which has no stronger route.
NEXTCHECKS=0
while read -r kind lm le mm me hm he; do
  [ -n "$kind" ] || continue
  check_next "ROUTE-7.1" "$kind" low "gimli:$kind $mm $me" 0
  check_next "ROUTE-7.1" "$kind" medium "gimli:$kind $hm $he" 0
  if [ "$hm $he" = "opus high" ]; then
    check_next "ROUTE-7.3" "$kind" high "" 1
  else
    check_next "ROUTE-7.2" "$kind" high "gimli:$kind opus high" 0
  fi
  NEXTCHECKS=$((NEXTCHECKS + 3))
done <<EOF
$ROWS
EOF

if [ "$NKINDS" -gt 0 ] && [ "$NKINDS" -eq "$TABLE_ROWS" ] && [ "$NEXTCHECKS" -eq $((NKINDS * 3)) ]; then
  ok "ROUTE-7.1: route.sh --next has $NEXTCHECKS checks for $NKINDS kinds"
else
  not_ok "ROUTE-7.1: route.sh --next has $NEXTCHECKS checks for $NKINDS kinds, $TABLE_ROWS table rows"
fi

# The three named scenarios, with their literal values for today's table.
check_next "ROUTE-7.1" implement low "gimli:implement sonnet medium" 0
check_next "ROUTE-7.2" test-unit high "gimli:test-unit opus high" 0
check_next "ROUTE-7.3" implement high "" 1

# Literal values for today's table, every row, so a change to the table
# shows up as a difference from this list.
check_next "ROUTE-7.1" design low "gimli:design sonnet high" 0
check_next "ROUTE-7.1" spec low "gimli:spec sonnet high" 0
check_next "ROUTE-7.1" test-design low "gimli:test-design sonnet high" 0
check_next "ROUTE-7.1" implement low "gimli:implement sonnet medium" 0
check_next "ROUTE-7.1" test-unit low "gimli:test-unit sonnet low" 0
check_next "ROUTE-7.1" test-e2e low "gimli:test-e2e sonnet medium" 0
check_next "ROUTE-7.1" docs low "gimli:docs sonnet medium" 0
check_next "ROUTE-7.1" review low "gimli:review opus medium" 0
check_next "ROUTE-7.1" design medium "gimli:design opus high" 0
check_next "ROUTE-7.1" spec medium "gimli:spec opus high" 0
check_next "ROUTE-7.1" test-design medium "gimli:test-design opus high" 0
check_next "ROUTE-7.1" implement medium "gimli:implement opus high" 0
check_next "ROUTE-7.1" test-unit medium "gimli:test-unit sonnet medium" 0
check_next "ROUTE-7.1" test-e2e medium "gimli:test-e2e opus high" 0
check_next "ROUTE-7.1" docs medium "gimli:docs opus high" 0
check_next "ROUTE-7.1" review medium "gimli:review opus high" 0
check_next "ROUTE-7.3" design high "" 1
check_next "ROUTE-7.3" spec high "" 1
check_next "ROUTE-7.3" test-design high "" 1
check_next "ROUTE-7.3" implement high "" 1
check_next "ROUTE-7.3" test-e2e high "" 1
check_next "ROUTE-7.3" docs high "" 1
check_next "ROUTE-7.3" review high "" 1

# Trial break 4: a script that always offers opus high must fail the
# ROUTE-7.3 check. The check's own lines are discarded here.
if (check_next "ROUTE-7.3" implement high "gimli:implement opus high" 0) >/dev/null 2>&1; then
  not_ok "ROUTE-7.3: trial break: check_next passed an output that always offers opus"
else
  ok "ROUTE-7.3: trial break: check_next fails on an output that always offers opus"
fi

# ROUTE-7.4: invalid input names the valid values, status 2, no output.
check_invalid "ROUTE-7.4" "=route.sh: unknown kind 'deploy'. Valid: $SPEC_KINDS" --next deploy low
check_invalid "ROUTE-7.4" "=route.sh: unknown complexity 'extreme'. Valid: low medium high" --next implement extreme
check_invalid "ROUTE-7.4" "=route.sh: unknown kind 'deploy'. Valid: $SPEC_KINDS" --next deploy extreme

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
