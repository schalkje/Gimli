#!/usr/bin/env sh
# Test scripts/tasks.sh against requirement ROUTE-5 of the task routing spec.
#
#   sh scripts/tests/tasks_test.sh
#
# Covers ROUTE-5.1 to ROUTE-5.7 in docs/specs/task-routing/spec.md. The cases
# are those of docs/changes/135-parallel-build/test-design.md, and the ROUTE-5.7
# cases ao to at and the trial break au those of docs/changes/165-stream-worktree-gaps/test-design.md.
# Prints one line
# per check and a summary; exits 1 if any check fails. Fixtures are written to
# a temporary directory. Uses no network, no gh and no git.

set -u

HERE=$(dirname "$0")
TASKS="$HERE/../tasks.sh"

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

PASS=0
FAIL=0
N=0

NL=$(printf '\n_')
NL=${NL%_}
CR=$(printf '\r')

ok() {
  PASS=$((PASS + 1))
  echo "ok   $1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  echo "FAIL $1"
}

# mk <file> <spec>...: write a tasks.md. A spec is
#   ID|stream|depends|status|owns|flag|extra
# stream and status: "-" leaves the line out, "~" writes it empty.
# depends: "-" leaves the line out. owns: empty means docs/t<n>.md, "a + b"
# means `a`, `b`, "none" is the bare word, "=text" is the raw value.
# flag "nokind" leaves out Kind, Complexity and Covers; extra is one more body
# line after the field list.
mk() {
  _f=$1
  shift
  printf '# Tasks: fixture\n\nPart of the fixture.\n\n| Stream | Tasks | Notes |\n|---|---|---|\n| A | T1, T2 | fixture |\n\n' >"$_f"
  for _spec in "$@"; do
    IFS='|' read -r _id _st _dep _sts _own _flag _extra <<EOF
$_spec
EOF
    _n=${_id#T}
    case "$_own" in
      '') _ov="\`docs/t$_n.md\`" ;;
      none) _ov=none ;;
      =*) _ov=${_own#=} ;;
      *) _ov=$(printf '%s' "$_own" | awk -F' [+] ' '{ s = ""; for (i = 1; i <= NF; i++) s = s (i > 1 ? ", " : "") "`" $i "`"; print s }') ;;
    esac
    {
      printf '### %s: Task %s\n\n' "$_id" "$_n"
      case "$_st" in
        -) ;;
        '~') printf '%s\n' '- **Stream:**' ;;
        *) printf '%s\n' "- **Stream:** $_st" ;;
      esac
      case "$_dep" in
        -) ;;
        *) printf '%s\n' "- **Depends on:** $_dep" ;;
      esac
      if [ "$_flag" != nokind ]; then
        printf '%s\n' '- **Kind:** implement' '- **Complexity:** low'
      fi
      printf '%s\n' "- **Owns:** $_ov"
      if [ "$_flag" != nokind ]; then
        printf '%s\n' '- **Covers:** none'
      fi
      case "$_sts" in
        -) ;;
        '~') printf '%s\n' '- **Status:**' ;;
        *) printf '%s\n' "- **Status:** $_sts" ;;
      esac
      printf '\nFixture task %s.\n' "$_n"
      [ -z "$_extra" ] || printf '%s\n' "$_extra"
      printf '\n'
    } >>"$_f"
  done
}

# crlf <file>: convert the file to CRLF line endings.
crlf() {
  awk '{ printf "%s\r\n", $0 }' "$1" >"$1.crlf" && mv "$1.crlf" "$1"
}

# fx <spec>...: write a fresh fixture, its path in $F.
fx() {
  N=$((N + 1))
  F="$T/f$N.md"
  mk "$F" "$@"
}

# check_ready <ID> <label> <expected> <file> [<running>...]: stdout equals the
# expected text, status 0, stderr empty, no carriage return. Returns 1 on fail.
check_ready() {
  _id=$1
  _label=$2
  _want=$3
  _file=$4
  shift 4
  _out=$(sh "$TASKS" ready "$_file" "$@" 2>"$T/err")
  _st=$?
  _err=$(cat "$T/err")
  _bad=
  [ "$_st" -eq 0 ] || _bad="$_bad status $_st;"
  [ "$_out" = "$_want" ] || _bad="$_bad stdout '$_out', expected '$_want';"
  [ -z "$_err" ] || _bad="$_bad stderr '$_err';"
  case "$_out" in
    *"$CR"*) _bad="$_bad carriage return in stdout;" ;;
  esac
  if [ -z "$_bad" ]; then
    ok "$_id: $_label"
    return 0
  fi
  not_ok "$_id: $_label:$_bad"
  return 1
}

# check_bad <ID> <label> <message line> <args...>: status 2, nothing on stdout,
# and the message as a whole line on stderr. Returns 1 on fail.
check_bad() {
  _id=$1
  _label=$2
  _msg=$3
  shift 3
  _out=$(sh "$TASKS" "$@" 2>"$T/err")
  _st=$?
  _bad=
  [ "$_st" -eq 2 ] || _bad="$_bad status $_st;"
  [ -z "$_out" ] || _bad="$_bad stdout '$_out';"
  _gx=-Fx
  case "$_msg" in "tasks.sh ready "*) _gx=-F ;; esac # the usage line sits inside the usage text
  grep $_gx -e "$_msg" "$T/err" >/dev/null 2>&1 ||_bad="$_bad stderr lacks '$_msg' (got '$(cat "$T/err")');"
  if [ -z "$_bad" ]; then
    ok "$_id: $_label"
    return 0
  fi
  not_ok "$_id: $_label:$_bad"
  return 1
}

# trial <ID> <label> <command...>: the command, a check, must fail.
trial() {
  _tid=$1
  _tlabel=$2
  shift 2
  if ("$@") >/dev/null 2>&1; then
    not_ok "$_tid: trial break: $_tlabel passed"
  else
    ok "$_tid: trial break: $_tlabel"
  fi
}

S="start"

# ---------------------------------------------------------------- ROUTE-5.1
ID=ROUTE-5.1
BASE1="T1|A|none|todo|"
fx "T1|A|none|todo|" "T2|B|T1|todo|" "T3|C|T1|todo|"
F1=$F
check_ready $ID "a: only T1 starts" "start T1" "$F1"
check_ready $ID "b: T1 running, nothing starts" "" "$F1" T1
fx "T1|A|none|deferred|" "T2|B|T1|todo|" "T3|C|T1|todo|"
check_ready $ID "c: dependency deferred, nothing starts" "" "$F"
fx "T1|A|none|done|" "T2|B|T1|done|" "T3|C|T1|done|"
check_ready $ID "d: all done, nothing starts" "" "$F"
fx "T1|A|T2|todo|" "T2|B|none|todo|"
check_ready $ID "e: dependency on a later task" "start T2" "$F"

# ---------------------------------------------------------------- ROUTE-5.2
ID=ROUTE-5.2
fx "T1|A|none|done|" "T2|B|T1|todo|" "T3|C|T1|todo|"
F52=$F
check_ready $ID "a: T2 and T3 fan out" "start T2${NL}start T3" "$F52"
for sep in "T1, T2" "T1 T2" "T1,T2" "T1 ,  T2"; do
  fx "T1|A|none|done|" "T2|B|T1|todo|" "T3|C|T1|todo|" "T4|D|$sep|todo|"
  check_ready $ID "b: T4 waits for T2 (dep '$sep')" "start T2${NL}start T3" "$F"
  fx "T1|A|none|done|" "T2|B|T1|done|" "T3|C|T1|todo|" "T4|D|$sep|todo|"
  check_ready $ID "c: T4 starts when T2 done (dep '$sep')" "start T3${NL}start T4" "$F"
done
crlf "$F52"
check_ready $ID "d: CRLF file" "start T2${NL}start T3" "$F52"
fx "T1|A|none|done|" "T2|B|T1|done|" "T3|C|T1|todo|" "T4|D|T1, T2|todo|"
crlf "$F"
check_ready $ID "e: CRLF file, T4 starts" "start T3${NL}start T4" "$F"
fx "T10|D|none|todo|" "T2|B|none|todo|" "T9|C|none|todo|"
check_ready $ID "f: numeric ID order" "start T2${NL}start T9${NL}start T10" "$F"
fx "T1|A|none|done|" "T2|B|T1|todo|" "T3|C|T1|todo||-|- **Status:** done"
check_bad $ID "g: a field written twice" "tasks.sh: T3 has two Status lines" ready "$F"
TS=$(printf 'todo  \t')
fx "T1|A|none|done|" "T2|B|T1|$TS|" "T3|C|T1|todo|"
check_ready $ID "h: trailing spaces and tab in Status" "start T2${NL}start T3" "$F"
fx "T1|A|none|done|" "T2|B|T1|todo|" "T3|C|T1|todo|"
trial $ID "check_ready fails on the wrong order" check_ready $ID x "start T3${NL}start T2" "$F"

# ---------------------------------------------------------------- ROUTE-5.3
ID=ROUTE-5.3
fx "T1|A|none|done|" "T2|B|T1|todo|" "T3|C|T1|done|" "T4|B|T1|todo|"
F53=$F
check_ready $ID "a: T2 running holds stream B" "" "$F53" T2
check_ready $ID "b: T2 chosen holds T4" "start T2" "$F53"
fx "T1|A|none|done|" "T2|B|T1|done|" "T3|C|T1|done|" "T4|B|T1|todo|"
check_ready $ID "c: running T2 takes stream B whatever the file says" "" "$F" T2
fx "T1|A|none|done|" "T2|B|T1|done|" "T5|C|T2|todo|"
check_ready $ID "d: a running task is not done for its dependants" "" "$F" T2
check_ready $ID "e: T5 starts when T2 is not running" "start T5" "$F"

# ---------------------------------------------------------------- ROUTE-5.4
ID=ROUTE-5.4
D1="T1|A|none|done|"
fx "$D1" "T2|B|T1|todo|docs/a.md" "T3|C|T1|todo|docs/a.md"
F54=$F
check_ready $ID "a: equal paths overlap" "start T2${NL}wait T3 T2 docs/a.md" "$F54"
fx "$D1" "T2|B|T1|todo|docs/" "T3|C|T1|todo|docs/a.md"
check_ready $ID "b: a folder holds a file" "start T2${NL}wait T3 T2 docs/a.md" "$F"
fx "$D1" "T2|B|T1|todo|docs/a.md" "T3|C|T1|todo|docs/"
check_ready $ID "c: a file inside a folder" "start T2${NL}wait T3 T2 docs/a.md" "$F"
fx "$D1" "T2|B|T1|todo|docs/" "T3|C|T1|todo|docs/sub/"
check_ready $ID "d: folder holds folder" "start T2${NL}wait T3 T2 docs/sub/" "$F"
for pair in "docs/a.md|docs/a.md.bak" "docs/|docsx/a.md" "docs/a/|docs/ab.md" "none|none" "none|docs/"; do
  p2=${pair%%|*}
  p3=${pair#*|}
  fx "$D1" "T2|B|T1|todo|$p2" "T3|C|T1|todo|$p3"
  check_ready $ID "e: no overlap '$p2' and '$p3'" "start T2${NL}start T3" "$F"
done
check_ready $ID "f: T2 running, T3 waits" "wait T3 T2 docs/a.md" "$F54" T2
fx "$D1" "T2|B|T1|todo|docs/a.md + docs/b.md" "T3|C|T1|todo|x.md + docs/b.md + docs/a.md"
check_ready $ID "g: first overlapping entry in Owns order" "start T2${NL}wait T3 T2 docs/b.md" "$F"
fx "$D1" "T2|B|T1|todo|docs/" "T4|D|T1|todo|docs/sub/x.md" "T5|E|T1|todo|docs/sub/"
check_ready $ID "h: lowest task and narrower entry" "wait T5 T2 docs/sub/" "$F" T4 T2
fx "$D1" "T2|B|T1|todo|docs/b.md + docs/a.md" "T3|C|T1|todo|docs/"
check_ready $ID "i: T2's first entry that T3 holds" "start T2${NL}wait T3 T2 docs/b.md" "$F"
fx "$D1" "T2|B|T1|todo|docs/a.md" "T4|B|T1|todo|docs/a.md"
check_ready $ID "j: stream holds, no wait line" "" "$F" T2
fx "$D1" "T2|B|T1|todo|docs/a.md" "T3|C|T2|todo|docs/a.md"
check_ready $ID "k: dependency holds, no wait line" "start T2" "$F"
fx "$D1" "T2|B|T1|todo|" "T3|C|T1|todo|" "T5|D|T1|todo|" "T6|E|T1|todo|docs/t2.md"
check_ready $ID "l: the limit holds, no wait line" "start T5" "$F" T2 T3
fx "$D1" "T2|B|T1|todo|docs/a.md" "T3|C|T1|todo|docs/a.md + docs/x.md" "T4|D|T1|todo|docs/x.md" "T5|C|T1|todo|docs/y.md"
check_ready $ID "m: a waiting task takes neither stream nor files" "start T2${NL}wait T3 T2 docs/a.md${NL}start T4${NL}start T5" "$F"
fx "$D1" "T2|B|T1|todo|docs/b.md" 'T3|C|T1|todo|=`docs/a.md` and `docs/b.md` (new)'
check_bad $ID "n: text outside backticks" "tasks.sh: T3 has Owns text outside backticks: '\`docs/a.md\` and \`docs/b.md\` (new)'" ready "$F"
fx "$D1" "T2|B|T1|todo|docs" "T3|C|T1|todo|docs/a.md"
check_ready $ID "q: an entry holds what starts with it and /" "start T2${NL}wait T3 T2 docs/a.md" "$F"
fx "$D1" "T2|B|T1|todo|docs/A.md" "T3|C|T1|todo|docs/a.md"
check_ready $ID "r: case is ignored" "start T2${NL}wait T3 T2 docs/a.md" "$F"
trial $ID "check_ready fails on an output that ignores the overlap" check_ready $ID x "start T2${NL}start T3" "$F54"

# ---------------------------------------------------------------- ROUTE-5.5
ID=ROUTE-5.5
fx "T1|A|none|todo|" "T2|B|none|todo|" "T3|C|none|todo|" "T4|D|none|todo|"
F55=$F
check_ready $ID "a: three start" "start T1${NL}start T2${NL}start T3" "$F55"
check_ready $ID "b: one running" "start T1${NL}start T3" "$F55" T2
check_ready $ID "c: T1 running" "start T2${NL}start T3" "$F55" T1
check_ready $ID "d: two running" "start T3" "$F55" T1 T2
check_ready $ID "e: three running" "" "$F55" T1 T2 T3
fx "T1|A|none|todo|" "T2|B|none|todo|" "T3|C|none|todo|" "T4|D|none|todo|" "T5|E|none|todo|"
F55b=$F
check_ready $ID "f: more than three running" "" "$F55b" T1 T2 T3 T4
check_ready $ID "g: five tasks, three start" "start T1${NL}start T2${NL}start T3" "$F55b"
check_ready $ID "h: a repeated ID counts once" "start T1${NL}start T3" "$F55" T2 T2
check_ready $ID "i: running IDs in any order" "start T2" "$F55" T3 T1
MAX_AGENTS=1
export MAX_AGENTS
check_ready $ID "j: the limit is not read from the environment" "start T1${NL}start T2${NL}start T3" "$F55"
unset MAX_AGENTS

# ---------------------------------------------------------------- ROUTE-5.6
ID=ROUTE-5.6
s6() { # s6 <T1 status> <T2> <T3> <T4>
  fx "T1|A|none|$1|" "T2|A|T3|$2|" "T3|A|T1|$3|" "T4|A|none|$4|"
}
s6 todo todo todo todo
check_ready $ID "a: run 1" "start T1" "$F"
s6 done todo todo todo
check_ready $ID "a: run 2" "start T3" "$F"
s6 done todo done todo
check_ready $ID "a: run 3" "start T2" "$F"
s6 done done done todo
check_ready $ID "a: run 4" "start T4" "$F"
s6 done done done done
check_ready $ID "a: run 5" "" "$F"
s6 done todo deferred todo
check_ready $ID "b: dependency deferred" "start T4" "$F"
fx "T1|A|none|todo|docs/a.md" "T2|A|none|todo|docs/a.md"
check_ready $ID "c: stream holds, no wait line" "start T1" "$F"
s6 todo todo todo todo
check_ready $ID "d: T1 running" "" "$F" T1

# ---------------------------------------------------------------- ROUTE-5.7
ID=ROUTE-5.7
USAGE='tasks.sh ready <tasks.md> [<running ID>...]'
fx "T1|A|none|todo|" "T2|B|T1|todo|" "T3|C|T1|todo|"
V=$F
check_bad $ID "a: no arguments" "$USAGE"
check_bad $ID "b: ready without a file" "$USAGE" ready
check_bad $ID "c: first argument is not ready" "$USAGE" start "$V"
check_bad $ID "d: file cannot be read" "tasks.sh: cannot read '$T/missing.md'" ready "$T/missing.md"
printf '# Tasks: fixture\n\nPart of the fixture.\n\n| Stream | Tasks | Notes |\n|---|---|---|\n| A | T1 | fixture |\n' >"$T/empty.md"
check_bad $ID "e: no tasks" "tasks.sh: no tasks in '$T/empty.md'" ready "$T/empty.md"
fx "T1|A|none|todo|" "T2|-|none|todo|"
check_bad $ID "f: no Stream" "tasks.sh: T2 has no Stream" ready "$F"
fx "T1|A|none|todo|" "T2|~|none|todo|"
check_bad $ID "g: empty Stream" "tasks.sh: T2 has no Stream" ready "$F"
fx "T1|A|none|todo|" "T2|B|none|-|"
check_bad $ID "h: no Status" "tasks.sh: T2 has no Status" ready "$F"
fx "T1|A|none|todo|" "T2|B|none|~|"
crlf "$F"
check_bad $ID "i: empty Status in a CRLF file" "tasks.sh: T2 has no Status" ready "$F"
fx "T1|A|none|todo|" "T2|B|none|doing|"
check_bad $ID "j: unknown Status" "tasks.sh: T2 has an unknown Status 'doing'. Valid: todo done deferred" ready "$F"
fx "T1|A|none|done|" "T3|C|T1, T9|todo|"
check_bad $ID "k: dependency is not a task" "tasks.sh: T3 depends on 'T9', which is not a task" ready "$F"
fx "T1|A|none|done|" "T2|B|none|done|" "T3|C|T1 and T2|todo|"
check_bad $ID "l: dependency word is not a task" "tasks.sh: T3 depends on 'and', which is not a task" ready "$F"
check_bad $ID "m: running ID is not a task" "tasks.sh: running task 'T9' is not a task" ready "$V" T9
fx "T1|-|none|done|" "T2|B|none|todo|"
check_bad $ID "n: every task is validated" "tasks.sh: T1 has no Stream" ready "$F"
fx "T1|A|none|todo||nokind"
check_ready $ID "o: no Kind, Complexity or Covers is not invalid" "start T1" "$F"
fx "T1|A|none|todo|" "T2|B|none|todo|=docs/a.md, docs/b.md"
check_bad $ID "q: Owns paths without backticks" "tasks.sh: T2 has Owns without a path in backticks: 'docs/a.md, docs/b.md'" ready "$F"
fx "T1|A|none|todo|" "T1|A|none|todo|"
check_bad $ID "r: a reused ID" "tasks.sh: T1 appears twice" ready "$F"
cat >"$T/s.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2, T3 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** done

Fixture task 1.

### T2: Task 2

- **Stream:** B
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t2.md`
- **Covers:** none
- **Status:** todo

Fixture task 2.

### T3: Task 3

- **Stream:** C
- **Depends on:** T1,
  T2
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t3.md`
- **Covers:** none
- **Status:** todo

Fixture task 3.
EOF
check_bad $ID "s: indented line after Depends on" "tasks.sh: T3 has a line after its Depends on field that is indented; keep a field on one line" ready "$T/s.md"
cat >"$T/t.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T3 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T3: Task 3

- **Stream:** C
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/a.md`
  `docs/b.md`
- **Covers:** none
- **Status:** todo

Fixture task 3.
EOF
check_bad $ID "t: indented line after Owns" "tasks.sh: T3 has a line after its Owns field that is indented; keep a field on one line" ready "$T/t.md"
cat >"$T/u.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.
  more text
EOF
check_ready $ID "u: blank line and description paragraph after the fields" "start T1" "$T/u.md"
cat >"$T/v.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

- **Note:** see below
  - an item
EOF
check_ready $ID "v: a description bullet that is not a field" "start T1" "$T/v.md"
cat >"$T/w.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T2: Task 2

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/a.md`, `docs/b.md
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_bad $ID "w: Owns line with an unclosed backtick" "tasks.sh: T2 has an Owns line with an odd number of backticks: '\`docs/a.md\`, \`docs/b.md'" ready "$T/w.md"
cat >"$T/x.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T3 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** done

Fixture task 1.

### T3: Task 3

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/a.md`,
`docs/b.md`
- **Covers:** none
- **Status:** todo

Fixture task 3.
EOF
check_bad $ID "x: lazy continuation after Owns" "tasks.sh: T3 has a line after its Owns field that is not a field, a blank line or a heading; keep a field on one line" ready "$T/x.md"
cat >"$T/y.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo
#### Notes

Fixture task 1.
EOF
check_ready $ID "y: a heading right after a field" "start T1" "$T/y.md"
cat >"$T/z.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:**
- **Covers:** none
- **Status:** todo
EOF
check_bad $ID "z: an empty Owns value" "tasks.sh: T1 has an empty Owns; write none or paths in backticks" ready "$T/z.md"
cat >"$T/aa.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T2: Task 2

- **Stream:** B
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t2.md`
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_bad $ID "aa: no Depends on" "tasks.sh: T2 has no Depends on" ready "$T/aa.md"
cat >"$T/ab.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T2: Task 2

- **Stream:** B
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_bad $ID "ab: no Owns" "tasks.sh: T2 has no Owns" ready "$T/ab.md"
cat >"$T/ac.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T2: Task 2

- **Stream:** b
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t2.md`
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_bad $ID "ac: lowercase Stream" "tasks.sh: T2 has a Stream that is not one capital letter: 'b'" ready "$T/ac.md"
cat >"$T/ad.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T2: Task 2

- **Stream:** B (tests)
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t2.md`
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_bad $ID "ad: Stream with words" "tasks.sh: T2 has a Stream that is not one capital letter: 'B (tests)'" ready "$T/ad.md"
cat >"$T/ae.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T3 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

### T3 Add tests

Fixture task 3.
EOF
check_bad $ID "ae: heading without colon" "tasks.sh: the heading '### T3 Add tests' has no colon after the task ID" ready "$T/ae.md"
cat >"$T/af.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

```
### T7: sample
- **Stream:** Z
- **Status:** todo
```
EOF
check_ready $ID "af: fenced block in a description is ignored" "start T1" "$T/af.md"
cat >"$T/ag.md" <<'EOF'
# Tasks: fixture

Part of the fixture.

| Stream | Tasks | Notes |
|---|---|---|
| A | T1, T2 | fixture |

### T1: Task 1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t1.md`
- **Covers:** none
- **Status:** todo

Fixture task 1.

```
### T7: sample
- **Stream:** Z
- **Status:** todo
```

### T2: Task 2

- **Stream:** B
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/t2.md`
- **Covers:** none
- **Status:** todo

Fixture task 2.
EOF
check_ready $ID "ag: task after a fenced block" "start T1${NL}start T2" "$T/ag.md"
fx "T1|A|none|todo|" "T2|B|none|todo||-|- **Owns:** \`x.md\`"
check_bad $ID "ah: a field written twice" "tasks.sh: T2 has two Owns lines" ready "$F"
fx "T1|A|none|todo|" "T2|B||todo|"
check_bad $ID "ai: empty Depends on" "tasks.sh: T2 has an empty Depends on; write none or task IDs" ready "$F"
fx "T1|A|none|todo|" 'T2|B|none|todo|=`b.md`, a.md'
check_bad $ID "aj: a path outside backticks" "tasks.sh: T2 has Owns text outside backticks: '\`b.md\`, a.md'" ready "$F"
fx "T1|A|none|todo|" "T2|B|none|todo|./a.md"
check_bad $ID "ak: a path starting ./" "tasks.sh: T2 has an Owns path that is not written plainly: './a.md'" ready "$F"
fx "T1|A|none|todo|" 'T2|B|none|todo|=` a.md`'
check_bad $ID "al: a space inside the backticks" "tasks.sh: T2 has an Owns path that is not written plainly: ' a.md'" ready "$F"
fx "T1|A|none|todo|" "T2|B|none|todo|"
sed 's/^### T2:/#### T2:/' "$F" >"$T/am.md"
check_bad $ID "am: a task heading at another level" "tasks.sh: the heading '#### T2: Task 2' is not written as ### T<n>: <title>" ready "$T/am.md"
awk '{ print } /^- \*\*Status:\*\*/ && !d { print "```"; d = 1 }' "$F" >"$T/an.md"
check_bad $ID "an: a fence right after a field line" "tasks.sh: T1 has a line after its Status field that is not a field, a blank line or a heading; keep a field on one line" ready "$T/an.md"
# ao to at: an empty Owns value (ROUTE-5.7, docs/changes/165-stream-worktree-gaps/test-design.md)
fx "T1|A|none|todo|" "T2|B|T1|todo|=  "
check_bad $ID "ao: Owns with three spaces only" "tasks.sh: T2 has an empty Owns; write none or paths in backticks" ready "$F"
fx "T1|A|none|todo|" "T2|B|T1|todo|="
awk '{ if ($0 == "- **Owns:** ") printf "- **Owns:**\t\n"; else print }' "$F" >"$T/ap.md"
check_bad $ID "ap: Owns with one tab only" "tasks.sh: T2 has an empty Owns; write none or paths in backticks" ready "$T/ap.md"
cp "$T/z.md" "$T/aq.md"
crlf "$T/aq.md"
check_bad $ID "aq: empty Owns in a CRLF file" "tasks.sh: T1 has an empty Owns; write none or paths in backticks" ready "$T/aq.md"
fx "T1|A|none|done|=" "T2|B|T1|todo|"
check_bad $ID "ar: done task with empty Owns blocks its dependant" "tasks.sh: T1 has an empty Owns; write none or paths in backticks" ready "$F"
fx "T1|A|none|todo|=  none  "
check_ready $ID "as: Owns none with spaces around" "start T1" "$F"
fx "T1|A|none|todo|" "T2|B|T1|todo|=\`\`"
check_bad $ID "at: Owns of two backticks" "tasks.sh: T2 has Owns without a path in backticks: '\`\`'" ready "$F"
trial $ID "check_ready fails on an empty Owns value" check_ready $ID x "start T1" "$T/z.md"
trial $ID "check_bad fails on a valid file" check_bad $ID x "$USAGE" ready "$V"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
