#!/usr/bin/env sh
# Test scripts/trace.sh against the traceability spec.
#
#   sh scripts/tests/trace_test.sh
#
# Covers TRACE-1.1 to TRACE-7.7 in docs/specs/traceability/spec.md; the cases
# are in docs/changes/65-traceability/test-design.md and, for TRACE-1.7, 1.8,
# 3.1, 3.4, 5.4 b, 5.5 and 5.6, docs/changes/68-traceability-gaps/test-design.md.
# The cases for TRACE-1.7 i to o, 1.8 and 2.3 f are in
# docs/changes/71-trace-skips/test-design.md, and for TRACE-4.4 in
# docs/changes/213-fast-setup-test/test-design.md, and for TRACE-6 in
# docs/changes/492-short-path/test-design.md, and for TRACE-7 in
# docs/changes/513-tests-side-by-side/test-design.md. Two hooks force the skips of
# TRACE-1.8, both unset by default:
#   TRACE_TEST_NO_LOCALE=1       find no locale, so 1.8 a and b print skip lines
#   TRACE_TEST_NO_SYSTEM_SORT=1  find no system sort, so 1.8 d prints a skip line
# Each case builds fixture
# spec and test folders in a temporary directory and runs trace.sh on them,
# never on scripts/tests, so this test does not run itself. Prints one line
# per check and a summary; exits 1 if any check fails. Uses no network and
# no gh.

set -u
# The cases run one after another unless they say otherwise (run_jobs).
unset TRACE_JOBS

HERE=$(cd "$(dirname "$0")" && pwd)
TRACE="$HERE/../trace.sh"

PASS=0
FAIL=0
CR=$(printf '\r')

TMP=$(mktemp -d)
trap 'chmod -R u+rwx "$TMP" 2> /dev/null; rm -rf "$TMP"' EXIT
trap 'exit 130' INT TERM

ok() {
  PASS=$((PASS + 1))
  echo "ok   $1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  echo "FAIL $1"
}

# lines <line>...: one argument per line, for expected output.
lines() {
  printf '%s\n' "$@"
}

# fx <case> [specs folder name] [tests folder name]: a fresh fixture; sets D, S, T.
fx() {
  D=$TMP/$1
  S=$D/${2:-specs}
  T=$D/${3:-tests}
  mkdir -p "$S" "$T"
}

# mkspec <name> <scenario>...: $S/<name>/spec.md. A scenario is "ID" or
# "ID|text", the text becoming a "**Verified by:** text" paragraph under it.
mkspec() {
  _name=$1
  shift
  mkdir -p "$S/$_name"
  {
    echo "# Spec"
    echo
    _last=
    for _a in "$@"; do
      _id=${_a%%|*}
      _req=${_id%.*}
      if [ "$_req" != "$_last" ]; then
        echo "### Requirement $_req: R"
        echo
        _last=$_req
      fi
      echo "#### Scenario $_id: S"
      echo
      echo "- GIVEN g"
      echo "- WHEN w"
      echo "- THEN t"
      echo
      case $_a in
        *"|"*) echo "**Verified by:** ${_a#*|}"; echo ;;
      esac
    done
  } > "$S/$_name/spec.md"
}

# mktest <file> <script line>...: $T/<file>, one script line per argument.
mktest() {
  _file=$1
  shift
  mkdir -p "$(dirname "$T/$_file")"
  for _l in "$@"; do
    printf '%s\n' "$_l"
  done > "$T/$_file"
}

# mkcheck <file> <exit> <"ok ID" | "FAIL ID">...: a test file printing those
# check lines and exiting with <exit>.
mkcheck() {
  _file=$1
  _exit=$2
  shift 2
  mkdir -p "$(dirname "$T/$_file")"
  {
    for _l in "$@"; do
      echo "echo '$_l: works'"
    done
    echo "exit $_exit"
  } > "$T/$_file"
}

# tocrlf <file>...: rewrite the files with CRLF line endings.
tocrlf() {
  for _f in "$@"; do
    sed "s/\$/$CR/" "$_f" > "$_f.crlf" && mv "$_f.crlf" "$_f"
  done
}

# check_run <label> <expected status> <expected stdout> <args...>: run
# trace.sh, compare the whole standard output and the status, and never
# accept a carriage return. Returns 1 on a mismatch. With IDONLY set, only
# the first column of the output is compared.
check_run() {
  _label=$1
  _est=$2
  _exp=$3
  shift 3
  _out=$(sh "$TRACE" "$@" 2> "$TMP/err" < /dev/null)
  _st=$?
  _cr=
  case $_out in *"$CR"*) _cr=" (carriage return in output)" ;; esac
  if [ -n "${IDONLY:-}" ]; then
    _out=$(printf '%s\n' "$_out" | cut -d' ' -f1)
  fi
  if [ "$_st" -eq "$_est" ] && [ "$_out" = "$_exp" ] && [ -z "$_cr" ]; then
    ok "$_label"
    return 0
  fi
  not_ok "$_label: got '$(printf '%s' "$_out" | tr '\n' '|')' status $_st$_cr, expected '$(printf '%s' "$_exp" | tr '\n' '|')' status $_est"
  return 1
}

# chk <label> <status> <expected>: check_run on the fixture folders.
chk() {
  check_run "$1" "$2" "$3" "$S" "$T"
}

# chk_ids: like chk, comparing only the ID column.
chk_ids() {
  IDONLY=1
  check_run "$1" "$2" "$3" "$S" "$T"
  IDONLY=
}

# check_err <label> <fixed text>: the last run wrote the text on standard error.
check_err() {
  if grep -F -q -- "$2" "$TMP/err"; then
    ok "$1"
  else
    not_ok "$1: standard error was '$(cat "$TMP/err")'"
  fi
}

# check_no_file <label> <file>: the file does not exist.
check_no_file() {
  if [ ! -e "$2" ]; then
    ok "$1"
  else
    not_ok "$1: $2 exists, a test file was run"
  fi
}

U1='https://example.org/1'
NL='
'
TAB=$(printf '\t')

# hand [-n] <name> <line>...: $S/<name>/spec.md written by hand: the shape of
# mkspec's (title, requirement, scenario CAP-1.1, GIVEN/WHEN/THEN, blank line),
# then the lines as given, with no blank line added. With -n, no final
# newline. (An option, not a variable before the call: POSIX leaves open
# whether such a variable outlives a function call.)
hand() {
  _hnonl=
  if [ "$1" = -n ]; then
    _hnonl=1
    shift
  fi
  _hn=$1
  shift
  mkdir -p "$S/$_hn"
  {
    printf '# Spec\n\n### Requirement CAP-1: R\n\n#### Scenario CAP-1.1: S\n\n- GIVEN g\n- WHEN w\n- THEN t\n\n'
    printf '%s\n' "$@"
  } > "$S/$_hn/spec.md"
  if [ -n "$_hnonl" ]; then
    printf '%s' "$(cat "$S/$_hn/spec.md")" > "$S/$_hn/spec.tmp" && mv "$S/$_hn/spec.tmp" "$S/$_hn/spec.md"
  fi
}

# pick_locale <candidate>...: the first locale in which the glob puts a before
# B ("a B"), nothing if there is none.
pick_locale() {
  _pd=$TMP/probe
  if [ ! -d "$_pd" ]; then
    mkdir -p "$_pd"
    : > "$_pd/B"
    : > "$_pd/a"
  fi
  for _c in "$@"; do
    _g=$(LC_ALL=$_c sh -c 'cd "$1" && set -- *; echo "$*"' _ "$_pd" 2> /dev/null)
    if [ "$_g" = "a B" ]; then
      echo "$_c"
      return 0
    fi
  done
  return 0
}

# loc_chk <label> <status> <expected>: chk with LC_ALL set to the picked
# locale for this run only (not in a subshell, so the counters keep).
loc_chk() {
  _was=${LC_ALL+x}
  _old=${LC_ALL-}
  if [ -n "$LOC" ]; then
    LC_ALL=$LOC
    export LC_ALL
  fi
  chk "$1" "$2" "$3"
  _lr=$?
  if [ -n "$_was" ]; then
    LC_ALL=$_old
  else
    unset LC_ALL
  fi
  return $_lr
}

# rerun_test <file> <specs> <tests> <command> <first line> <ID>: a test file
# in $T that counts its calls in $0.calls and, on its first call only, runs
# <command> trace.sh <specs> <tests>, keeping status, output and error in
# $0.st, $0.out and $0.err. It prints "ok <ID>: works" and exits 0.
rerun_test() {
  mktest "$1" "$5" 'echo x >> "$0.calls"' \
    'if [ "$(wc -l < "$0.calls" | tr -d " ")" -eq 1 ]; then' \
    "  $4 '$TRACE' '$2' '$3' > \"\$0.out\" 2> \"\$0.err\"; echo \$? > \"\$0.st\"" \
    'fi' "echo 'ok $6: works'" 'exit 0'
}

# check_refused <label> <test file> <message>: the rerun the test file made
# was refused: status 2, no output, the message alone on standard error, one call.
check_refused() {
  _rst=$(cat "$2.st" 2> /dev/null)
  _rout=$(cat "$2.out" 2> /dev/null)
  _rerr=$(cat "$2.err" 2> /dev/null)
  _rn=$(wc -l < "$2.calls" 2> /dev/null | tr -d ' ')
  if [ "$_rst" = 2 ] && [ -z "$_rout" ] && [ "$_rerr" = "$3" ] && [ "$_rn" = 1 ]; then
    ok "$1"
    return 0
  fi
  not_ok "$1: status '$_rst', output '$_rout', error '$_rerr', calls '$_rn'"
  return 1
}

# t55 <label> <command> <specs arg> <tests arg>: TRACE-5.5 case a on the
# current fixture, the test rerunning trace.sh with <command> on the given
# arguments. Returns 1 if any check fails.
t55() {
  mkspec a CAP-1.1
  rerun_test a_test.sh "$3" "$4" "$2" : CAP-1.1
  _pt=$(cd "$T" && pwd -P)
  _tr=0
  chk "$1, outer run" 0 "CAP-1.1 tested a_test.sh" || _tr=1
  check_refused "$1, inner run refused" "$T/a_test.sh" "trace.sh: already running the tests in $_pt" || _tr=1
  return $_tr
}

# run_with <TRACE_RUNNING value> <args>...: trace.sh with that value set;
# sets _out and _st, standard error in $TMP/err.
run_with() {
  _v=$1
  shift
  _out=$(env TRACE_RUNNING="$_v" sh "$TRACE" "$@" 2> "$TMP/err" < /dev/null)
  _st=$?
}

# check_last <label> <status> <stdout>: the last run_with gave those.
check_last() {
  if [ "$_st" -eq "$2" ] && [ "$_out" = "$3" ]; then
    ok "$1"
    return 0
  fi
  not_ok "$1: got '$_out' status $_st, expected '$3' status $2"
  return 1
}

# check_err_is <label> <text>: standard error is exactly that one line.
check_err_is() {
  if [ "$(cat "$TMP/err")" = "$2" ]; then
    ok "$1"
  else
    not_ok "$1: standard error was '$(cat "$TMP/err")'"
  fi
}

# check_errs <label> <expected> [file]: the whole standard error of the last
# run (or the file) is exactly the expected lines, nothing at all when they are
# empty, after a well-formed duration in a finished line is replaced by N.
check_errs() {
  _fin='^\(trace\.sh: \[[0-9]*\/[0-9]*\] .* finished in \)'
  sed -e "s/$_fin[0-9] s\$/\\1N s/" -e "s/$_fin[1-9][0-9]* s\$/\\1N s/" "${3:-$TMP/err}" > "$TMP/errs.got"
  if [ -n "$2" ]; then
    printf '%s\n' "$2"
  fi > "$TMP/errs.exp"
  if cmp -s "$TMP/errs.got" "$TMP/errs.exp"; then
    ok "$1"
    return 0
  fi
  not_ok "$1: standard error was '$(tr '\n' '|' < "$TMP/errs.got")', expected '$(tr '\n' '|' < "$TMP/errs.exp")'"
  return 1
}

# check_line <label> <file> <line>: the file holds the line as a whole line.
check_line() {
  if grep -x -F -q -- "$3" "$2" 2> /dev/null; then
    ok "$1"
  else
    not_ok "$1: '$3' is not a line of $2"
  fi
}

# check_nocr <label>: no carriage return on standard error.
check_nocr() {
  if grep -q "$CR" "$TMP/err"; then
    not_ok "$1: carriage return on standard error"
  else
    ok "$1"
  fi
}

if [ -n "${TRACE_TEST_NO_LOCALE:-}" ]; then
  LOC=$(pick_locale no_such_locale.UTF-8)
else
  LOC=$(pick_locale en_US.UTF-8 $(locale -a 2> /dev/null | grep -i 'utf-\{0,1\}8'))
fi

# ---- TRACE-1.1: Every scenario

fx 11a
mkspec a CAP-1.1 CAP-1.2
mkspec b OTH-1.1
chk_ids "TRACE-1.1: a, every scenario of every spec in order" 1 "$(lines CAP-1.1 CAP-1.2 OTH-1.1)"

fx 11b
mkspec b OTH-1.1
mkspec a CAP-1.2 CAP-1.1
chk_ids "TRACE-1.1: b, spec folders by name and scenarios in file order" 1 "$(lines CAP-1.2 CAP-1.1 OTH-1.1)"

fx 11c
mkspec a CAP-1.1
mkdir "$S/b"
printf '# Title\n\n### Requirement OTH-1: R\n\n## Retired scenario IDs\n\n- OTH-1.1\n' > "$S/b/spec.md"
chk_ids "TRACE-1.1: c, no line for a requirement or a spec without scenarios" 1 "CAP-1.1"

fx 11d
mkspec a CAP-1.1
echo '- see Scenario CAP-9.9 for more' >> "$S/a/spec.md"
printf '#### Scenario CAP-8.8: Not a spec\n' > "$S/README.md"
chk_ids "TRACE-1.1: d, prose and loose files are not scenarios" 1 "CAP-1.1"

fx 11e
mkspec a CAP-1.1 CAP-1.2
mkspec b OTH-1.1
tocrlf "$S/a/spec.md" "$S/b/spec.md"
chk_ids "TRACE-1.1: e, CRLF specs give the same IDs and no CR" 1 "$(lines CAP-1.1 CAP-1.2 OTH-1.1)"

# ---- TRACE-1.2: Template left out

fx 12a
mkspec _template CAP-1.1 CAP-1.2 CAP-2.1
mkspec real "OTH-1.1|not yet: r"
chk "TRACE-1.2: a, the template has no lines" 0 "OTH-1.1 not-yet r"

fx 12b
mkspec _template CAP-1.1 CAP-1.2 CAP-2.1
mkspec real "OTH-1.1|not yet: r"
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-1.2: b, a test naming a template ID adds nothing" 0 "OTH-1.1 not-yet r"

fx 12c
mkspec _template CAP-1.1
chk "TRACE-1.2: c, only a template gives no output" 0 ""

# ---- TRACE-1.3: Malformed scenario heading

fx 13a
mkspec a "CAP-1.1|not yet: r"
echo '#### Scenario CAP-1.2 S' >> "$S/a/spec.md"
chk "TRACE-1.3: a, a heading without a colon gives no line and fails" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.3: a, standard error names the file and line" "a/spec.md:13: not a scenario heading: #### Scenario CAP-1.2 S"

fx 13b
mkspec a "CAP-1.1|not yet: r"
echo '#### Scenario C4P-1.2: S' >> "$S/a/spec.md"
chk "TRACE-1.3: b, a prefix with a digit is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.3: b, standard error names it" "not a scenario heading: #### Scenario C4P-1.2: S"

fx 13c
mkspec a "CAP-1.1|not yet: r"
echo '#### Scenarios' >> "$S/a/spec.md"
chk "TRACE-1.3: c, another heading is not malformed" 0 "CAP-1.1 not-yet r"

fx 13d
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '####  Scenario CAP-1.2: two spaces' '### Scenario CAP-1.3: level' '#### Scenario: CAP-1.4 colon first' "####$(printf '\t')Scenario CAP-1.5: tab" >> "$S/a/spec.md"
chk "TRACE-1.3: d, near misses at any level are malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.3: d, two spaces named" "a/spec.md:13: not a scenario heading"
check_err "TRACE-1.3: d, wrong level named" "a/spec.md:14: not a scenario heading"
check_err "TRACE-1.3: d, colon first named" "a/spec.md:15: not a scenario heading"
check_err "TRACE-1.3: d, tab named" "a/spec.md:16: not a scenario heading"

# ---- TRACE-1.4: Code blocks left out

fx 14a
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '```' '#### Scenario EX-1.1: S' '#### Scenario bad' '```' '' '**Verified by:** [run](https://example.org/9)' >> "$S/a/spec.md"
chk "TRACE-1.4: a, headings in a fenced block are not scenarios" 0 "CAP-1.1 not-yet r"

fx 14b
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '~~~' '#### Scenario EX-1.1: S' '~~~' >> "$S/a/spec.md"
chk "TRACE-1.4: b, a tilde fence too" 0 "CAP-1.1 not-yet r"

fx 14c
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '~~~md' '```sh' 'echo hi' '~~~' '' '#### Scenario CAP-1.2: After' '' '**Verified by:** not yet: s' >> "$S/a/spec.md"
chk "TRACE-1.4: c, the other fence character does not close a block" 0 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 not-yet s')"

fx 14d
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '````' '```' '#### Scenario EX-1.1: S' '```' '````' >> "$S/a/spec.md"
chk "TRACE-1.4: d, a shorter fence does not close a block" 0 "CAP-1.1 not-yet r"

# ---- TRACE-1.5: Duplicate scenario ID

fx 15a
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### Scenario CAP-1.1: Copy' >> "$S/a/spec.md"
chk "TRACE-1.5: a, an ID used twice in a file fails" 1 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.1 uncovered -')"
check_err "TRACE-1.5: a, standard error names both places" "a/spec.md:13: duplicate scenario ID CAP-1.1, first at"

fx 15b
mkspec a "CAP-1.1|not yet: r"
mkspec b "CAP-1.1|not yet: s"
chk_ids "TRACE-1.5: b, an ID used in two files fails" 1 "$(lines CAP-1.1 CAP-1.1)"
check_err "TRACE-1.5: b, standard error names the second file" "b/spec.md:5: duplicate scenario ID CAP-1.1"

fx 15c
mkspec a CAP-1.1
mkspec b "CAP-1.1|not yet: s"
chk "TRACE-1.5: c, each heading keeps its own Verified by line" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.1 not-yet s')"

# ---- TRACE-1.6: Code block not closed

fx 16a
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '```sh' '#### Scenario CAP-1.2: Hidden' >> "$S/a/spec.md"
chk "TRACE-1.6: a, an open code block at the end of a file fails" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.6: a, standard error names where it opened" "a/spec.md:13: code block not closed"

fx 16b
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '```sh' 'echo' '  ```' '#### Scenario CAP-1.2: After' '' '**Verified by:** not yet: s' >> "$S/a/spec.md"
chk "TRACE-1.6: b, a closing fence indented up to three spaces closes" 0 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 not-yet s')"

fx 16c
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '```foo``` text' '#### Scenario CAP-1.2: After' '' '**Verified by:** not yet: s' >> "$S/a/spec.md"
chk "TRACE-1.6: c, inline code at the start of a line is not a fence" 0 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 not-yet s')"

fx 16d
mkspec a "CAP-1.1|not yet: r"
# The blank line before the four-space line ends the Verified by paragraph:
# without it the line would be a continuation of the paragraph (TRACE-3.4 s).
printf '%s\n' '   #### Scenario CAP-1.2: Three' '' '**Verified by:** not yet: s' '' '    #### Scenario CAP-1.3: Four' >> "$S/a/spec.md"
chk "TRACE-1.6: d, a heading indented up to three spaces counts, four does not" 0 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 not-yet s')"

# ---- TRACE-1.7: Heading in another case

fx 17a
mkspec a "CAP-1.1|not yet: r"
echo '#### scenario CAP-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: a, lower case scenario is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: a, standard error names it" "a/spec.md:13: not a scenario heading: #### scenario CAP-1.2: Name"

fx 17b
mkspec a "CAP-1.1|not yet: r"
echo '#### SCENARIO CAP-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: b, upper case SCENARIO is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: b, standard error names it" "a/spec.md:13: not a scenario heading: #### SCENARIO CAP-1.2: Name"

fx 17c
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### ScEnArIo CAP-1.2: Mixed' '### scenario CAP-1.3: Level' '#### scenario' "####${TAB}SCENARIO CAP-1.4: Tab" >> "$S/a/spec.md"
chk "TRACE-1.7: c, mixed case, other level, bare word and tab are malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: c, mixed case named" "a/spec.md:13: not a scenario heading"
check_err "TRACE-1.7: c, other level named" "a/spec.md:14: not a scenario heading"
check_err "TRACE-1.7: c, bare word named" "a/spec.md:15: not a scenario heading"
check_err "TRACE-1.7: c, tab named" "a/spec.md:16: not a scenario heading"

fx 17d
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### Scenarios' '#### scenarios' '#### SCENARIOS' >> "$S/a/spec.md"
chk "TRACE-1.7: d, a heading about scenarios in any case is prose" 0 "CAP-1.1 not-yet r"
if [ ! -s "$TMP/err" ]; then
  ok "TRACE-1.7: d, nothing on standard error"
else
  not_ok "TRACE-1.7: d, standard error was '$(cat "$TMP/err")'"
fi

fx 17e
mkspec a CAP-1.1
printf '%s\n' '#### scenario CAP-1.2: Name' '' '**Verified by:** [run](https://example.org/1)' >> "$S/a/spec.md"
chk "TRACE-1.7: e, a malformed heading ends the scope of the one above" 1 "CAP-1.1 uncovered -"

fx 17f
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '```' '#### scenario CAP-1.2: Name' '#### SCENARIO CAP-1.3: Name' '```' >> "$S/a/spec.md"
chk "TRACE-1.7: f, a code block is skipped" 0 "CAP-1.1 not-yet r"
if [ ! -s "$TMP/err" ]; then
  ok "TRACE-1.7: f, nothing on standard error"
else
  not_ok "TRACE-1.7: f, standard error was '$(cat "$TMP/err")'"
fi

fx 17g
mkspec a "CAP-1.1|not yet: r"
echo '#### scenario CAP-1.2: Name' >> "$S/a/spec.md"
tocrlf "$S/a/spec.md"
chk "TRACE-1.7: g, CRLF spec gives the same line" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: g, standard error names it" "a/spec.md:13: not a scenario heading: #### scenario CAP-1.2: Name"
check_nocr "TRACE-1.7: g, no carriage return on standard error"

fx 17h
mkspec a "CAP-1.1|not yet: r"
echo '#### ScenarioCAP-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: h, Scenario with no space is still malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: h, standard error names it" "a/spec.md:13: not a scenario heading: #### ScenarioCAP-1.2: Name"

fx 17i
mkspec a "CAP-1.1|not yet: r"
echo '#### SCENARIOCAP-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: i, SCENARIO glued to the ID is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: i, standard error names it" "a/spec.md:13: not a scenario heading: #### SCENARIOCAP-1.2: Name"

fx 17j
mkspec a "CAP-1.1|not yet: r"
echo '#### scenarioCAP-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: j, scenario glued to the ID is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: j, standard error names it" "a/spec.md:13: not a scenario heading: #### scenarioCAP-1.2: Name"

fx 17k
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### Scenariobased' '#### scenariobased' '#### SCENARIObased' >> "$S/a/spec.md"
chk "TRACE-1.7: k, a lowercase letter after the word makes another word" 0 "CAP-1.1 not-yet r"
if [ ! -s "$TMP/err" ]; then
  ok "TRACE-1.7: k, nothing on standard error"
else
  not_ok "TRACE-1.7: k, standard error was '$(cat "$TMP/err")'"
fi

fx 17l
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### Scenario-based' '### SCENARIO-based' >> "$S/a/spec.md"
chk "TRACE-1.7: l, a hyphen after the word is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: l, line 13 named" "a/spec.md:13: not a scenario heading: #### Scenario-based"
check_err "TRACE-1.7: l, line 14 named" "a/spec.md:14: not a scenario heading: ### SCENARIO-based"

fx 17m
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### SCENARIOSX-1.2: Name' '#### Scenario2: Name' '#### scenario_x' >> "$S/a/spec.md"
chk "TRACE-1.7: m, an upper case letter, a digit or an underscore after the word is malformed" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: m, line 13 named" "a/spec.md:13: not a scenario heading: #### SCENARIOSX-1.2: Name"
check_err "TRACE-1.7: m, line 14 named" "a/spec.md:14: not a scenario heading: #### Scenario2: Name"
check_err "TRACE-1.7: m, line 15 named" "a/spec.md:15: not a scenario heading: #### scenario_x"

fx 17n
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' '#### ScenarioS' '#### SCENARIOS-1.2: Name' >> "$S/a/spec.md"
chk "TRACE-1.7: n, the word scenarios in any case is prose" 0 "CAP-1.1 not-yet r"
if [ ! -s "$TMP/err" ]; then
  ok "TRACE-1.7: n, nothing on standard error"
else
  not_ok "TRACE-1.7: n, standard error was '$(cat "$TMP/err")'"
fi

fx 17o
mkspec a "CAP-1.1|not yet: r"
echo '#### SCENARIOCAP-1.2: Name' >> "$S/a/spec.md"
tocrlf "$S/a/spec.md"
chk "TRACE-1.7: o, CRLF spec gives the same line" 1 "CAP-1.1 not-yet r"
check_err "TRACE-1.7: o, standard error names it" "a/spec.md:13: not a scenario heading: #### SCENARIOCAP-1.2: Name"
check_nocr "TRACE-1.7: o, no carriage return on standard error"

# ---- TRACE-1.8: Byte order in any locale

# t18a <label> <line 1> <line 2>: spec folders B (OTH-1.1) and a (CAP-1.1).
t18a() {
  fx 18a
  mkspec B "OTH-1.1|not yet: r"
  mkspec a "CAP-1.1|not yet: s"
  loc_chk "$1" 0 "$(lines "$2" "$3")"
}

if [ -n "$LOC" ]; then
  t18a "TRACE-1.8: a, B before a under $LOC" 'OTH-1.1 not-yet r' 'CAP-1.1 not-yet s'
else
  echo "skip TRACE-1.8: a, B before a: no locale found in which the glob puts a before B"
fi

if [ -n "$LOC" ]; then
  fx 18b
  mkspec a CAP-1.1
  mkcheck B_test.sh 0 "ok CAP-1.1"
  mkcheck a_test.sh 0 "ok CAP-1.1"
  loc_chk "TRACE-1.8: b, the first test file in byte order is the source under $LOC" 0 "CAP-1.1 tested B_test.sh"
else
  echo "skip TRACE-1.8: b, the first test file in byte order is the source: no locale found in which the glob puts a before B"
fi

if [ -z "$(pick_locale C POSIX)" ]; then
  ok "locale picker: c, the locale picker rejects C and POSIX"
else
  not_ok "locale picker: c, the locale picker rejects C and POSIX: picked '$(pick_locale C POSIX)'"
fi

# d: another sort first on PATH, as Windows' sort.exe can be, is not used.
# The fake sorts in reverse byte order, so a run that used it would put a
# before B. It runs the system sort, the one trace.sh uses (command -p -v),
# found before PATH changes, so it is never Windows' sort.exe.
_real=$(command -p -v sort 2> /dev/null)
_why="no system sort, so trace.sh uses the sort on PATH"
if ! (command -p sort < /dev/null) > /dev/null 2>&1; then
  _real=
elif [ -z "$_real" ]; then
  _why="command -p -v sort printed nothing"
fi
# A bare name would make the fake run itself; skip rather than loop.
case $_real in
  /* | '') ;;
  *) _real=; _why="command -p -v sort gave no absolute path" ;;
esac
if [ -n "${TRACE_TEST_NO_SYSTEM_SORT:-}" ]; then
  _real=
  _why="TRACE_TEST_NO_SYSTEM_SORT is set"
fi
if [ -z "$_real" ]; then
  echo "skip TRACE-1.8: d, another sort first on PATH is not used: $_why"
else
  fx 18d
  mkdir "$D/bin"
  printf '#!/bin/sh\nLC_ALL=C exec '"'%s'"' -r "$@"\n' "$_real" > "$D/bin/sort"
  chmod +x "$D/bin/sort"
  _fs=$(printf 'B\na\n' | "$D/bin/sort" 2> /dev/null | tr '\n' ' ')
  if [ "$_fs" = "a B " ]; then
    ok "fake sort: d, the fake sort reverses byte order"
    mkspec B "OTH-1.1|not yet: r"
    mkspec a "CAP-1.1|not yet: s"
    _op=$PATH
    PATH=$D/bin:$PATH
    # Only a locale that globs a before B makes d a byte-order check: in
    # one that globs B first, a trace.sh that did not sort would pass too.
    if [ -n "$LOC" ]; then
      loc_chk "TRACE-1.8: d, another sort first on PATH is not used under $LOC" 0 "$(lines 'OTH-1.1 not-yet r' 'CAP-1.1 not-yet s')"
    else
      chk "system sort: d, another sort first on PATH is not used" 0 "$(lines 'OTH-1.1 not-yet r' 'CAP-1.1 not-yet s')"
    fi
    PATH=$_op
  else
    not_ok "fake sort: d, the fake sort reverses byte order: got '$_fs'"
  fi
fi

# ---- TRACE-2.1: Passing check

fx 21a
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-2.1: a, passing check is tested" 0 "CAP-1.1 tested a_test.sh"

fx 21b
mkspec a CAP-1.1 CAP-1.2
mktest a_test.sh "echo 'ok CAP-1.1: works'" "echo '2 passed, 0 failed'" 'exit 0'
mkcheck b_test.sh 0 "ok CAP-1.2"
chk "TRACE-2.1: b, each line names its own file" 0 "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 tested b_test.sh')"

fx 21c
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1"
mkcheck b_test.sh 0 "ok CAP-1.1"
chk "TRACE-2.1: c, first file in sorted order is the source" 0 "CAP-1.1 tested a_test.sh"

fx 21d
mkspec a CAP-1.1
mktest a_test.sh "printf 'ok CAP-1.1: works\\r\\n'" 'exit 0'
chk "TRACE-2.1: d, CRLF check line" 0 "CAP-1.1 tested a_test.sh"

fx 21e
mkspec a CAP-1.1
mktest a_test.sh "echo 'ok   CAP-1.1: works'" 'exit 0'
chk "TRACE-2.1: e, several spaces after ok" 0 "CAP-1.1 tested a_test.sh"

fx 21f
mkspec a CAP-1.1 CAP-1.10
mkcheck a_test.sh 0 "ok CAP-1.10"
chk "TRACE-2.1: f, IDs match exactly" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.10 tested a_test.sh')"

fx 21g
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1" "ok NOPE-9.9"
chk "TRACE-2.1: g, an unknown ID adds no line" 0 "CAP-1.1 tested a_test.sh"

fx 21h
mkspec a CAP-1.1
mktest a_test.sh "echo 'ok CAP-1.1 works'" 'exit 0'
mktest b_test.sh "echo ' ok CAP-1.1: works'" 'exit 0'
chk "TRACE-2.1: h, no colon or an indent is not a check line" 1 "CAP-1.1 uncovered -"

# ---- TRACE-2.2: Failing check

fx 22a
mkspec a CAP-1.1
mkcheck a_test.sh 1 "FAIL CAP-1.1"
chk "TRACE-2.2: a, FAIL line is failing" 1 "CAP-1.1 failing a_test.sh"

fx 22b
mkspec a CAP-1.1
mkcheck a_test.sh 1 "ok CAP-1.1"
chk "TRACE-2.2: b, ok line but non-zero exit is failing" 1 "CAP-1.1 failing a_test.sh"

fx 22c
mkspec a CAP-1.1
mkcheck a_test.sh 0 "FAIL CAP-1.1"
chk "TRACE-2.2: c, FAIL line with exit 0 is failing" 1 "CAP-1.1 failing a_test.sh"

fx 22d
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1"
mkcheck b_test.sh 1 "FAIL CAP-1.1"
chk "TRACE-2.2: d, failing wins over passing" 1 "CAP-1.1 failing b_test.sh"

fx 22e
mkspec a CAP-1.1
mkcheck a_test.sh 1 "FAIL CAP-1.1"
mkcheck b_test.sh 0 "ok CAP-1.1"
chk "TRACE-2.2: e, source is the failing file, not the first" 1 "CAP-1.1 failing a_test.sh"

fx 22f
mkspec a CAP-1.1 CAP-1.2
mkcheck a_test.sh 1 "ok CAP-1.1" "FAIL CAP-1.2"
chk "TRACE-2.2: f, every scenario the file names fails" 1 "$(lines 'CAP-1.1 failing a_test.sh' 'CAP-1.2 failing a_test.sh')"

fx 22g
mkspec a "CAP-1.1|[run]($U1)"
mkcheck a_test.sh 1 "FAIL CAP-1.1"
chk "TRACE-2.2: g, failing wins over a Verified by line" 1 "CAP-1.1 failing a_test.sh"

fx 22h
mkspec a CAP-1.1
mktest a_test.sh "printf 'FAIL CAP-1.1: broken\\r\\n'" 'exit 1'
chk "TRACE-2.2: h, CRLF FAIL line" 1 "CAP-1.1 failing a_test.sh"

fx 22i
mkspec a CAP-1.1
mktest a_test.sh "echo 'FAIL  CAP-1.1: broken'" 'exit 0'
mkcheck b_test.sh 0 "ok CAP-1.1"
chk "TRACE-2.2: i, FAIL with several spaces is failing" 1 "CAP-1.1 failing a_test.sh"

# ---- TRACE-2.3: ID named but not checked

fx 23a
mkspec a CAP-1.1
mktest a_test.sh '# CAP-1.1 is checked below' 'exit 0'
chk "TRACE-2.3: a, a comment naming the ID is not a check" 1 "CAP-1.1 uncovered -"

fx 23b
mkspec a CAP-1.1
mktest a_test.sh '# ok CAP-1.1: works' 'exit 0'
chk "TRACE-2.3: b, a commented ok line is not a check" 1 "CAP-1.1 uncovered -"

fx 23c
mkspec a CAP-1.1
mktest a_test.sh 'if false; then echo "ok CAP-1.1: works"; fi' 'exit 0'
chk "TRACE-2.3: c, the file is run, not grepped" 1 "CAP-1.1 uncovered -"

fx 23d
mkspec a CAP-1.1
mktest a_test.sh 'echo "checking CAP-1.1"' 'echo "skipped: ok CAP-1.1: works"' 'exit 0'
chk "TRACE-2.3: d, a line not starting with ok is not a check" 1 "CAP-1.1 uncovered -"

fx 23e
mkspec a CAP-1.1
mktest a_test.sh '# CAP-1.1 mentioned here' 'exit 0'
mkcheck b_test.sh 0 "ok CAP-1.1"
chk "TRACE-2.3: e, a mention does not hide a real check" 0 "CAP-1.1 tested b_test.sh"

fx 23f
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh "echo 'skip CAP-1.1: a, no locale found'" "echo 'ok   locale picker: c, the locale picker rejects C and POSIX'" 'exit 0'
chk "TRACE-2.3: f, a skip line and a locale picker line are not checks" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-2.3: f, only progress lines on standard error" \
  "$(lines 'trace.sh: [1/1] a_test.sh started' 'trace.sh: [1/1] a_test.sh finished in N s')"

# ---- TRACE-3.1: Evidence

fx 31a
mkspec a "CAP-1.1|[fixture run]($U1)"
chk "TRACE-3.1: a, Verified by line is evidence" 0 "CAP-1.1 evidence [fixture run]($U1)"

fx 31b
mkspec a "CAP-1.1|[fixture run]($U1)"
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-3.1: b, a passing check beats the line" 0 "CAP-1.1 tested a_test.sh"

fx 31c
mkspec a "CAP-1.1|[fixture run]($U1)"
tocrlf "$S/a/spec.md"
chk "TRACE-3.1: c, CRLF spec gives no CR" 0 "CAP-1.1 evidence [fixture run]($U1)"

fx 31d
mkspec a CAP-1.1 "CAP-1.2|[run](https://example.org/2)"
chk "TRACE-3.1: d, the line belongs to the heading above it" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.2 evidence [run](https://example.org/2)')"

fx 31e
mkdir "$S/a"
printf '# Spec\n\n### Requirement CAP-1: R\n\n**Verified by:** [run](https://example.org/3)\n\n#### Scenario CAP-1.1: S\n\n- GIVEN g\n' > "$S/a/spec.md"
chk "TRACE-3.1: e, a line above the scenario heading belongs to none" 1 "CAP-1.1 uncovered -"

fx 31f
mkspec a "CAP-1.1|   [run]($U1)   "
chk "TRACE-3.1: f, the text is trimmed" 0 "CAP-1.1 evidence [run]($U1)"

fx 31g
mkspec a CAP-1.1
mkspec b "OTH-1.1|[run](https://example.org/4)"
chk "TRACE-3.1: g, a line in the next file does not reach back" 1 "$(lines 'CAP-1.1 uncovered -' 'OTH-1.1 evidence [run](https://example.org/4)')"

fx 31h
mkspec a CAP-1.1
mkspec b OTH-1.1
printf 'Verified by: [run](%s)\n' "$U1" >> "$S/a/spec.md"
printf ' **Verified by:** [run](%s)\n' "$U1" >> "$S/b/spec.md"
chk "TRACE-3.1: h, no bold or an indent is not a Verified by line" 1 "$(lines 'CAP-1.1 uncovered -' 'OTH-1.1 uncovered -')"

fx 31i
mkdir "$S/a"
printf '#### Scenario CAP-1.1: S\n\n#66 tracks this\n\n**Verified by:** [run](%s)\n' "$U1" > "$S/a/spec.md"
chk "TRACE-3.1: i, a # line that is not a heading keeps the scope" 0 "CAP-1.1 evidence [run]($U1)"

fx 31j
mkspec a "CAP-1.1|"
printf '**Verified by:** [run](%s)\n' "$U1" >> "$S/a/spec.md"
chk "TRACE-3.1: j, an empty line does not hide the next one" 0 "CAP-1.1 evidence [run]($U1)"

fx 31k
hand -n a "**Verified by:** [run]($U1)"
chk "TRACE-3.1: k, the end of the file ends the paragraph" 0 "CAP-1.1 evidence [run]($U1)"

# ---- TRACE-3.4: Wrapped Verified by paragraph

fx 34a
mkspec a "CAP-1.1|not yet: waits for the stub${NL}and the review, #66"
chk "TRACE-3.4: a, a wrapped not yet paragraph" 0 "CAP-1.1 not-yet waits for the stub and the review, #66"

fx 34b
mkspec a "CAP-1.1|see [fixture${NL}run]($U1)"
chk "TRACE-3.4: b, a link split over two lines counts" 0 "CAP-1.1 evidence see [fixture run]($U1)"

fx 34c
mkspec a "CAP-1.1|[run](${NL}$U1)"
chk "TRACE-3.4: c, joined with one space, nothing removed" 0 "CAP-1.1 evidence [run]( $U1)"

fx 34d
mkspec a "CAP-1.1|not yet: a${NL}b${NL}c"
chk "TRACE-3.4: d, any number of lines" 0 "CAP-1.1 not-yet a b c"

fx 34e
mkspec a "CAP-1.1|not yet: first   ${NL}    second line  "
chk "TRACE-3.4: e, pieces trimmed and joined by one space" 0 "CAP-1.1 not-yet first second line"

fx 34f
mkspec a "CAP-1.1|not${NL}yet: r"
chk "TRACE-3.4: f, not yet split over the lines still starts the text" 0 "CAP-1.1 not-yet r"

fx 34g
mkspec a "CAP-1.1|[run]($U1)${NL}not yet reviewed"
chk "TRACE-3.4: g, starts with a link, so evidence" 0 "CAP-1.1 evidence [run]($U1) not yet reviewed"

fx 34h
mkspec a "CAP-1.1|${NL}[run]($U1)"
chk "TRACE-3.4: h, the label alone on its line leaves no leading space" 0 "CAP-1.1 evidence [run]($U1)"

fx 34i
mkspec a "CAP-1.1|not yet: a${NL}b"
printf '%s\n' "**Verified by:** [run]($U1)" >> "$S/a/spec.md"
chk "TRACE-3.4: i, the first non-empty paragraph wins" 0 "CAP-1.1 not-yet a b"

fx 34j
mkspec a "CAP-1.1|not yet: waits for the stub${NL}and the review, #66"
tocrlf "$S/a/spec.md"
chk "TRACE-3.4: j, CRLF spec gives no carriage return" 0 "CAP-1.1 not-yet waits for the stub and the review, #66"

fx 34k
hand -n a '**Verified by:** not yet: a' 'b'
chk "TRACE-3.4: k, the end of the file ends the paragraph" 0 "CAP-1.1 not-yet a b"

fx 34l
mkspec a "CAP-1.1|see the${NL}pull request"
chk "TRACE-3.4: l, wrapped text with neither a link nor not yet is no paragraph" 1 "CAP-1.1 uncovered -"

fx 34m
mkspec a "CAP-1.1|not yet: r"
printf '%s\n' "see [run]($U1)" >> "$S/a/spec.md"
chk "TRACE-3.4: m, a blank line ends the paragraph" 0 "CAP-1.1 not-yet r"

fx 34n
mkspec a "CAP-1.1|TODO"
printf '%s\n' "[run]($U1)" >> "$S/a/spec.md"
chk "TRACE-3.4: n, later prose is not a paragraph of the scenario" 1 "CAP-1.1 uncovered -"

fx 34o
hand a '**Verified by:** not yet: r' "   $TAB" "[run]($U1)"
chk "TRACE-3.4: o, a line of only spaces and tabs is blank" 0 "CAP-1.1 not-yet r"

fx 34p
hand a '**Verified by:** not yet: r' '#### Scenario CAP-1.2: S'
chk "TRACE-3.4: p, a scenario heading ends the paragraph" 1 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 uncovered -')"

fx 34q
hand a '**Verified by:** not yet: r' '## Other heading' '' "**Verified by:** [run]($U1)"
chk "TRACE-3.4: q, a heading of any level ends it" 0 "CAP-1.1 not-yet r"

fx 34r
hand a '**Verified by:** not yet: r' '```sh' '#### Scenario EX-1.1: S' '```' "tail [run]($U1)"
chk "TRACE-3.4: r, a backtick fence ends the paragraph" 0 "CAP-1.1 not-yet r"
fx 34r2
hand a '**Verified by:** not yet: r' '~~~sh' '#### Scenario EX-1.1: S' '~~~' "tail [run]($U1)"
chk "TRACE-3.4: r, a tilde fence ends the paragraph" 0 "CAP-1.1 not-yet r"

fx 34s
hand a '**Verified by:** not yet: r' '   #### Scenario CAP-1.2: S'
chk "TRACE-3.4: s, a heading indented three spaces ends the paragraph" 1 "$(lines 'CAP-1.1 not-yet r' 'CAP-1.2 uncovered -')"
fx 34s2
hand a '**Verified by:** not yet: r' '    #### Scenario CAP-1.2: S'
chk "TRACE-3.4: s, four spaces is a continuation line" 0 "CAP-1.1 not-yet r #### Scenario CAP-1.2: S"

fx 34t
hand a '**Verified by:** not yet: waits' '#66 tracks this'
chk "TRACE-3.4: t, a # line that is not a heading is joined" 0 "CAP-1.1 not-yet waits #66 tracks this"

fx 34u
mkspec a "CAP-1.1|[run]($U1)${NL}more"
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-3.4: u, a passing check beats the paragraph" 0 "CAP-1.1 tested a_test.sh"

fx 34v
hand a '**Verified by:** not yet: r' "**Verified by:** [run]($U1)"
chk "TRACE-3.4: v, another Verified by line ends the paragraph" 0 "CAP-1.1 not-yet r"

fx 34w
hand a '**Verified by:**' "**Verified by:** [run]($U1)"
chk "TRACE-3.4: w, an empty label line does not take the next Verified by line" 0 "CAP-1.1 evidence [run]($U1)"

# ---- TRACE-3.2: Not yet

fx 32a
mkspec a "CAP-1.1|not yet: needs a gh stub, #1"
chk "TRACE-3.2: a, not yet with a reason" 0 "CAP-1.1 not-yet needs a gh stub, #1"

fx 32b
mkspec a "CAP-1.1|not yet"
chk "TRACE-3.2: b, not yet without a reason" 0 "CAP-1.1 not-yet -"

fx 32c
mkspec a "CAP-1.1|not yet: r"
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-3.2: c, a passing check beats not yet" 0 "CAP-1.1 tested a_test.sh"

fx 32d
mkspec a "CAP-1.1|[run]($U1), not yet reviewed"
chk "TRACE-3.2: d, not yet counts only at the start" 0 "CAP-1.1 evidence [run]($U1), not yet reviewed"

fx 32e
mkspec a "CAP-1.1|not yet: needs a gh stub, #1"
tocrlf "$S/a/spec.md"
chk "TRACE-3.2: e, CRLF spec gives no CR" 0 "CAP-1.1 not-yet needs a gh stub, #1"

fx 32f
mkspec a "CAP-1.1|Not yet: later" "CAP-1.2|NOT YET"
chk "TRACE-3.2: f, not yet in any case" 0 "$(lines 'CAP-1.1 not-yet later' 'CAP-1.2 not-yet -')"

# ---- TRACE-3.3: Neither evidence nor not yet

fx 33a
mkspec a "CAP-1.1|TODO" "CAP-1.2|see the pull request" "CAP-1.3|[run]" "CAP-1.4|notyet"
chk "TRACE-3.3: a, text without a link covers nothing" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.2 uncovered -' 'CAP-1.3 uncovered -' 'CAP-1.4 uncovered -')"

fx 33b
mkspec a "CAP-1.1|see [run]($U1)"
chk "TRACE-3.3: b, a link anywhere in the text is evidence" 0 "CAP-1.1 evidence see [run]($U1)"

# ---- TRACE-4.1: Uncovered scenario

fx 41a
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok OTH-1.1"
chk "TRACE-4.1: a, nothing shows the scenario holds" 1 "CAP-1.1 uncovered -"

fx 41b
mkspec a "CAP-1.1|[run]($U1)" CAP-1.2
chk "TRACE-4.1: b, an empty tests folder hides no scenario" 1 "$(lines "CAP-1.1 evidence [run]($U1)" 'CAP-1.2 uncovered -')"
if [ ! -s "$TMP/err" ]; then
  ok "TRACE-4.1: b, nothing on standard error"
else
  not_ok "TRACE-4.1: b, standard error was '$(cat "$TMP/err")'"
fi

fx 41c
mkspec a CAP-1.1 CAP-1.2
mktest helper.sh "echo 'ok CAP-1.1: works'" 'exit 0'
mktest x_test.txt "echo 'ok CAP-1.1: works'" 'exit 0'
chk "TRACE-4.1: c, only *_test.sh files count" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.2 uncovered -')"

fx 41d
mkspec a "CAP-1.1|" "CAP-1.2|   "
chk "TRACE-4.1: d, an empty Verified by line covers nothing" 1 "$(lines 'CAP-1.1 uncovered -' 'CAP-1.2 uncovered -')"

# ---- TRACE-4.2: Every scenario covered

fx 42a
mkspec a CAP-1.1 "CAP-1.2|[run]($U1)" "CAP-1.3|not yet: r"
mkcheck a_test.sh 0 "ok CAP-1.1"
chk "TRACE-4.2: a, tested, evidence and not-yet exit 0" 0 "$(lines 'CAP-1.1 tested a_test.sh' "CAP-1.2 evidence [run]($U1)" 'CAP-1.3 not-yet r')"

fx 42b
mkspec a "CAP-1.1|not yet: r"
chk "TRACE-4.2: b, only not-yet exits 0" 0 "CAP-1.1 not-yet r"

fx 42c
chk "TRACE-4.2: c, empty folders give no output and exit 0" 0 ""

fx 42d
mkspec a CAP-1.1 "CAP-1.2|[run]($U1)" "CAP-1.3|not yet: r"
mkcheck a_test.sh 0 "ok CAP-1.1"
mktest b_test.sh 'exit 1'
chk "TRACE-4.2: d, a failing file that names nothing fails the run" 1 "$(lines 'CAP-1.1 tested a_test.sh' "CAP-1.2 evidence [run]($U1)" 'CAP-1.3 not-yet r')"

fx 42e
mkspec a CAP-1.1 "CAP-1.2|[run]($U1)" "CAP-1.3|not yet: r"
mkcheck a_test.sh 0 "ok CAP-1.1"
mkcheck b_test.sh 1 "ok NOPE-9.9"
chk "TRACE-4.2: e, a failing file naming an unknown ID fails the run" 1 "$(lines 'CAP-1.1 tested a_test.sh' "CAP-1.2 evidence [run]($U1)" 'CAP-1.3 not-yet r')"

# ---- TRACE-4.3: Failing test file named

fx 43a
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'echo setup broke >&2' 'exit 3'
mkcheck b_test.sh 0 "ok OTH-1.1"
chk "TRACE-4.3: a, a test file that exits non-zero fails the run" 1 "CAP-1.1 not-yet r"
check_err "TRACE-4.3: a, standard error names the file and status" "trace.sh: a_test.sh exited 3"
check_err "TRACE-4.3: a, followed by the end of its standard error" "  setup broke"
# Both failure messages start so; a progress line does not.
if grep -F -q 'trace.sh: b_test.sh ' "$TMP/err"; then
  not_ok "TRACE-4.3: b, a passing file is not reported as failing: $(cat "$TMP/err")"
else
  ok "TRACE-4.3: b, a passing file is not reported as failing"
fi

fx 43c
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh "echo 'FAIL NOPE-1.1: x'" "echo 'FAIL CAP-1.1 : x'" 'exit 0'
chk "TRACE-4.3: c, a FAIL line no scenario takes still fails the run" 1 "CAP-1.1 not-yet r"
check_err "TRACE-4.3: c, standard error names the file" "trace.sh: a_test.sh printed a FAIL line but exited 0"

# ---- TRACE-4.4: Progress per test file

# progress <i> <n> <file>: the two progress lines of one test file.
progress() {
  lines "trace.sh: [$1/$2] $3 started" "trace.sh: [$1/$2] $3 finished in N s"
}

# secs <i> <n> <file>: the duration in that file's finished line, or nothing.
secs() {
  sed -n "s/^trace\\.sh: \\[$1\\/$2\\] $3 finished in \\([0-9][0-9]*\\) s\$/\\1/p" "$TMP/err"
}

fx 44a
mkspec a CAP-1.1 CAP-1.2
mkcheck a_test.sh 0 "ok CAP-1.1"
mktest b_test.sh "echo 'FAIL CAP-1.2: broken'" 'echo boom >&2' 'exit 1'
chk "TRACE-4.4: a, standard output holds only the scenario lines" 1 "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 failing b_test.sh')"
check_errs "TRACE-4.4: a, a started and a finished line for each file, the failing one too" \
  "$(progress 1 2 a_test.sh; progress 2 2 b_test.sh; lines 'trace.sh: b_test.sh exited 1' '  boom')"
check_nocr "TRACE-4.4: a, no carriage return on standard error"

# Each test file keeps what standard error holds while it runs.
fx 44b
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh "cat '$TMP/err' > \"\$0.seen\"" 'exit 0'
mktest b_test.sh "cat '$TMP/err' > \"\$0.seen\"" 'exit 0'
chk "TRACE-4.4: b, both files run" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: b, the started line is written before the file runs" \
  'trace.sh: [1/2] a_test.sh started' "$T/a_test.sh.seen"
check_errs "TRACE-4.4: b, a file's finished line is written before the next file runs" \
  "$(progress 1 2 a_test.sh; lines 'trace.sh: [2/2] b_test.sh started')" "$T/b_test.sh.seen"

fx 44c
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'sleep 3' 'exit 0'
mktest b_test.sh 'exit 0'
chk "TRACE-4.4: c, a slow file and a quick one run" 0 "CAP-1.1 not-yet r"
_sa=$(secs 1 2 a_test.sh)
_sb=$(secs 2 2 b_test.sh)
if [ -n "$_sa" ] && [ "$_sa" -ge 3 ] && [ "$_sa" -le 59 ] && [ -n "$_sb" ] && [ "$_sb" -lt "$_sa" ]; then
  ok "TRACE-4.4: c, each duration is that file's own, in seconds"
else
  not_ok "TRACE-4.4: c, each duration is that file's own, in seconds: got '$_sa' and '$_sb' in '$(cat "$TMP/err")'"
fi

fx 44d
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'exit 0'
mktest B_test.sh 'exit 0'
mktest "c d_test.sh" 'exit 0'
mktest helper.sh 'exit 0'
mktest sub/e_test.sh 'exit 0'
chk "TRACE-4.4: d, the run passes" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: d, byte order, only the test files counted, a space in a name kept" \
  "$(progress 1 3 B_test.sh; progress 2 3 a_test.sh; progress 3 3 'c d_test.sh')"

fx 44e
mkspec a "CAP-1.1|not yet: r"
_want=
for _i in 1 2 3 4 5 6 7 8 9 10; do
  _n=t$(printf '%02d' "$_i")_test.sh
  mktest "$_n" 'exit 0'
  _want=$_want${_want:+$NL}$(progress "$_i" 10 "$_n")
done
chk "TRACE-4.4: e, ten files run" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: e, places 1 to 10 in order, with no padding" "$_want"

fx 44f
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh "echo 'FAIL NOPE-1.1: x'" 'exit 0'
mktest b_test.sh 'exit 3'
chk "TRACE-4.4: f, two failing files fail the run" 1 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: f, finished comes before the message about the file" \
  "$(progress 1 2 a_test.sh; lines 'trace.sh: a_test.sh printed a FAIL line but exited 0'; progress 2 2 b_test.sh; lines 'trace.sh: b_test.sh exited 3')"

fx 44g
mkspec a "CAP-1.1|not yet: r"
echo '#### Scenario CAP-1.2 S' >> "$S/a/spec.md"
mktest a_test.sh "echo 'trace.sh: [9/9] x_test.sh started' >&2" 'exit 0'
chk "TRACE-4.4: g, a malformed heading fails the run" 1 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: g, a passing file's error text is not shown, the heading message comes last" \
  "$(progress 1 1 a_test.sh; lines "trace.sh: $S/a/spec.md:13: not a scenario heading: #### Scenario CAP-1.2 S")"

fx 44h
mkspec a "CAP-1.1|not yet: r"
chk "TRACE-4.4: h, an empty tests folder" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: h, no test file, no progress line" ""

fx 44i
mkspec a "CAP-1.1|not yet: r"
mktest helper.sh 'exit 0'
mktest x_test.txt 'exit 0'
chk "TRACE-4.4: i, a tests folder with other files only" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-4.4: i, no test file, no progress line" ""

fx 44j
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh ': > "$0.ran"' 'exit 0'
PT=$(cd "$T" && pwd -P)
run_with "$PT" "$S" "$T"
check_last "TRACE-4.4: j, a refused run exits 2 with no output" 2 ""
check_errs "TRACE-4.4: j, a refused run writes only the refusal" "trace.sh: already running the tests in $PT"
check_no_file "TRACE-4.4: j, no test file was run" "$T/a_test.sh.ran"

# k, trial break: the standard error check must fail when a line is missing.
fx 44k
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'exit 0'
mktest b_test.sh 'exit 0'
run_with "" "$S" "$T"
if (check_errs "trial-break: inner" "$(progress 1 2 a_test.sh; lines 'trace.sh: [2/2] b_test.sh started')") > /dev/null; then
  not_ok "trial-break: the standard error check passed with a finished line missing"
else
  ok "trial-break: the standard error check fails with a finished line missing"
fi

# ---- TRACE-5.1: Other folders

fx 51a
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1"
mkdir -p "$D/cwd/docs/specs/decoy" "$D/cwd/scripts/tests"
printf '#### Scenario OTH-9.9: Decoy\n' > "$D/cwd/docs/specs/decoy/spec.md"
printf '%s\n' "echo 'FAIL OTH-9.9: decoy'" ': > ran' 'exit 1' > "$D/cwd/scripts/tests/decoy_test.sh"
cd "$D/cwd" || exit 1
chk "TRACE-5.1: a, the folders given are read, not the current directory's" 0 "CAP-1.1 tested a_test.sh"
cd "$HERE" || exit 1
check_no_file "TRACE-5.1: a, the decoy test was not run" "$D/cwd/ran"

fx 51b "my specs" "my tests"
mkspec a CAP-1.1 "CAP-1.2|[run]($U1)"
mkcheck a_test.sh 0 "ok CAP-1.1"
cd "$D" || exit 1
check_run "TRACE-5.1: b, relative folder names with a space" 0 "$(lines 'CAP-1.1 tested a_test.sh' "CAP-1.2 evidence [run]($U1)")" "my specs" "my tests"
cd "$HERE" || exit 1

fx 51c
mkspec a CAP-1.1
mkcheck a_test.sh 0 "ok CAP-1.1"
check_run "TRACE-5.1: c, folders with a trailing slash" 0 "CAP-1.1 tested a_test.sh" "$S/" "$T/"

fx 51d
mkspec a CAP-1.1
mkspec sub/deeper OTH-2.2
mkcheck a_test.sh 0 "ok CAP-1.1"
mkcheck sub/b_test.sh 0 "ok CAP-1.1" "ok OTH-2.2"
chk "TRACE-5.1: d, no recursion" 0 "CAP-1.1 tested a_test.sh"

# ---- TRACE-5.2: Wrong number of arguments

USAGE='trace.sh [<specs> <tests>]'

fx 52a
mkspec a CAP-1.1
mktest a_test.sh ': > "$0.ran"' 'exit 0'
check_run "TRACE-5.2: a, one argument is a usage error" 2 "" "$S"
check_err "TRACE-5.2: a, usage on standard error" "$USAGE"
check_run "TRACE-5.2: b, three arguments are a usage error" 2 "" "$S" "$T" extra
check_err "TRACE-5.2: b, usage on standard error" "$USAGE"
check_run "TRACE-5.2: c, four arguments are a usage error" 2 "" "$S" "$T" extra more
check_err "TRACE-5.2: c, usage on standard error" "$USAGE"
check_no_file "TRACE-5.2: d, no test file was run" "$T/a_test.sh.ran"

# ---- TRACE-5.3: Missing folder

fx 53a
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh ': > "$0.ran"' 'exit 0'
check_run "TRACE-5.3: a, a missing specs folder exits 2" 2 "" "$D/nope" "$T"
check_err "TRACE-5.3: a, standard error names it" "trace.sh: not a folder: $D/nope"
check_no_file "TRACE-5.3: a, no test file was run" "$T/a_test.sh.ran"
check_run "TRACE-5.3: b, a missing tests folder exits 2" 2 "" "$S" "$D/nope"
check_err "TRACE-5.3: b, standard error names it" "trace.sh: not a folder: $D/nope"
: > "$D/file"
check_run "TRACE-5.3: c, a file is not a folder" 2 "" "$D/file" "$T"

# ---- TRACE-5.4: No run from inside a test

# A copy of trace.sh in a fixture repository, so that a broken guard runs
# the fixture's tests, not this one.
fx 54a
R=$D/repo
mkdir -p "$R/scripts/tests" "$R/docs/specs/a"
cp "$TRACE" "$HERE/../lib.sh" "$R/scripts/"
printf '#### Scenario CAP-1.1: S\n' > "$R/docs/specs/a/spec.md"
printf ': > "$0.ran"\necho "ok CAP-1.1: works"\n' > "$R/scripts/tests/a_test.sh"
_out=$(cd "$R" && TRACE_RUNNING=1 sh "$R/scripts/trace.sh" 2> "$TMP/err" < /dev/null)
_st=$?
if [ "$_st" -eq 2 ] && [ -z "$_out" ]; then
  ok "TRACE-5.4: a, no arguments inside a test run exits 2"
else
  not_ok "TRACE-5.4: a, no arguments inside a test run exits 2: got status $_st"
fi
check_err "TRACE-5.4: a, standard error says why" "trace.sh: already running the tests"
check_no_file "TRACE-5.4: a, no test file was run" "$R/scripts/tests/a_test.sh.ran"
git init -q "$R"
_out=$(cd "$R" && env -u TRACE_RUNNING sh "$R/scripts/trace.sh" 2> "$TMP/err" < /dev/null)
_st=$?
if [ "$_st" -eq 0 ] && [ "$_out" = "CAP-1.1 tested a_test.sh" ]; then
  ok "TRACE-5.4: c, outside a test run, no arguments read the repository's folders"
else
  not_ok "TRACE-5.4: c, outside a test run, no arguments read the repository's folders: got '$_out' status $_st"
fi
fx 54b
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'printf "%s\n" "$TRACE_RUNNING" > "$0.env"' 'exit 0'
chk "TRACE-5.4: b, folders given still run" 0 "CAP-1.1 not-yet r"
if grep -x -F -q -- "$(cd "$T" && pwd -P)" "$T/a_test.sh.env" 2>/dev/null; then
  ok "TRACE-5.4: b, the tests run with their tests folder in TRACE_RUNNING"
else
  not_ok "TRACE-5.4: b, the tests run with their tests folder in TRACE_RUNNING"
fi

# ---- TRACE-5.5: No rerun of a tests folder from inside a test

fx 55a
t55 "TRACE-5.5: a" sh "$S" "$T"

fx 55b1
t55 "TRACE-5.5: b, tests folder as ../tests" sh "$S" "$T/../tests"
fx 55b2
t55 "TRACE-5.5: b, tests folder with a trailing slash" sh "$S" "$T/"
fx 55b3
t55 "TRACE-5.5: b, tests folder with a trailing /." sh "$S" "$T/."
fx 55b4
t55 "TRACE-5.5: b, tests folder as ./tests" sh "$S" "$D/./tests"

fx 55b5
if [ -d "$D/TESTS" ] && [ "$D/TESTS" -ef "$T" ]; then
  t55 "TRACE-5.5: b, tests folder in upper case on a case-insensitive filesystem" sh "$S" "$D/TESTS"
else
  echo "skip TRACE-5.5: b, tests folder in upper case: the filesystem is case-sensitive"
fi

fx 55c
ln -s "$T" "$D/link" 2> /dev/null
if [ -L "$D/link" ]; then
  t55 "TRACE-5.5: c, symbolic link" sh "$S" "$D/link"
else
  echo "skip TRACE-5.5: c, symbolic link: no symbolic links here"
fi

# fx2: a second pair of folders S2 and T2 in the current fixture.
fx2() {
  S2=$D/specs2
  T2=$D/tests2
  mkdir -p "$S2" "$T2"
}

fx 55d
fx2
_s=$S
_t=$T
S=$S2
T=$T2
mkspec b OTH-1.1
mktest b_test.sh 'echo "ok OTH-1.1: works"' ': > "$0.ran"' 'exit 0'
S=$_s
T=$_t
mkspec a CAP-1.1
rerun_test a_test.sh "$S2" "$T2" sh : CAP-1.1
chk "TRACE-5.5: d, outer run" 0 "CAP-1.1 tested a_test.sh"
if [ "$(cat "$T/a_test.sh.st" 2> /dev/null)" = 0 ] && [ "$(cat "$T/a_test.sh.out" 2> /dev/null)" = "OTH-1.1 tested b_test.sh" ] && [ -e "$T2/b_test.sh.ran" ]; then
  ok "TRACE-5.5: d, another tests folder runs its tests"
else
  not_ok "TRACE-5.5: d, another tests folder runs its tests: status '$(cat "$T/a_test.sh.st" 2> /dev/null)', output '$(cat "$T/a_test.sh.out" 2> /dev/null)'"
fi

fx 55e
fx2
_s=$S
_t=$T
S=$S2
T=$T2
mkspec b OTH-1.1
rerun_test b_test.sh "$_s" "$_t" sh 'printf "%s\n" "$TRACE_RUNNING" > "$0.rec"' OTH-1.1
S=$_s
T=$_t
mkspec a CAP-1.1
rerun_test a_test.sh "$S2" "$T2" sh : CAP-1.1
chk "TRACE-5.5: e, outer run" 0 "CAP-1.1 tested a_test.sh"
PT=$(cd "$T" && pwd -P)
PT2=$(cd "$T2" && pwd -P)
check_refused "TRACE-5.5: e, the rerun from the second folder is refused" "$T2/b_test.sh" "trace.sh: already running the tests in $PT"
check_line "TRACE-5.5: e, the value holds the first tests folder" "$T2/b_test.sh.rec" "$PT"
check_line "TRACE-5.5: e, the value holds the second tests folder" "$T2/b_test.sh.rec" "$PT2"
if [ "$(wc -l < "$T/a_test.sh.calls" | tr -d ' ')" = 1 ]; then
  ok "TRACE-5.5: e, the first test ran once"
else
  not_ok "TRACE-5.5: e, the first test ran $(wc -l < "$T/a_test.sh.calls") times"
fi

fx 55f
mkspec a CAP-1.1
mktest a_test.sh 'printf "%s\n" "$TRACE_RUNNING" > "$0.rec"' 'echo "ok CAP-1.1: works"' 'exit 0'
PT=$(cd "$T" && pwd -P)
run_with /some/other "$S" "$T"
check_last "TRACE-5.5: f, a value from above does not stop an unrelated folder" 0 "CAP-1.1 tested a_test.sh"
check_line "TRACE-5.5: f, the value from above is kept" "$T/a_test.sh.rec" /some/other
check_line "TRACE-5.5: f, the tests folder is added" "$T/a_test.sh.rec" "$PT"

fx 55g
mkspec a CAP-1.1
mktest a_test.sh ': > "$0.ran"' 'echo "ok CAP-1.1: works"' 'exit 0'
PT=$(cd "$T" && pwd -P)
run_with "/some/other${NL}$PT" "$S" "$T"
check_last "TRACE-5.5: g, the folder as any line of the value is refused" 2 ""
check_err_is "TRACE-5.5: g, standard error is the refusal" "trace.sh: already running the tests in $PT"
check_no_file "TRACE-5.5: g, no test file was run" "$T/a_test.sh.ran"

fx 55h specs "my tests"
t55 "TRACE-5.5: h, a folder with a space" sh "$S" "$T"
fx 55h2 specs "my tests"
mkspec a CAP-1.1
mktest a_test.sh ': > "$0.ran"' 'echo "ok CAP-1.1: works"' 'exit 0'
run_with "$(cd "$D" && pwd -P)/my" "$S" "$T"
check_last "TRACE-5.5: h, a prefix of the folder is no match" 0 "CAP-1.1 tested a_test.sh"
if [ -e "$T/a_test.sh.ran" ]; then
  ok "TRACE-5.5: h, the tests ran"
else
  not_ok "TRACE-5.5: h, the tests did not run"
fi

fx 55i
mkspec a CAP-1.1
run_with "$(cd "$T" && pwd -P)" "$S" "$D/nope"
check_last "TRACE-5.5: i, a missing folder is not a folder, not a rerun" 2 ""
check_err_is "TRACE-5.5: i, standard error is the missing folder message" "trace.sh: not a folder: $D/nope"

# j is 5.4 a, kept: no arguments are refused whatever TRACE_RUNNING holds.
# A fresh fixture repository, so that no ran file is left from 5.4 c.
fx 55j
R=$D/repo
mkdir -p "$R/scripts/tests" "$R/docs/specs/a"
cp "$TRACE" "$HERE/../lib.sh" "$R/scripts/"
printf '#### Scenario CAP-1.1: S\n' > "$R/docs/specs/a/spec.md"
printf ': > "$0.ran"\necho "ok CAP-1.1: works"\n' > "$R/scripts/tests/a_test.sh"
_out=$(cd "$R" && TRACE_RUNNING=1 sh "$R/scripts/trace.sh" 2> "$TMP/err" < /dev/null)
_st=$?
if [ "$_st" -eq 2 ] && [ -z "$_out" ]; then
  ok "TRACE-5.5: j, no arguments are refused whatever TRACE_RUNNING holds"
else
  not_ok "TRACE-5.5: j, no arguments are refused: got '$_out' status $_st"
fi
check_err_is "TRACE-5.5: j, the refusal text is TRACE-5.4's" "trace.sh: already running the tests; a test must pass folders"
check_no_file "TRACE-5.5: j, no test file was run" "$R/scripts/tests/a_test.sh.ran"

# ---- TRACE-5.6: Folder that cannot be read

# Only where chmod 000 stops a folder being read, which it does not on Git
# Bash or for root. There the checks print a skip line, not ok, so the
# scenario falls back to its not yet paragraph instead of counting as tested.
fx 56
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh ': > "$0.ran"' 'exit 0'
mkdir "$D/shut"
chmod 000 "$D/shut"
if [ -r "$D/shut" ] && (cd "$D/shut") 2> /dev/null; then
  echo "skip TRACE-5.6: a and b, a folder that cannot be read exits 2: chmod does not stop a folder being read here"
else
  check_run "TRACE-5.6: a, a tests folder that cannot be read exits 2" 2 "" "$S" "$D/shut"
  check_err_is "TRACE-5.6: a, standard error names it" "trace.sh: cannot read: $D/shut"
  check_run "TRACE-5.6: b, a specs folder that cannot be read exits 2" 2 "" "$D/shut" "$T"
  check_err_is "TRACE-5.6: b, standard error names it" "trace.sh: cannot read: $D/shut"
  check_no_file "TRACE-5.6: b, no test file was run" "$T/a_test.sh.ran"
fi
chmod 755 "$D/shut"

# ---- TRACE-5.7 and TRACE-5.8: default folders of the working directory's repository

# P is the script's repository, with a decoy test that leaves a ran file if
# it is ever run; R is the target repository; O is outside any repository.
GITENV='-u TRACE_RUNNING -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE'
fx 57
P=$D/plugin
mkp() {
  mkdir -p "$1/scripts/tests" "$1/docs/specs/x"
  printf '#### Scenario X-1.1: S\n' > "$1/docs/specs/x/spec.md"
  printf ': > "$0.ran"\necho "ok X-1.1: works"\n' > "$1/scripts/tests/x_test.sh"
}
mkdir -p "$P/scripts/tests" "$P/docs/specs/decoy"
cp "$TRACE" "$HERE/../lib.sh" "$P/scripts/"
printf '#### Scenario DECOY-1.1: S\n' > "$P/docs/specs/decoy/spec.md"
printf ': > "$0.ran"\necho "ok DECOY-1.1: decoy"\n' > "$P/scripts/tests/decoy_test.sh"
git init -q "$P"
R=$D/target
mkp "$R"
git init -q "$R"

# run0 <folder> [VAR=value]...: trace.sh of P with no arguments from <folder>.
run0() {
  _dir=$1
  shift
  # shellcheck disable=SC2086
  _out=$(cd "$_dir" && env $GITENV "$@" sh "$P/scripts/trace.sh" 2> "$TMP/err" < /dev/null)
  _st=$?
}

# t57a <label> <folder>: the check of case a, run from <folder>.
t57a() {
  rm -f "$P/scripts/tests/decoy_test.sh.ran" "$R/scripts/tests/x_test.sh.ran"
  run0 "$1"
  if [ "$_st" -eq 0 ] && [ "$_out" = "X-1.1 tested x_test.sh" ] && [ -e "$R/scripts/tests/x_test.sh.ran" ] && [ ! -e "$P/scripts/tests/decoy_test.sh.ran" ]; then
    ok "$2"
  else
    not_ok "$2: got '$_out' status $_st"
    return 1
  fi
}

t57a "$R" "TRACE-5.7: a, no arguments read the working directory's repository"
t57a "$R/docs/specs/x" "TRACE-5.7: b, the top level, not the working directory, gives the folders"

fx 57c
R=$D/my\ target
mkp "$R"
git init -q "$R"
t57a "$R" "TRACE-5.7: c, a repository path with a space"

fx 57d
R=$D/target
mkp "$R"
git init -q "$R"
git -C "$R" add -A
git -C "$R" -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -q --no-verify -m fixture
git -C "$R" worktree add -q --detach "$D/wt"
mkdir -p "$D/wt/docs/specs/y"
printf '#### Scenario Y-1.1: S\n\n**Verified by:** not yet: r\n' > "$D/wt/docs/specs/y/spec.md"
run0 "$D/wt"
if [ "$_st" -eq 0 ] && [ "$_out" = "$(lines 'X-1.1 tested x_test.sh' 'Y-1.1 not-yet r')" ]; then
  ok "TRACE-5.7: d, a linked worktree reads its own folders"
else
  not_ok "TRACE-5.7: d, a linked worktree reads its own folders: got '$_out' status $_st"
fi
run0 "$R"
if [ "$_st" -eq 0 ] && [ "$_out" = "X-1.1 tested x_test.sh" ]; then
  ok "TRACE-5.7: d, the main worktree does not see the other's folders"
else
  not_ok "TRACE-5.7: d, the main worktree does not see the other's folders: got '$_out' status $_st"
fi

fx 57e
R=$D/target
mkp "$R"
git init -q "$R"
rm -rf "$R/docs/specs"
rm -f "$P/scripts/tests/decoy_test.sh.ran"
run0 "$R"
_e=$(cat "$TMP/err")
case $_e in
  ("trace.sh: not a folder: "*"/docs/specs") _eok=1 ;;
  (*) _eok=0 ;;
esac
if [ "$_st" -eq 2 ] && [ -z "$_out" ] && [ "$_eok" -eq 1 ] && [ ! -e "$R/scripts/tests/x_test.sh.ran" ] && [ ! -e "$P/scripts/tests/decoy_test.sh.ran" ]; then
  ok "TRACE-5.7: e, a repository without docs/specs exits 2"
else
  not_ok "TRACE-5.7: e, a repository without docs/specs exits 2: got '$_out' status $_st error '$_e'"
fi

fx 57f
R=$D/target
mkp "$R"
git init -q "$R"
run0 "$R" TRACE_RUNNING=/some/other
if [ "$_st" -eq 2 ] && [ -z "$_out" ]; then
  ok "TRACE-5.7: f, the TRACE-5.4 refusal still comes first"
else
  not_ok "TRACE-5.7: f, the TRACE-5.4 refusal still comes first: got '$_out' status $_st"
fi
check_err_is "TRACE-5.7: f, the refusal text is TRACE-5.4's" "trace.sh: already running the tests; a test must pass folders"

# g, trial break: the check of case a run from P must fail.
fx 57g
R=$D/target
mkp "$R"
git init -q "$R"
if (t57a "$P" "inner") > /dev/null; then
  not_ok "trial-break: the TRACE-5.7 check passed when run from the script's repository"
else
  ok "trial-break: the TRACE-5.7 check fails when run from the script's repository"
fi

# TRACE-5.8
fx 58
P=$D/plugin
mkdir -p "$P/scripts/tests" "$P/docs/specs/decoy"
cp "$TRACE" "$HERE/../lib.sh" "$P/scripts/"
printf '#### Scenario DECOY-1.1: S\n' > "$P/docs/specs/decoy/spec.md"
printf ': > "$0.ran"\necho "ok DECOY-1.1: decoy"\n' > "$P/scripts/tests/decoy_test.sh"
O=$D/outside
mkp "$O"
GIT_CEILING_DIRECTORIES=$(cd "$D" && pwd -P)
export GIT_CEILING_DIRECTORIES
if _top=$(cd "$O" && git rev-parse --show-toplevel 2> /dev/null); then
  not_ok "TRACE-5.8: setup: git finds a repository at $_top above $D"
else
  run0 "$O"
  if [ "$_st" -eq 2 ] && [ -z "$_out" ] && [ ! -e "$O/scripts/tests/x_test.sh.ran" ] && [ ! -e "$P/scripts/tests/decoy_test.sh.ran" ]; then
    ok "TRACE-5.8: a, outside a repository exits 2 and runs nothing"
  else
    not_ok "TRACE-5.8: a, outside a repository exits 2 and runs nothing: got '$_out' status $_st"
  fi
  check_err_is "TRACE-5.8: a, standard error is the one line" "trace.sh: not in a git repository; give <specs> <tests>"
  rm -rf "$O"
  mkdir "$O"
  run0 "$O"
  if [ "$_st" -eq 2 ] && [ -z "$_out" ]; then
    ok "TRACE-5.8: b, an empty folder outside a repository exits 2"
  else
    not_ok "TRACE-5.8: b, an empty folder outside a repository exits 2: got '$_out' status $_st"
  fi
  check_err_is "TRACE-5.8: b, standard error is the one line" "trace.sh: not in a git repository; give <specs> <tests>"
  run0 "$O" TRACE_RUNNING=1
  if [ "$_st" -eq 2 ] && [ -z "$_out" ]; then
    ok "TRACE-5.8: c, the TRACE-5.4 refusal comes first"
  else
    not_ok "TRACE-5.8: c, the TRACE-5.4 refusal comes first: got '$_out' status $_st"
  fi
  check_err_is "TRACE-5.8: c, the refusal text is TRACE-5.4's" "trace.sh: already running the tests; a test must pass folders"
  rm -rf "$O"
  mkp "$O"
  _out=$(cd "$O" && env $GITENV sh "$P/scripts/trace.sh" docs/specs scripts/tests 2> "$TMP/err" < /dev/null)
  _st=$?
  if [ "$_st" -eq 0 ] && [ "$_out" = "X-1.1 tested x_test.sh" ]; then
    ok "TRACE-5.8: d, with two arguments no repository is needed"
  else
    not_ok "TRACE-5.8: d, with two arguments no repository is needed: got '$_out' status $_st"
  fi
fi
unset GIT_CEILING_DIRECTORIES

# ---- TRACE-6: Partial runs

# The line that marks a test file as one that reads documents. It is held in a
# variable, never as a whole line of this file's source, which would mark this
# file itself.
MARK='# trace: reads documents'
RAN=': > "$0.ran"'

# mkF <case>: the fixture F of the test design.
mkF() {
  fx "$1"
  mkspec a CAP-1.1 CAP-1.2 "CAP-1.3|not yet: r" "CAP-1.4|[run]($U1)" CAP-1.5
  mktest a_test.sh "$MARK" "$RAN" "echo 'ok CAP-1.1: works'"
  mktest b_test.sh "$RAN" "echo 'ok CAP-1.2: works'" "echo 'ok CAP-1.4: works'"
}

# part <label> <option> <status> <expected>: check_run with the option on the
# fixture folders, after removing the ran files of an earlier run.
part() {
  rm -f "$T"/*.ran
  check_run "$1" "$3" "$4" "$2" "$S" "$T"
}

# ---- TRACE-6.1: Only the tests that read documents

mkF 61a
part "TRACE-6.1: a, only the marked file runs, what it does not check is not-run" --documents 0 \
  "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 not-run -' 'CAP-1.3 not-yet r' "CAP-1.4 evidence [run]($U1)" 'CAP-1.5 not-run -')"
check_errs "TRACE-6.1: a, standard error holds only the progress of the one file" \
  "$(progress 1 1 a_test.sh)"
if [ -e "$T/a_test.sh.ran" ]; then
  ok "TRACE-6.1: a, the marked file ran"
else
  not_ok "TRACE-6.1: a, the marked file did not run"
fi
check_no_file "TRACE-6.1: a, the unmarked file did not run" "$T/b_test.sh.ran"

mkF 61b
chk "TRACE-6.1: b, without an option both run and nothing is not-run" 1 \
  "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 tested b_test.sh' 'CAP-1.3 not-yet r' 'CAP-1.4 tested b_test.sh' 'CAP-1.5 uncovered -')"

fx 61c
mkspec a CAP-1.1
mktest a_test.sh "echo 'ok CAP-1.1: works'"
mktest b_test.sh "$MARK" "echo 'ok CAP-1.1: works'"
part "TRACE-6.1: c, the source is the file that ran" --documents 0 "CAP-1.1 tested b_test.sh"

fx 61d
mkspec a CAP-1.1
mktest a_test.sh "$RAN" "echo 'ok CAP-1.1: works'"
part "TRACE-6.1: d, no marked file" --documents 0 "CAP-1.1 not-run -"
check_errs "TRACE-6.1: d, nothing on standard error" ""
check_no_file "TRACE-6.1: d, the unmarked file did not run" "$T/a_test.sh.ran"

fx 61e
mkspec a CAP-1.1 CAP-1.2
mktest a_test.sh "$MARK$CR" "echo 'ok CAP-1.1: works'"
{
  printf '%s\n' "echo 'ok CAP-1.2: works'"
  printf '%s' "$MARK"
} > "$T/b_test.sh"
part "TRACE-6.1: e, the marker with CRLF, and as a last line without a line end" --documents 0 \
  "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 tested b_test.sh')"

# mkNear <case>: four test files whose lines only look like the marker.
mkNear() {
  fx "$1"
  mkspec a CAP-1.1 CAP-1.2 CAP-1.3 CAP-1.4
  mktest a_test.sh " $MARK" "$RAN" "echo 'ok CAP-1.1: works'"
  mktest b_test.sh "$MARK too" "$RAN" "echo 'ok CAP-1.2: works'"
  mktest c_test.sh "echo '$MARK'" "$RAN" "echo 'ok CAP-1.3: works'"
  mktest d_test.sh '# TRACE: READS DOCUMENTS' "$RAN" "echo 'ok CAP-1.4: works'"
}

mkNear 61f
part "TRACE-6.1: f, a line that only looks like the marker does not mark" --documents 0 \
  "$(lines 'CAP-1.1 not-run -' 'CAP-1.2 not-run -' 'CAP-1.3 not-run -' 'CAP-1.4 not-run -')"
for _f in a b c d; do
  check_no_file "TRACE-6.1: f, ${_f}_test.sh did not run" "$T/${_f}_test.sh.ran"
done

# g and h: a copy of trace.sh in one repository, run from another.
fx 61g
P=$D/plugin
mkdir -p "$P/scripts"
cp "$TRACE" "$HERE/../lib.sh" "$P/scripts/"
R=$D/target
mkp "$R"
git init -q "$R"
# shellcheck disable=SC2086
_out=$(cd "$R" && env $GITENV sh "$P/scripts/trace.sh" --documents 2> "$TMP/err" < /dev/null)
_st=$?
check_last "TRACE-6.1: g, the option without folders reads the repository's folders" 0 "X-1.1 not-run -"
check_no_file "TRACE-6.1: g, the unmarked test did not run" "$R/scripts/tests/x_test.sh.ran"
_out=$(cd "$R" && env TRACE_RUNNING=1 sh "$P/scripts/trace.sh" --documents 2> "$TMP/err" < /dev/null)
_st=$?
check_last "TRACE-6.1: h, the option without folders inside a test run is refused" 2 ""
check_err_is "TRACE-6.1: h, standard error says why" "trace.sh: already running the tests; a test must pass folders"

mkF 61i
# i_usage <what> <args>...: the arguments are a usage error.
i_usage() {
  _what=$1
  shift
  check_run "TRACE-6.1: i, $_what is a usage error" 2 "" "$@"
  check_err "TRACE-6.1: i, $_what, usage on standard error" "$USAGE"
}
i_usage "an option and one folder" --documents "$S"
i_usage "an option and three arguments" --documents "$S" "$T" x
i_usage "two options" --documents --not-documents
i_usage "an unknown option" --other "$S" "$T"
i_usage "an option after the folders" "$S" "$T" --documents
check_no_file "TRACE-6.1: i, the marked file did not run" "$T/a_test.sh.ran"
check_no_file "TRACE-6.1: i, the unmarked file did not run" "$T/b_test.sh.ran"

# ---- TRACE-6.2: Only the other tests

mkF 62a
part "TRACE-6.2: a, only the unmarked file runs, what it does not check is not-run" --not-documents 0 \
  "$(lines 'CAP-1.1 not-run -' 'CAP-1.2 tested b_test.sh' 'CAP-1.3 not-yet r' 'CAP-1.4 tested b_test.sh' 'CAP-1.5 not-run -')"
check_errs "TRACE-6.2: a, standard error holds only the progress of the one file" \
  "$(progress 1 1 b_test.sh)"
check_no_file "TRACE-6.2: a, the marked file did not run" "$T/a_test.sh.ran"

mkNear 62b
part "TRACE-6.2: b, files with lines that only look like the marker all run" --not-documents 0 \
  "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 tested b_test.sh' 'CAP-1.3 tested c_test.sh' 'CAP-1.4 tested d_test.sh')"

# ---- TRACE-6.3: A failure in a partial run

fx 63a
mkspec a CAP-1.1
mktest a_test.sh "$MARK" "echo 'FAIL CAP-1.1: x'" 'exit 1'
part "TRACE-6.3: a, a marked file that fails, with --documents" --documents 1 "CAP-1.1 failing a_test.sh"
check_err "TRACE-6.3: a, standard error names the file" "trace.sh: a_test.sh exited 1"

fx 63b
mkspec a CAP-1.1
mktest b_test.sh "$RAN" 'exit 1'
part "TRACE-6.3: b, an unmarked file that fails, with --not-documents" --not-documents 1 "CAP-1.1 not-run -"
check_err "TRACE-6.3: b, standard error names the file" "trace.sh: b_test.sh exited 1"
part "TRACE-6.3: c, the failing unmarked file does not fail --documents" --documents 0 "CAP-1.1 not-run -"
check_no_file "TRACE-6.3: c, it did not run" "$T/b_test.sh.ran"

_docs=$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 not-run -' 'CAP-1.3 not-yet r' "CAP-1.4 evidence [run]($U1)" 'CAP-1.5 not-run -')
_rest=$(lines 'CAP-1.1 not-run -' 'CAP-1.2 tested b_test.sh' 'CAP-1.3 not-yet r' 'CAP-1.4 tested b_test.sh' 'CAP-1.5 not-run -')
mkF 63d
echo '#### Scenario CAP-1.6 S' >> "$S/a/spec.md"
part "TRACE-6.3: d, a malformed heading fails --documents" --documents 1 "$_docs"
check_err "TRACE-6.3: d, --documents names it" "not a scenario heading"
part "TRACE-6.3: d, a malformed heading fails --not-documents" --not-documents 1 "$_rest"
check_err "TRACE-6.3: d, --not-documents names it" "not a scenario heading"

mkF 63e
printf '%s\n' '#### Scenario CAP-1.1: Copy' >> "$S/a/spec.md"
part "TRACE-6.3: e, an ID used twice fails --documents" --documents 1 "$(lines "$_docs" 'CAP-1.1 tested a_test.sh')"
check_err "TRACE-6.3: e, standard error names it" "duplicate scenario ID CAP-1.1"

# ---- TRACE-7.1: Several files at the same time

# run_jobs <value> [<option>]: trace.sh with TRACE_JOBS set to the value, on
# the fixture folders; sets _out and _st, standard error in $TMP/err.
run_jobs() {
  _v=$1
  shift
  _out=$(env TRACE_JOBS="$_v" sh "$TRACE" "$@" "$S" "$T" 2> "$TMP/err" < /dev/null)
  _st=$?
}

# by_place <n>: $TMP/err.place is standard error with its first 2 x <n> lines
# grouped by the <i> of "[<i>/", in the order they came within a group, and the
# lines without one before all groups; the other lines follow unchanged. Side by
# side, the progress lines of different files mix.
by_place() {
  awk -v head="$((2 * $1))" '
    NR <= head && match($0, /\[[0-9]+\//) {
      i = substr($0, RSTART + 1, RLENGTH - 2) + 0
      group[i] = group[i] $0 "\n"
      if (i > max) max = i
      next
    }
    NR <= head { other = other $0 "\n"; next }
    { rest = rest $0 "\n" }
    END {
      printf "%s", other
      for (i = 1; i <= max; i++) printf "%s", group[i]
      printf "%s", rest
    }
  ' "$TMP/err" > "$TMP/err.place"
}

# mkawait <tries> [file]: $D/await.sh (or the file), which a test file sources.
# await <command>... tries the command until it succeeds, and returns 1 after
# that many tries, so no test file waits without a limit.
mkawait() {
  cat > "${2:-$D/await.sh}" <<EOF
await() {
  _try=0
  while [ "\$_try" -lt $1 ]; do
    "\$@" && return 0
    _try=\$((_try + 1))
    sleep 0.2 2> /dev/null || sleep 1
  done
  return 1
}
# holds <folder> <n>: the folder holds n files or more.
holds() {
  set -- "\$2" "\$1"/*
  [ -e "\$2" ] && [ \$((\$# - 1)) -ge "\$1" ]
}
# gone <process ID>: no such process.
gone() {
  ! kill -0 "\$1" 2> /dev/null
}
EOF
}

# check_unset <label> <file>...: each file holds exactly "unset".
check_unset() {
  _label=$1
  shift
  _wrong=
  for _f in "$@"; do
    _held=$(cat "$_f" 2> /dev/null)
    [ "$_held" = unset ] || _wrong="$_wrong ${_f##*/} holds '$_held'"
  done
  if [ -z "$_wrong" ]; then
    ok "$_label"
  else
    not_ok "$_label:$_wrong"
  fi
}

# mkO <case> <tries>: the fixture O of the test design. Each file notes in
# $0.n how many files run while it does.
mkO() {
  fx "$1"
  mkspec a "CAP-1.1|not yet: r"
  mkdir "$D/on" "$D/started"
  mkawait "$2"
  for _f in a b c; do
    mktest "${_f}_test.sh" \
      ". '$D/await.sh'" \
      'name=${0##*/}' \
      'echo "$name" >> "$0.calls"' \
      'echo "${TRACE_JOBS-unset}" > "$0.env"' \
      "mkdir '$D/on/'\"\$name\"" \
      ": > '$D/started/'\"\$name\"" \
      'late=' \
      "await holds '$D/started' 2 || late=1" \
      "[ -n \"\$late\" ] || holds '$D/started' 3 || sleep 1" \
      "set -- '$D/on'/*" \
      'echo $# > "$0.n"' \
      "rmdir '$D/on/'\"\$name\"" \
      '[ -z "$late" ] || exit 9' \
      'exit 0'
  done
  # b and c are longer, so that a start by size is not one in byte order.
  echo '# longer' >> "$T/b_test.sh"
  printf '%s\n' '# longer' '# longer still' >> "$T/c_test.sh"
}

# overlap <label>: in fixture O two files ran at the same time, and never three.
overlap() {
  _two=
  _wrong=
  _seen=
  for _f in a b c; do
    _held=$(cat "$T/${_f}_test.sh.n" 2> /dev/null | tr -d ' ')
    _seen="$_seen '$_held'"
    case $_held in
      1) ;;
      2) _two=1 ;;
      *) _wrong=1 ;;
    esac
  done
  if [ -n "$_two" ] && [ -z "$_wrong" ]; then
    ok "$1"
    return 0
  fi
  not_ok "$1: the files saw$_seen running"
  return 1
}

mkO 71a 150
run_jobs 2
check_last "TRACE-7.1: a, three files with two jobs pass" 0 "CAP-1.1 not-yet r"
overlap "TRACE-7.1: a, two files run at the same time, never three"
_calls=$(cat "$T/a_test.sh.calls" "$T/b_test.sh.calls" "$T/c_test.sh.calls" 2> /dev/null)
if [ "$_calls" = "$(lines a_test.sh b_test.sh c_test.sh)" ]; then
  ok "TRACE-7.1: a, each file runs once"
else
  not_ok "TRACE-7.1: a, each file runs once: the calls were '$_calls'"
fi
by_place 3
check_errs "TRACE-7.1: a, a started and a finished line for each file, numbered in byte order" \
  "$(progress 1 3 a_test.sh; progress 2 3 b_test.sh; progress 3 3 c_test.sh)" "$TMP/err.place"
# The same run shows TRACE-7.7.
check_unset "TRACE-7.7: a, TRACE_JOBS=2 is not set in a test file" \
  "$T/a_test.sh.env" "$T/b_test.sh.env" "$T/c_test.sh.env"

fx 71b
mkspec a CAP-1.1 CAP-1.2
mktest a_test.sh 'echo x >> "$0.calls"' "echo 'ok CAP-1.1: works'"
mktest "c d_test.sh" 'echo x >> "$0.calls"' "echo 'ok CAP-1.2: works'"
run_jobs 08
check_last "TRACE-7.1: b, more jobs than files, with a leading zero" 0 \
  "$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 tested c d_test.sh')"
_calls=$(cat "$T/a_test.sh.calls" "$T/c d_test.sh.calls" 2> /dev/null)
if [ "$_calls" = "$(lines x x)" ]; then
  ok "TRACE-7.1: b, each file runs once"
else
  not_ok "TRACE-7.1: b, each file runs once: the calls were '$_calls'"
fi
by_place 2
check_errs "TRACE-7.1: b, only the progress of the two files" \
  "$(progress 1 2 a_test.sh; progress 2 2 'c d_test.sh')" "$TMP/err.place"

fx 71c
mkspec a "CAP-1.1|not yet: r"
run_jobs 2
check_last "TRACE-7.1: c, an empty tests folder" 0 "CAP-1.1 not-yet r"
check_errs "TRACE-7.1: c, nothing on standard error" ""

# d, trial break: one after another, no file sees another.
mkO 71d 0
run_jobs 1
if (overlap "inner") > /dev/null; then
  not_ok "TRACE-7.1: d, trial break: the overlap check passed on files run one after another"
else
  ok "TRACE-7.1: d, trial break: the overlap check fails on files run one after another"
fi

# ---- TRACE-7.2: The same report

# a_test.sh is the first in byte order to check CAP-1.1 and, side by side, ends
# after c_test.sh, which checks it too.
fx 72a
mkspec a CAP-1.1 CAP-1.2 CAP-1.3
mkawait 150
mktest a_test.sh \
  ". '$D/await.sh'" \
  "if [ -e '$D/side' ]; then await grep -q 'c_test.sh finished' '$TMP/err' || exit 9; fi" \
  "echo 'ok CAP-1.1: works'" "echo 'ok CAP-1.2: works'" 'exit 0'
mktest b_test.sh "echo 'FAIL CAP-1.2: broken'" 'exit 1'
mkcheck c_test.sh 0 "ok CAP-1.1" "ok CAP-1.2"
mktest d_test.sh "echo 'FAIL CAP-1.3: broken'" 'exit 0'
_same=$(lines 'CAP-1.1 tested a_test.sh' 'CAP-1.2 failing b_test.sh' 'CAP-1.3 failing d_test.sh')
chk "TRACE-7.2: a, the report one after another" 1 "$_same"
: > "$D/side"
run_jobs 4
check_last "TRACE-7.2: a, the same report and status with four jobs" 1 "$_same"

mkF 72b
run_jobs 2 --documents
check_last "TRACE-7.2: b, --documents with two jobs gives the report of one after another" 0 "$_docs"
check_no_file "TRACE-7.2: b, the unmarked file did not run" "$T/b_test.sh.ran"

# ---- TRACE-7.3: Messages about failing files

# a_test.sh ends last, whatever starts first.
fx 73a
mkspec a "CAP-1.1|not yet: r"
mkdir "$D/started"
mkawait 150
mktest a_test.sh \
  ". '$D/await.sh'" \
  ": > '$D/started/a'" \
  "await test -e '$D/started/b' || exit 9" \
  "await grep -q 'b_test.sh finished' '$TMP/err' || exit 9" \
  "await grep -q 'c_test.sh finished' '$TMP/err' || exit 9" \
  "printf '%s\\n' a1 a2 a3 a4 a5 a6 >&2" \
  'exit 3'
mktest b_test.sh \
  ". '$D/await.sh'" \
  ": > '$D/started/b'" \
  "await test -e '$D/started/a' || exit 9" \
  'echo b1 >&2' \
  'exit 4'
mktest c_test.sh "echo 'FAIL NOPE-1.1: x'" 'exit 0'
run_jobs 2
check_last "TRACE-7.3: a, two failing files that run at the same time fail the run" 1 "CAP-1.1 not-yet r"
by_place 3
check_errs "TRACE-7.3: a, the messages follow the last finished line, in byte order, each with its own lines" \
  "$(progress 1 3 a_test.sh; progress 2 3 b_test.sh; progress 3 3 c_test.sh
     lines 'trace.sh: a_test.sh exited 3' '  a2' '  a3' '  a4' '  a5' '  a6' \
       'trace.sh: b_test.sh exited 4' '  b1' 'trace.sh: c_test.sh printed a FAIL line but exited 0')" \
  "$TMP/err.place"

# ---- TRACE-7.4: Not asked for, or a wrong value

# The fixture Q of the test design.
fx 74q
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh 'echo "${TRACE_JOBS-unset}" > "$0.env"' 'exit 3'
mktest b_test.sh '# longer' 'echo "${TRACE_JOBS-unset}" > "$0.env"' 'exit 0'
# Whole and in this order: the message about a_test.sh comes before b_test.sh
# starts only when the files run one after another.
_one=$(progress 1 2 a_test.sh; lines 'trace.sh: a_test.sh exited 3'; progress 2 2 b_test.sh)
chk "TRACE-7.4: a, without TRACE_JOBS" 1 "CAP-1.1 not-yet r"
check_errs "TRACE-7.4: a, the files run one after another" "$_one"
rm -f "${T:?}"/*.env
run_jobs ''
check_last "TRACE-7.4: b, an empty TRACE_JOBS" 1 "CAP-1.1 not-yet r"
check_errs "TRACE-7.4: b, the files run one after another" "$_one"
check_unset "TRACE-7.7: b, an empty TRACE_JOBS is not set in a test file" "$T/a_test.sh.env" "$T/b_test.sh.env"
rm -f "${T:?}"/*.env
run_jobs 1
check_last "TRACE-7.4: c, TRACE_JOBS=1" 1 "CAP-1.1 not-yet r"
check_errs "TRACE-7.4: c, the files run one after another" "$_one"
check_unset "TRACE-7.7: b, TRACE_JOBS=1 is not set in a test file" "$T/a_test.sh.env" "$T/b_test.sh.env"

fx 74d
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh ': > "$0.ran"' 'exit 0'
for _val in 0 -1 2x 1.5 00; do
  run_jobs "$_val"
  check_last "TRACE-7.4: d, '$_val' exits 2 with no output" 2 ""
  check_err_is "TRACE-7.4: d, '$_val' is named on standard error" \
    "trace.sh: TRACE_JOBS must be a whole number above 0, got '$_val'"
done
check_no_file "TRACE-7.4: d, no test file was run" "$T/a_test.sh.ran"

# ---- TRACE-7.5: Interrupted

# A sh that starts a command in the background makes it ignore an interrupt,
# which it cannot undo. So trace.sh does not run in the background here, and a
# test file sends the signal. RUN75 writes the process ID of trace.sh to the
# file given first; exec keeps that ID.
RUN75='echo $$ > "$1"; shift; exec sh "$@"'

# mkI <case> <signal> [<prefix>]: the fixture I of the test design. The first
# file to see a second one running sends the signal, once, to the process ID of
# trace.sh, with the prefix "-" to its whole process group.
mkI() {
  fx "$1"
  mkspec a "CAP-1.1|not yet: r"
  mkdir "$D/started"
  mkawait 150
  mkawait 25 "$D/await25.sh"
  for _f in a b c; do
    mktest "${_f}_test.sh" \
      ". '$D/await.sh'" \
      'trap ": > \"$0.int\"" INT' \
      'echo $$ > "$0.pid"' \
      ": > '$D/started/'\"\${0##*/}\"" \
      "await holds '$D/started' 2 || exit 9" \
      "if (set -C; : > '$D/sent') 2> /dev/null; then kill -$2 \"${3-}\$(cat '$D/pid')\"; fi" \
      'await false' \
      ': > "$0.end"' \
      'exit 0'
  done
}

# mkL <case> <signal>: the fixture L of the test design. Each file waits for a
# long command, which makes the mark and sends the signal, so the file is surely
# waiting then. The command has a process of its own below it. The cleanup of the
# file takes a second, so that a second signal or a run that ends too soon shows.
mkL() {
  fx "$1"
  mkspec a "CAP-1.1|not yet: r"
  mkdir "$D/started"
  mkawait 150
  mkawait 25 "$D/await25.sh"
  lines \
    ". '$D/await.sh'" \
    'sleep 40 &' \
    'echo $! > "$1.sleep.pid"' \
    ": > '$D/started/'\"\${1##*/}\"" \
    "await holds '$D/started' 2 || exit 9" \
    "if (set -C; : > '$D/sent') 2> /dev/null; then kill -$2 \"\$(cat '$D/pid')\"; fi" \
    'wait' > "$D/long.sh"
  for _f in a b c; do
    mktest "${_f}_test.sh" \
      'trap "exit 1" HUP INT TERM' \
      'trap "sleep 1; : > \"$0.clean\"" EXIT' \
      'echo $$ > "$0.pid"' \
      "sh '$D/long.sh' \"\$0\"" \
      ': > "$0.end"' \
      'exit 0'
  done
}

# check_clean <label>: two test files have cleaned up, and two did start. Call it
# right after the run: trace.sh waits for that.
check_clean() {
  _n=0
  _clean=0
  for _f in "$D/started"/*; do
    [ -e "$_f" ] || continue
    _n=$((_n + 1))
    [ ! -e "$T/${_f##*/}.clean" ] || _clean=$((_clean + 1))
  done
  if [ "$_n" -eq 2 ] && [ "$_clean" -eq 2 ]; then
    ok "$1, the files that started had cleaned up when trace.sh ended"
  else
    not_ok "$1, the files that started had cleaned up when trace.sh ended: $_n started, $_clean cleaned up, standard error '$(cat "$TMP/err")'"
  fi
}

# check_stopped <label>: the run on fixture I or L, with status _st and standard
# output in $D/out, was stopped. A process of a test file that still runs is ended.
check_stopped() {
  _o=$(cat "$D/out")
  if [ "$_st" -eq 130 ] && [ -z "$_o" ]; then
    ok "$1, status 130 and no output"
  else
    not_ok "$1, status 130 and no output: got '$_o' status $_st, standard error '$(cat "$TMP/err")'"
  fi
  if [ -e "$D/sent" ]; then
    ok "$1, the signal was sent"
  else
    not_ok "$1, the signal was not sent"
  fi
  _left=
  for _f in "$T"/*.pid; do
    [ -e "$_f" ] || continue
    _p=$(cat "$_f")
    if ! (. "$D/await25.sh" && await gone "$_p"); then
      _left="$_left ${_f##*/}"
      kill -KILL "$_p" 2> /dev/null
    fi
  done
  if [ -z "$_left" ]; then
    ok "$1, the running test files are stopped"
  else
    not_ok "$1, the running test files are stopped: still running:$_left"
  fi
  _n=0
  for _f in "$D/started"/*; do
    [ ! -e "$_f" ] || _n=$((_n + 1))
  done
  _ended=
  for _f in "$T"/*.end; do
    [ ! -e "$_f" ] || _ended="$_ended ${_f##*/}"
  done
  if [ "$_n" -eq 2 ] && [ -z "$_ended" ]; then
    ok "$1, no other file starts and none runs to its end"
  else
    not_ok "$1, no other file starts and none runs to its end: $_n started, ended:$_ended"
  fi
}

mkI 75a TERM
env TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_st=$?
check_stopped "TRACE-7.5: a, TERM"

# b and c: env gives trace.sh the default for an interrupt back, which this
# file ignores when a worker in CI runs it.
_got=$(env --default-signal=INT sh -c 'trap "echo got" INT; kill -INT $$' 2> /dev/null)
if [ "$_got" = got ]; then
  mkI 75b INT
  env --default-signal=INT TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
  _st=$?
  check_stopped "TRACE-7.5: b, INT"
else
  echo "skip TRACE-7.5: b, INT: env --default-signal=INT cannot give a command the default for an interrupt here"
fi

# c: the signal goes to the whole process group, as with Ctrl+C. bash with
# set -m gives the command a group of its own; the exit after it keeps bash
# from becoming the command, which would leave it in this group.
if [ "$_got" != got ]; then
  echo "skip TRACE-7.5: c, INT to the process group: env --default-signal=INT cannot give a command the default for an interrupt here"
elif ! bash -c 'set -m; sh -c "kill -0 -\$\$"; exit $?' > /dev/null 2>&1; then
  echo "skip TRACE-7.5: c, INT to the process group: no bash whose set -m gives a command a process group of its own"
else
  mkI 75c INT -
  bash -c 'set -m; "$@"; exit $?' _ env --default-signal=INT TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
  _st=$?
  check_stopped "TRACE-7.5: c, INT to the process group"
  check_no_file "TRACE-7.5: c, a_test.sh gets no interrupt of its own" "$T/a_test.sh.int"
  check_no_file "TRACE-7.5: c, b_test.sh gets no interrupt of its own" "$T/b_test.sh.int"
fi

mkL 75d TERM
env TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_st=$?
check_clean "TRACE-7.5: d, TERM during a command"
check_stopped "TRACE-7.5: d, TERM during a command"

# e: a worker in CI makes this file ignore a hangup too; env gives the default back.
_env=
for _e in env 'env --default-signal=HUP'; do
  [ "$($_e sh -c 'trap "echo got" HUP; kill -HUP $$' 2> /dev/null)" != got ] || { _env=$_e; break; }
done
if [ -n "$_env" ]; then
  mkL 75e HUP
  $_env TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
  _st=$?
  check_clean "TRACE-7.5: e, HUP during a command"
  check_stopped "TRACE-7.5: e, HUP during a command"
else
  echo "skip TRACE-7.5: e, HUP: a hangup is ignored here, and env --default-signal=HUP cannot give a command the default back"
fi

# g: an awk that comes first on PATH sends the hangup when trace.sh reads the spec.
if [ -n "$_env" ]; then
  fx 75g
  mkspec a "CAP-1.1|not yet: r"
  mktest a_test.sh ': > "$0.ran"' 'exit 0'
  mktest b_test.sh ': > "$0.ran"' 'exit 0'
  mkdir "$D/bin" "$D/tmp"
  lines '#!/bin/sh' \
    "if (set -C; : > '$D/sent') 2> /dev/null; then kill -HUP \"\$(cat '$D/pid')\"; fi" \
    "exec '$(command -v awk)' \"\$@\"" > "$D/bin/awk"
  chmod +x "$D/bin/awk"
  $_env PATH="$D/bin:$PATH" TMPDIR="$D/tmp" TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
  _st=$?
  if [ -e "$D/sent" ] && [ "$_st" -eq 130 ] && [ -z "$(cat "$D/out")$(ls -A "$D/tmp")" ] &&
    [ ! -e "$T/a_test.sh.ran" ] && [ ! -e "$T/b_test.sh.ran" ]; then
    ok "TRACE-7.5: g, HUP before the test files start, status 130 and nothing left behind"
  else
    not_ok "TRACE-7.5: g, HUP before the test files start: status $_st, left '$(ls -A "$D/tmp")', output '$(cat "$D/out")', standard error '$(cat "$TMP/err")'"
  fi
else
  echo "skip TRACE-7.5: g, HUP before the test files start: as case e"
fi

# h: a ps that comes first on PATH shows a user name that ends in a number.
mkL 75h TERM
mkdir "$D/bin"
lines '#!/bin/sh' \
  "'$(command -v ps)' \"\$@\" | sed '1!s/^ *[^ ][^ ]*/Student 2/'" > "$D/bin/ps"
chmod +x "$D/bin/ps"
env PATH="$D/bin:$PATH" TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_st=$?
check_clean "TRACE-7.5: h, TERM with a user name that ends in a number"
check_stopped "TRACE-7.5: h, TERM with a user name that ends in a number"

# f: trace.sh is killed outright, which no trap sees. A file sends the signal once
# two have started; each then waits until trace.sh is gone, notes its worker and
# ends. When both workers are gone, neither can still take the third file. The run
# leaves its work folder behind, so it gets a temporary folder of its own.
fx 75f
mkspec a "CAP-1.1|not yet: r"
mkdir "$D/started" "$D/workers" "$D/tmp"
mkawait 150
for _f in a b c; do
  mktest "${_f}_test.sh" \
    ". '$D/await.sh'" \
    'name=${0##*/}' \
    ": > '$D/started/'\"\$name\"" \
    "await holds '$D/started' 2 || exit 9" \
    "if (set -C; : > '$D/sent') 2> /dev/null; then kill -KILL \"\$(cat '$D/pid')\"; fi" \
    "await gone \"\$(cat '$D/pid')\" || exit 9" \
    "echo \"\$PPID\" > '$D/'\"\$name.worker\"" \
    "mv '$D/'\"\$name.worker\" '$D/workers/'\"\$name\"" \
    ': > "$0.end"' \
    'exit 0'
done
env TMPDIR="$D/tmp" TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_gone=
if (. "$D/await.sh" && await holds "$D/workers" 2); then
  _gone=1
  for _f in "$D/workers"/*; do
    _p=$(cat "$_f")
    (. "$D/await.sh" && await gone "$_p") || _gone=
  done
fi
_n=0
_ended=0
for _f in "$D/started"/*; do
  [ -e "$_f" ] || continue
  _n=$((_n + 1))
  [ ! -e "$T/${_f##*/}.end" ] || _ended=$((_ended + 1))
done
if [ -e "$D/sent" ] && [ -n "$_gone" ] && [ "$_n" -eq 2 ] && [ "$_ended" -eq 2 ]; then
  ok "TRACE-7.5: f, killed outright, no other file starts"
else
  not_ok "TRACE-7.5: f, killed outright, no other file starts: $_n started, $_ended ended, workers gone '$_gone', standard error '$(cat "$TMP/err")'"
fi

# ---- TRACE-7.6: A test file without a result

# A test file stops its own worker, which is its parent. The shell may print a
# line of its own about that, so standard error is not compared whole.

# check_noresult <label> <expected>: the lines that name a file without a
# result are exactly these.
check_noresult() {
  _got=$(grep '^trace\.sh: .* gave no result$' "$TMP/err")
  if [ "$_got" = "$2" ]; then
    ok "$1"
  else
    not_ok "$1: standard error was '$(cat "$TMP/err")'"
  fi
}

fx 76a
mkspec a CAP-1.1 CAP-1.2
mktest a_test.sh "echo 'ok CAP-1.1: works'" 'echo boom >&2' 'kill -KILL "$PPID"' 'exit 0'
mkcheck b_test.sh 0 "ok CAP-1.2"
run_jobs 2
check_last "TRACE-7.6: a, a file without a result fails the run, its scenarios are failing" 1 \
  "$(lines 'CAP-1.1 failing a_test.sh' 'CAP-1.2 tested b_test.sh')"
check_noresult "TRACE-7.6: a, standard error names only that file" "trace.sh: a_test.sh gave no result"
check_line "TRACE-7.6: a, followed by the end of its standard error" "$TMP/err" "  boom"

# Two workers and three files that stop theirs: one file never starts.
fx 76b
mkspec a "CAP-1.1|not yet: r"
for _f in a b c; do
  mktest "${_f}_test.sh" 'kill -KILL "$PPID"' 'exit 0'
done
run_jobs 2
check_last "TRACE-7.6: b, the missing results alone fail the run" 1 "CAP-1.1 not-yet r"
check_noresult "TRACE-7.6: b, each file is named, the one never started too, in byte order" \
  "$(lines 'trace.sh: a_test.sh gave no result' 'trace.sh: b_test.sh gave no result' 'trace.sh: c_test.sh gave no result')"

# c to f: a file that goes on after its worker was stopped.

# mkOrphan <case> <line for the trap of a_test.sh> <line>...: a_test.sh stops its worker and
# goes on with a long command; the other lines are those of b_test.sh.
mkOrphan() {
  fx "$1"
  mkspec a "CAP-1.1|not yet: r"
  mkawait 150
  mktest a_test.sh \
    "trap \"$2 exit 1\" TERM" \
    'trap ": > \"$0.clean\"" EXIT' \
    'echo "$$" > "$0.pid"' \
    'kill -KILL "$PPID"' \
    ': > "$0.alone"' \
    'sleep 40' \
    ': > "$0.end"' \
    'exit 0'
  shift 2
  mktest b_test.sh "$@"
}

# end_orphan: end a_test.sh where it still runs, so that it does not outlive this test.
end_orphan() {
  [ -e "$T/a_test.sh.clean" ] || kill -KILL "$(cat "$T/a_test.sh.pid")" 2> /dev/null || :
}

# check_orphan <label>: a_test.sh was stopped, has cleaned up and is gone.
check_orphan() {
  if [ -e "$T/a_test.sh.clean" ] && [ ! -e "$T/a_test.sh.end" ] && ! grep -q 'still runs' "$TMP/err" &&
    (. "$D/await.sh" && await gone "$(cat "$T/a_test.sh.pid")"); then
    ok "$1, the file without its worker is stopped and has cleaned up"
  else
    not_ok "$1, the file without its worker is stopped and has cleaned up: left '$(ls "$T")', standard error '$(cat "$TMP/err")'"
    end_orphan
  fi
}

# c: a ps that comes first on PATH shows a letter that is not ASCII as "??".
mkOrphan 76c-josé '' 'exit 0'
mkdir "$D/bin"
lines '#!/bin/sh' "'$(command -v ps)' \"\$@\" | LC_ALL=C sed 's#76c-jos[^/]*/#76c-jos??/#g'" > "$D/bin/ps"
chmod +x "$D/bin/ps"
_out=$(env PATH="$D/bin:$PATH" COLUMNS=40 TRACE_JOBS=2 sh "$TRACE" "$S" "$T" 2> "$TMP/err" < /dev/null)
_st=$?
check_orphan "TRACE-7.6: c, at the end of the run"
check_last "TRACE-7.6: c, it fails the run" 1 "CAP-1.1 not-yet r"
check_noresult "TRACE-7.6: c, standard error names only that file" "trace.sh: a_test.sh gave no result"

# The lines name the folder of the case, which mkOrphan has yet to make.
_d=$TMP/76d
mkOrphan 76d '' ". '$_d/await.sh'" "await test -e '$_d/tests/a_test.sh.alone' || exit 9" \
  "kill -TERM \"\$(cat '$_d/pid')\"" 'sleep 40'
env TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_st=$?
_out=$(cat "$D/out")
check_orphan "TRACE-7.6: d, TERM after the worker was stopped"
check_last "TRACE-7.6: d, TERM after the worker was stopped, status 130 and no output" 130 ""

mkOrphan 76e "kill -TERM \$(cat '$TMP/76e/pid');" 'exit 0'
env TRACE_JOBS=2 sh -c "$RUN75" _ "$D/pid" "$TRACE" "$S" "$T" > "$D/out" 2> "$TMP/err" < /dev/null
_st=$?
_out=$(cat "$D/out")
check_orphan "TRACE-7.6: e, TERM while trace.sh stops the file"
check_last "TRACE-7.6: e, TERM while trace.sh stops the file, status 130 and no output" 130 ""

# f: ps shows the file in another folder, as when its ID is now the process of a file
# with the same name in another worktree. That one must get no TERM.
mkOrphan 76f '' 'exit 0'
mkdir "$D/bin"
lines '#!/bin/sh' "'$(command -v ps)' \"\$@\" | sed 's#/76f/#/other/#g'" > "$D/bin/ps"
chmod +x "$D/bin/ps"
_out=$(env PATH="$D/bin:$PATH" TRACE_JOBS=2 sh "$TRACE" "$S" "$T" 2> "$TMP/err" < /dev/null)
_st=$?
if [ -e "$T/a_test.sh.alone" ] && [ ! -e "$T/a_test.sh.clean" ]; then
  ok "TRACE-7.6: f, a file of that name in another folder gets no TERM"
else
  not_ok "TRACE-7.6: f, a file of that name in another folder gets no TERM: left '$(ls "$T")'"
fi
check_line "TRACE-7.6: f, it is named" "$TMP/err" "trace.sh: a_test.sh still runs"
check_last "TRACE-7.6: f, it fails the run" 1 "CAP-1.1 not-yet r"
end_orphan

# ---- Trial break: the helper must be able to fail

fx tb
mkspec a CAP-1.1
mkcheck a_test.sh 1 "FAIL CAP-1.1"
if (chk "trial-break: inner" 0 "CAP-1.1 tested a_test.sh") > /dev/null; then
  not_ok "trial-break: check_run passed on a wrong line"
else
  ok "trial-break: check_run fails on a wrong line"
fi

# TB2: the TRACE-1.8 fixture checked against glob order must fail. Without
# a locale that globs a before B, glob order is byte order and it shows
# nothing, so it skips.
if [ -z "$LOC" ]; then
  echo "skip trial-break: the byte order check fails on the glob order: no locale found in which the glob puts a before B"
elif (t18a "trial-break: inner" 'CAP-1.1 not-yet s' 'OTH-1.1 not-yet r') > /dev/null; then
  not_ok "trial-break: the byte order check passed on the glob order"
else
  ok "trial-break: the byte order check fails on the glob order"
fi

# TB3: with the guard unable to act, the rerun check must fail.
fx tb3
if (t55 "trial-break: inner" "env -u TRACE_RUNNING sh" "$S" "$T") > /dev/null; then
  not_ok "trial-break: the rerun check passed on an unguarded rerun"
else
  ok "trial-break: the rerun check fails on an unguarded rerun"
fi

# TB4: a skip line changed to an ok line makes the scenario tested, so the
# check of TRACE-2.3 case f must fail.
fx tb4
mkspec a "CAP-1.1|not yet: r"
mktest a_test.sh "echo 'ok   CAP-1.1: a, no locale found'" "echo 'ok   locale picker: c, the locale picker rejects C and POSIX'" 'exit 0'
if (chk "trial-break: inner" 0 "CAP-1.1 not-yet r") > /dev/null; then
  not_ok "trial-break: the skip line check passed on an ok line"
else
  ok "trial-break: the skip line check fails on an ok line"
fi

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
