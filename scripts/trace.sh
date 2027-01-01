#!/usr/bin/env sh
# List every scenario of the specs with whether something shows it holds.
#
#   trace.sh [<specs> <tests>]   print "<ID> <status> <source>" per scenario
#   trace.sh --documents [<specs> <tests>]       the same, running only the
#                                test files that read documents
#   trace.sh --not-documents [<specs> <tests>]   the same, running only the
#                                other test files
#
# Reads <specs>/*/spec.md (not _template) and runs <tests>/*_test.sh with sh;
# the defaults are docs/specs and scripts/tests under the top folder of the git
# repository the working directory is in (not the script's own repository);
# outside one, a run with no arguments exits 2.
# Spec and test files are read in byte order (LC_ALL=C sort, the system's
# sort where command -p finds one, so not Windows' sort.exe), whatever the
# locale. Status: tested (a test file exits 0 and prints "ok <ID>:"),
# evidence or not-yet (a "**Verified by:**" paragraph under the scenario: that
# line and the lines after it up to a blank line, heading, fence or another
# Verified by line, joined with one space), failing, uncovered, not-run.
# A test file reads documents when one of its lines, less a carriage return at
# the end, is exactly "# trace: reads documents". With an option, which is the
# first argument, a scenario that would be uncovered is not-run instead, since
# a test that did not run may check it; not-run does not change the exit
# status, and a run without an option never prints it. All else is as in a
# run without an option.
# The source is "-" when there is none. Exit 1 when a scenario is uncovered or
# failing, a test file exits non-zero, a heading of any level is found whose
# text starts with "scenario" in any case, not followed by a lowercase letter,
# unless it starts exactly "#### Scenario <ID>:" or with the word "scenarios"
# in any case, followed by a non-letter or the end,
# or two headings share an ID, or a test prints a FAIL line; exit 2 on a
# usage error, a path that is not a folder or cannot be read, a run with
# no arguments from inside a test trace.sh started, or a run of a tests
# folder that a run above it is already running. TRACE_RUNNING holds those
# folders (physical paths), one per line, compared as folders (test -ef), not
# as text; a folder path that holds a newline is not supported. The rules are
# in docs/specs/traceability/spec.md; scripts/tests/trace_test.sh checks them.
# Standard error gets a line when each test file starts and another when it
# finishes: "trace.sh: [<i>/<n>] <test file> started" and
# "... finished in <s> s".
#
# TRACE_JOBS in the environment is how many test files may run at the same time.
# Unset, empty or 1: one after another. Any other value than a whole number above 0
# exits 2 before a test runs. Use more than 1 only where the test files share
# nothing, such as a file, a port or a database, and none depends on getting an
# interrupt or a hangup itself: side by side they ignore both. Standard output and the
# exit status stay the same; the messages about files that failed then come after the
# last file has finished, in byte order. <i> is the place of the file in byte order,
# whatever starts first. A file that leaves no exit status, because what ran it was
# stopped, is named as "trace.sh: <test file> gave no result" and counts as one that
# exits non-zero; if it still runs at the end, it is stopped as below, when ps -ef shows
# its path. Side by side, an interrupt, a hangup or TERM sends TERM to the running files
# and the processes below them, waits up to 10 seconds for the files to end, and exits
# 130; a file that has not ended then is named as "trace.sh: <test file> still runs". A file whose worker
# is gone gets its TERM about 5 seconds after the others. Killed outright, trace.sh
# starts no other file either. The test files do not get TRACE_JOBS.

set -eu

. "$(dirname "$0")/lib.sh"

# The part of the test files to run: all, documents or not-documents.
PART=all
case ${1:-} in
  --documents) PART=documents; shift ;;
  --not-documents) PART=not-documents; shift ;;
esac

# How many test files at the same time. The tests must not see the setting.
JOBS=${TRACE_JOBS:-1}
unset TRACE_JOBS
case $JOBS in
  *[!0-9]*) good="" ;;
  *[1-9]*) good=1 ;;
  *) good="" ;;
esac
if [ -z "$good" ]; then
  printf "trace.sh: TRACE_JOBS must be a whole number above 0, got '%s'\n" "$JOBS" >&2
  exit 2
fi
# Without leading zeros, which would make it octal in the shell's arithmetic.
while :; do
  case $JOBS in
    0*) JOBS=${JOBS#0} ;;
    *) break ;;
  esac
done

case $# in
  0) if [ -n "${TRACE_RUNNING:-}" ]; then
       echo "trace.sh: already running the tests; a test must pass folders" >&2
       exit 2
     fi
     if ! ROOT=$(git rev-parse --show-toplevel 2> /dev/null) || [ -z "$ROOT" ]; then
       echo "trace.sh: not in a git repository; give <specs> <tests>" >&2
       exit 2
     fi
     SPECS=$ROOT/docs/specs
     TESTS=$ROOT/scripts/tests ;;
  2) case $1 in --documents|--not-documents) usage >&2 ;; esac
     case $2 in --documents|--not-documents) usage >&2 ;; esac
     SPECS=$1
     TESTS=$2 ;;
  *) usage >&2 ;;
esac

for d in "$SPECS" "$TESTS"; do
  if [ ! -d "$d" ]; then
    echo "trace.sh: not a folder: $d" >&2
    exit 2
  fi
  # A folder that cannot be listed or entered would read as one with no
  # spec or test files.
  if [ ! -r "$d" ] || ! (CDPATH= cd -P -- "$d") 2> /dev/null; then
    echo "trace.sh: cannot read: $d" >&2
    exit 2
  fi
done

TESTS_PHYS=$(CDPATH= cd -P -- "$TESTS" && pwd -P)
# A folder is compared by identity (test -ef), not by its spelling, so a path
# in another letter case on a case-insensitive filesystem is caught too.
while IFS= read -r p; do
  if [ -n "$p" ] && [ "$p" -ef "$TESTS_PHYS" ]; then
    echo "trace.sh: already running the tests in $p" >&2
    exit 2
  fi
done <<EOF
${TRACE_RUNNING:-}
EOF
RUNNING=${TRACE_RUNNING:+$TRACE_RUNNING
}$TESTS_PHYS

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
trap 'exit 130' INT TERM
# Side by side, a hangup stops the run too, also before a test file runs.
[ "$JOBS" = 1 ] || trap 'exit 130' HUP
: > "$WORK/records"
BAD=0

# lib.sh turned globbing off; the two loops below need it.
set +f

# Records, in file and heading order: "S<TAB>ID<TAB>file:line" per scenario
# heading; "V<TAB>file:line<TAB>text" for the first non-empty Verified by
# paragraph under the heading at file:line (its lines joined with one space);
# "M<TAB>file:line<TAB>text" per heading whose text starts with "scenario" in
# any case, not followed by a lowercase letter, unless it starts exactly
# "#### Scenario <ID>:" or with the word "scenarios" in any case, followed by
# a non-letter or the end; "U<TAB>file:line"
# per code block still open at the end of its file. Fences and headings may be
# indented up to three spaces, as in Markdown. A fence closes only on the
# same character, at least as many times; a backtick run with a backtick
# after it is inline code, not a fence. A heading is #s and a space. A
# paragraph ends at a blank line, a heading, a fence, another Verified by
# line or the end of the file.
# The files are taken in byte order, not in the glob order of the locale,
# with the system's sort (command -p), not one that comes first on PATH such
# as Windows' sort.exe; where the system path has no sort, as on NixOS, the
# sort on PATH.
if (command -p sort < /dev/null) > /dev/null 2>&1; then
  csort() { LC_ALL=C command -p sort "$@"; }
else
  csort() { LC_ALL=C sort "$@"; }
fi
for f in "$SPECS"/*/spec.md; do
  [ -e "$f" ] || continue
  case $f in */_template/spec.md) continue ;; esac
  printf '%s\n' "$f"
done | csort > "$WORK/speclist"
while IFS= read -r f; do
  LC_ALL=C awk '
    function flush() {
      if (para && ptext != "" && !(pcur in seen)) {
        seen[pcur] = 1
        print "V\t" pcur "\t" ptext
      }
      para = 0
      ptext = ""
    }
    function add(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      if (s == "") return
      ptext = (ptext == "") ? s : ptext " " s
    }
    { sub(/\r$/, "")
      match($0, /^ */)
      l = (RLENGTH <= 3) ? substr($0, RLENGTH + 1) : "" }
    fence {
      if (l ~ /^(```|~~~)/) {
        c = substr(l, 1, 1)
        n = 0
        while (substr(l, n + 1, 1) == c) n++
        rest = substr(l, n + 1)
        if (c == fc && n >= fl && rest ~ /^[ \t]*$/) fence = 0
      }
      next
    }
    l ~ /^(```|~~~)/ {
      c = substr(l, 1, 1)
      n = 0
      while (substr(l, n + 1, 1) == c) n++
      rest = substr(l, n + 1)
      if (!(c == "`" && index(rest, "`") > 0)) {
        flush()
        fence = 1; fc = c; fl = n; at = FILENAME ":" FNR
        next
      }
    }
    l ~ /^#+([ \t]|$)/ {
      flush()
      cur = ""
      h = l
      sub(/^#+[ \t]*/, "", h)
      if (match(l, /^#### Scenario [A-Z]+-[0-9]+\.[0-9]+:/)) {
        cur = FILENAME ":" FNR
        print "S\t" substr(l, 15, RLENGTH - 15) "\t" cur
      } else if (tolower(substr(h, 1, 8)) == "scenario" && substr(h, 9, 1) !~ /[a-z]/ && tolower(h) !~ /^scenarios([^a-z]|$)/) {
        print "M\t" FILENAME ":" FNR "\t" l
      }
      next
    }
    para && index($0, "**Verified by:**") == 1 { flush() }
    para {
      if ($0 ~ /^[ \t]*$/) flush()
      else add($0)
      next
    }
    cur != "" && index($0, "**Verified by:**") == 1 {
      para = 1; pcur = cur
      add(substr($0, 17))
    }
    END { flush(); if (fence) print "U\t" at }
  ' "$f" >> "$WORK/records"
done < "$WORK/speclist"

# Check records "R<TAB>file<TAB>exit<TAB>ok|FAIL<TAB>ID", one per check line.
# Test files are listed in byte order; each sees the tests folders being run, its
# own included, in TRACE_RUNNING.
for f in "$TESTS"/*_test.sh; do
  [ -e "$f" ] || continue
  if [ "$PART" != all ]; then
    # A file that cannot be read stays in the run, where it fails.
    kind=$(awk '
      { sub(/\r$/, "") }
      $0 == "# trace: reads documents" { marked = 1; exit }
      END { print marked ? "documents" : "not-documents" }
    ' < "$f") || kind=$PART
    [ "$kind" = "$PART" ] || continue
  fi
  printf '%s\n' "$f"
done | csort > "$WORK/testlist"
# BSD wc pads its number with spaces; the arithmetic drops them.
n=$(($(wc -l < "$WORK/testlist")))

# started <i> <file>: say that the file starts, and note the time.
started() {
  progress="trace.sh: [$1/$n] $(basename "$2")"
  printf '%s started\n' "$progress" >&2
  t0=$(date +%s)
}

# finished: say that the file of the last started has finished.
finished() {
  secs=$(($(date +%s) - t0))
  # The clock can step back during a run.
  [ "$secs" -ge 0 ] || secs=0
  printf '%s finished in %s s\n' "$progress" "$secs" >&2
}

# result <file> <exit status, or empty> <its output> <its errors>: the message
# about a file that failed, and the check records. No exit status is a failure.
result() {
  base=$(basename "$1")
  if [ "$2" != 0 ]; then
    BAD=1
    if [ -n "$2" ]; then
      echo "trace.sh: $base exited $2" >&2
    else
      echo "trace.sh: $base gave no result" >&2
    fi
    tail -n 5 "$4" | sed 's/^/  /' >&2
  elif grep -q '^FAIL' "$3"; then
    BAD=1
    echo "trace.sh: $base printed a FAIL line but exited 0" >&2
  fi
  awk -v base="$base" -v st="${2:-1}" '
    { sub(/\r$/, "") }
    /^ok +[A-Z]+-[0-9]+\.[0-9]+:/ {
      match($0, /[A-Z]+-[0-9]+\.[0-9]+:/)
      print "R\t" base "\t" st "\tok\t" substr($0, RSTART, RLENGTH - 1)
    }
    /^FAIL +[A-Z]+-[0-9]+\.[0-9]+:/ {
      match($0, /[A-Z]+-[0-9]+\.[0-9]+:/)
      print "R\t" base "\t" st "\tFAIL\t" substr($0, RSTART, RLENGTH - 1)
    }
  ' "$3" >> "$WORK/records"
}

# claim <i>: take the file, which only one worker can. The shell creates the
# claim itself and fails if it exists (set -C); mkdir is not safe for this
# everywhere (scripts/README.md, Portability traps).
claim() {
  [ ! -e "$WORK/$1.claim" ] || return 1
  (set -C; : > "$WORK/$1.claim") 2> /dev/null
}

# worker <number>: run the next file that no worker has taken, until none is
# left, $WORK/go is gone or the main process is. A main process that was killed
# outright removes nothing, so the worker also asks for it ($$ is its ID here
# too). The worker has no trap for TERM, so that ends it at once.
# The sh of the test file first writes its process ID, then looks for
# $WORK/go, and becomes the test file: so stop either finds the ID, or the file
# does not run. An ID from $! would not do: until that process is a new sh, it
# has the traps of this script, and a TERM is lost.
worker() {
  # Ctrl+C reaches every process of the run, and so does closing the terminal.
  # bash does not let a background command ignore Ctrl+C where the script has a
  # trap for it. The test file would then get that signal, and from stop a TERM
  # too, which can cut short what it cleans up.
  trap '' HUP INT
  while IFS=: read -r size i f; do
    [ -e "$WORK/go" ] || break
    kill -0 $$ 2> /dev/null || break
    claim "$i" || continue
    started "$i" "$f"
    st=0
    # The outer redirection hides what the shell says about a file that stop ended.
    { TRACE_RUNNING=$RUNNING sh -c 'echo $$ > "$1/$2.pid"; [ -e "$1/go" ] || exit 1; exec sh "$3"' \
      sh "$WORK" "$i" "$f" > "$WORK/$i.out" 2> "$WORK/$i.err" < /dev/null || st=$?
    } 2> /dev/null
    echo "$st" > "$WORK/$i.st"
    finished
  done < "$WORK/queue"
  : > "$WORK/$1.ended"
}

# to_stop <worked | orphaned> <"i:ID i:ID ...">: of these test files, and of every
# process below them, the process IDs, a parent before what it started.
#   worked    the files that a worker runs. Without a ps that knows -ef, all of them.
#   orphaned  the files whose worker is gone. Their ID can be another process by now, so
#             only those whose line in ps has the path of the file, as it was started.
#             ps can show a letter that is not ASCII as "?", so the paths are compared
#             without such letters, and cuts its lines at COLUMNS, so that is unset.
to_stop() {
  (unset COLUMNS; ps -ef 2> /dev/null) | LC_ALL=C awk -v mode="$1" -v files="$2" -v workers="$WORKERS" '
    function plain(s) { gsub(/[^ -~]|[?]/, "", s); return s }
    FNR == NR { path[FNR] = plain($0); next }
    FNR == 1 { known = ($2 == "PID" && $3 == "PPID"); cpu = ($4 == "C") }
    # The user name comes first. It can hold a space, and can be or end in a number.
    # So the two IDs are the numbers with the right columns after them: C, STIME, TTY
    # and TIME, or where there is no C the TTY.
    FNR > 1 && known {
      for (c = 2; c < NF; c++)
        if ($c ~ /^[0-9]+$/ && $(c + 1) ~ /^[0-9]+$/ &&
            (cpu ? $(c + 4) !~ /^[0-9]+$/ && $(c + 5) ~ /:/ : $(c + 2) !~ /^[0-9]+$/)) {
          parent[$c] = $(c + 1)
          below[$(c + 1)] = below[$(c + 1)] " " $c
          row[$c] = plain($0)
          break
        }
    }
    END {
      k = split(workers, list)
      for (j = 1; j <= k; j++) worker[list[j]] = 1
      n = top = split(files, todo)
      for (i = 1; i <= top; i++) {
        split(todo[i], part, ":")
        todo[i] = part[2]
        file[i] = path[part[1]]
      }
      for (i = 1; i <= n; i++) {
        if (i <= top) {
          own = (parent[todo[i]] in worker)
          if (mode == "worked" && known && !own) continue
          if (mode == "orphaned" && (own || !index(row[todo[i]], " " file[i]))) continue
        }
        if (seen[todo[i]]++) continue
        print todo[i]
        k = split(below[todo[i]], list)
        for (j = 1; j <= k; j++) todo[++n] = list[j]
      }
    }
  ' "$WORK/testlist" -
}

# unfinished: set left to "i:ID" of each test file that started and has no status.
unfinished() {
  left=""
  i=0
  while [ "$i" -lt "$n" ]; do
    i=$((i + 1))
    if [ -s "$WORK/$i.pid" ] && [ ! -e "$WORK/$i.st" ]; then
      read -r pid < "$WORK/$i.pid" || continue
      left="$left $i:$pid"
    fi
  done
}

# lives <ID>: the process still runs. One that has ended stays a zombie ("Z") when
# nothing collects it, as in a container. A ps without -o says nothing about that.
lives() {
  kill -0 "$1" 2> /dev/null || return 1
  case $(ps -o stat= -p "$1" 2> /dev/null) in
    Z*) return 1 ;;
  esac
}

# end_left <worked | orphaned>: send a TERM to these files of left and to what runs below
# them, wait at most 10 seconds for all of left to end, and name each one that still runs
# then, also one that got no TERM. After "worked" the orphaned ones get theirs halfway: a
# signal to the whole process group, as timeout sends it, ends the worker and has reached
# its file already, which then cleans up.
end_left() {
  # Git Bash loses a signal to a process that is just becoming another one (exec).
  sleep 1
  unfinished
  pids=$(to_stop "$1" "$left") || :
  [ -z "$pids" ] || kill -TERM $pids 2> /dev/null || :
  tries=0
  while :; do
    running=$left
    left=""
    for f in $running; do
      if [ ! -e "$WORK/${f%:*}.st" ] && lives "${f#*:}"; then
        left="$left $f"
      fi
    done
    [ -n "$left" ] && [ "$tries" -lt 10 ] || break
    tries=$((tries + 1))
    if [ "$tries" -eq 5 ] && [ "$1" = worked ]; then
      pids=$(to_stop orphaned "$left") || :
      [ -z "$pids" ] || kill -TERM $pids 2> /dev/null || :
    fi
    sleep 1
  done
  for f in $left; do
    echo "trace.sh: $(basename "$(sed -n "${f%:*}p" "$WORK/testlist")") still runs" >&2
  done
}

# stop: end the test files that run, then the workers, and exit. A sh with a trap
# acts on a TERM only when the command it waits for ends, so what runs below a
# test file gets a TERM too, just after the file: the other way round the file
# could go on with its next command. Each gets one TERM: a file that a worker runs at
# once, one whose worker is gone about 5 seconds later (end_left). What starts after ps
# was read gets none, because the file may be cleaning up by then; a cleanup that was
# already under way can be cut short, also by that later TERM when it takes longer.
stop() {
  trap '' HUP INT TERM
  rm -f "$WORK/go"
  # The workers still live, so that a file that has ended is gone at once.
  end_left worked
  # What has ended is left out: its process ID may be another process by now.
  w=0
  for pid in $WORKERS; do
    w=$((w + 1))
    [ -e "$WORK/$w.ended" ] || kill -TERM "$pid" 2> /dev/null || :
  done
  wait 2> /dev/null || :
  exit 130
}

if [ "$JOBS" = 1 ]; then
  i=0
  while IFS= read -r f; do
    i=$((i + 1))
    started "$i" "$f"
    st=0
    TRACE_RUNNING=$RUNNING sh "$f" > "$WORK/out" 2> "$WORK/err" < /dev/null || st=$?
    finished
    result "$f" "$st" "$WORK/out" "$WORK/err"
  done < "$WORK/testlist"
else
  # The queue, "size:i:file" per line: the largest file first, because a long
  # test that starts last makes the whole run wait. Each file gets empty output
  # files, also for when no worker lives to start it.
  i=0
  while IFS= read -r f; do
    i=$((i + 1))
    : > "$WORK/$i.out"
    : > "$WORK/$i.err"
    size=$({ wc -c < "$f"; } 2> /dev/null) || size=0
    printf '%s:%s:%s\n' "$((size))" "$i" "$f"
  done < "$WORK/testlist" | csort -t : -k 1,1nr -k 2,2n > "$WORK/queue"

  # No more workers than files. The number can be too long for the arithmetic.
  if [ "${#JOBS}" -gt "${#n}" ] || [ "$JOBS" -gt "$n" ]; then
    JOBS=$n
  fi
  : > "$WORK/go"
  # A signal while they start is noted, and handled when all are known.
  WORKERS=""
  stopped=""
  trap 'stopped=1' HUP INT TERM
  w=0
  while [ "$w" -lt "$JOBS" ]; do
    w=$((w + 1))
    worker "$w" &
    WORKERS="$WORKERS $!"
  done
  trap stop HUP INT TERM
  [ -z "$stopped" ] || stop
  for pid in $WORKERS; do
    wait "$pid" || :
  done
  # A file whose worker was killed can still run. A signal now must not cut this short,
  # nor reach the IDs of the workers, which are gone: it is noted, and handled after.
  trap 'stopped=1' HUP INT TERM
  WORKERS=""
  unfinished
  [ -z "$left" ] || (trap '' HUP INT TERM; end_left orphaned) || :
  trap 'exit 130' HUP INT TERM
  [ -z "$stopped" ] || exit 130

  i=0
  while IFS= read -r f; do
    i=$((i + 1))
    st=""
    [ ! -e "$WORK/$i.st" ] || read -r st < "$WORK/$i.st" || st=""
    result "$f" "$st" "$WORK/$i.out" "$WORK/$i.err"
  done < "$WORK/testlist"
fi

# Combine: order and text from the S and V records, checks from the R records.
awk -F'\t' -v part="$PART" '
  $1 == "S" { n++; ids[n] = $2; locs[n] = $3; next }
  $1 == "V" { vb[$2] = substr($0, length($2) + 4); has[$2] = 1; next }
  $1 == "R" {
    bad = ($4 == "FAIL" || $3 != 0)
    if (bad && !($5 in failing)) failing[$5] = $2
    if (!bad && !($5 in tested)) tested[$5] = $2
  }
  END {
    for (i = 1; i <= n; i++) {
      id = ids[i]
      if (id in failing)     { s = "failing";  src = failing[id] }
      else if (id in tested) { s = "tested";   src = tested[id] }
      else if (locs[i] in has) {
        t = vb[locs[i]]
        if (tolower(t) ~ /^not yet([ \t:]|$)/) {
          s = "not-yet"
          src = substr(t, 8)
          sub(/^[ \t]*:?/, "", src)
          sub(/^[ \t]+/, "", src)
          sub(/[ \t]+$/, "", src)
          if (src == "") src = "-"
        } else if (t ~ /\[[^]]+\]\([^)]+\)/) { s = "evidence"; src = t }
        else { s = "uncovered"; src = "-" }
      } else { s = "uncovered"; src = "-" }
      if (s == "uncovered" && part != "all") s = "not-run"
      print id " " s " " src
    }
  }
' "$WORK/records" > "$WORK/lines"

cat "$WORK/lines"
TAB=$(printf '\t')
while IFS=$TAB read -r kind loc text; do
  case $kind in
    M) echo "trace.sh: $loc: not a scenario heading: $text" >&2 ;;
    U) echo "trace.sh: $loc: code block not closed" >&2 ;;
    *) continue ;;
  esac
  BAD=1
done < "$WORK/records"
awk -F'\t' '
  $1 == "S" {
    if ($2 in at) print "trace.sh: " $3 ": duplicate scenario ID " $2 ", first at " at[$2]
    else at[$2] = $3
  }
' "$WORK/records" > "$WORK/dups"
if [ -s "$WORK/dups" ]; then
  cat "$WORK/dups" >&2
  BAD=1
fi
if grep -Eq '^[^ ]+ (uncovered|failing) ' "$WORK/lines"; then
  BAD=1
fi
exit "$BAD"
