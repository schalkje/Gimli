#!/usr/bin/env sh
# Decide whether the record of a rewritten rule is needed and there: Build owes
# it when Review returned the change for a gap in an earlier fix. A line
# "No rule rewritten:" for each marked line says why there is none to give.
#
#   gap-record.sh <issue> [<deviation file>]   print "not needed: ...",
#                                              "found: ..." or "missing: ..." lines
#
# Exit 0: nothing is missing. Exit 1: a line is missing. Exit 2: usage error.
# Exit 3: a read failed.
# It reads the records with comments.sh and never calls gh itself.
# See scripts/README.md and skills/build/SKILL.md, section 5.

# No set -e: every exit here is explicit, so a stray failure can never
# surface as exit 1 and be read as "missing".
set -u

DIR=$(dirname "$0")
LIB="$DIR/lib.sh"
[ -r "$LIB" ] || { echo "gap-record.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

# Bytes, not characters: the ranges below mean ASCII.
LC_ALL=C
export LC_ALL

# cannot_read <what>: exit 3.
cannot_read() {
  printf '%s: could not read %s\n' "$PROG" "$1" >&2
  exit 3
}

[ $# -eq 1 ] || [ $# -eq 2 ] || usage >&2
require_number "$1"
ISSUE=$1
# The file goes to awk in the environment: -v would read its backslashes.
GAP_FILE=""
if [ $# -eq 2 ]; then
  { [ -f "$2" ] && [ -r "$2" ]; } || cannot_read "$2"
  GAP_FILE=$2
fi
GAP_MARKS=""
export GAP_FILE GAP_MARKS

# A return with one of these first on the line with the gap asks nothing of Build.
SETTLED='Dismissed in Review:|Accepted in Review:|Open in Review:|Fixed in Review:'

# Input: the rows of one comments.sh read. The exit status is the verdict, and
# none is one that a failing awk gives:
#   9 a record is needed (since on stdout, then the marked lines), or both lines
#     are there
#  10 none is needed, or a line is missing (named on stdout)
#  13 each marked line has a line that says why no rule was rewritten
#  11 the read was not whole   12 the file could not be read
RULES='
# The value of a string field as it stands there, without its quotes; sets ok.
function field(json, key,   at) {
  ok = 0
  at = index(json, "\"" key "\":\"")
  if (!at) return ""
  json = substr(json, at + length(key) + 3)
  if (!match(json, /^"([^"\\]|\\.)*"/)) return ""
  ok = 1
  return substr(json, 2, RLENGTH - 2)
}

# The lines of a JSON string. An escaped backslash first: the n after it is no
# line end. JSON never holds the byte that stands in for it.
function lines_of(s, into) {
  gsub(/\\\\/, "\001", s)
  gsub(/\\r\\n/, "\n", s)
  gsub(/\\[nr]/, "\n", s)
  gsub(/\\t/, "\t", s)
  gsub(/\\"/, "\"", s)
  gsub(/\001/, "\\", s)
  return split(s, into, "\n")
}

# A line as it is compared.
function norm(s) {
  gsub(/[*`]/, "", s)
  sub(/^[ \t\r\f\v]+/, "", s)
  sub(/^([-+]|[0-9]+[.)])[ \t\r\f\v]+/, "", s)
  sub(/^[ \t\r\f\v]+/, "", s)
  sub(/[ \t\r\f\v]+$/, "", s)
  return s
}

# The mark: the word gap or gaps, later fix or fixes, later a commit. Whole
# words, so that "prefix" and "fixture" are not "fix". A commit is 7 to 40
# hexadecimal characters, counted here as old mawk has no {7,40}.
function has_mark(s,   i, n, word, seen) {
  n = split(tolower(s), word, /[^a-z0-9]+/)
  for (i = 1; i <= n; i++) {
    if (seen == 0) {
      if (word[i] == "gap" || word[i] == "gaps") seen = 1
    } else if (seen == 1) {
      if (word[i] == "fix" || word[i] == "fixes") seen = 2
    } else if (word[i] ~ /^[0-9a-f]+$/ && length(word[i]) >= 7 && length(word[i]) <= 40)
      return 1
  }
  return 0
}

function has_gap(s,   i, k, words) {
  s = norm(s)
  if (!has_mark(s)) return 0
  k = split(SETTLED, words, "|")
  for (i = 1; i <= k; i++) if (index(s, words[i]) == 1) return 0
  return 1
}

function is_rule(s, words) {
  if (index(s, words) != 1) return 0
  s = substr(s, length(words) + 1)
  sub(/^[ \t\r\f\v]+/, "", s)
  # Not the words of the skill as they stand.
  if (index(s, "<why it is safe>") == 1 || index(s, "<each exception and where it occurs>") == 1) return 0
  return s ~ /[A-Za-z0-9]/
}

function is_cases(s) {
  if (index(s, "Cases tried:") != 1) return 0
  s = substr(s, 13)
  sub(/^[ \t\r\f\v]+/, "", s)
  return s ~ /^0*[1-9][0-9]*([^A-Za-z0-9]|$)/ # a number above 0
}

# A line "No rule rewritten:" that repeats a whole marked line clears that line,
# and no other: one dropped finding must not hide another.
function clear(s,   i, c) {
  if (index(s, "No rule rewritten:") != 1) return
  s = norm(substr(s, 19))
  for (i in mark) {
    c = substr(s, length(i) + 1, 1)
    if (index(s, i) == 1 && c !~ /[A-Za-z0-9]/) delete mark[i]
  }
}

function look(s) {
  s = norm(s)
  clear(s)
  if (is_rule(s, "Safe rule without exceptions:") || is_rule(s, "Rule with exceptions:")) rule = 1
  if (is_cases(s)) cases = 1
}

BEGIN {
  n = split(ENVIRON["GAP_MARKS"], line, "\n")
  for (i = 1; i <= n; i++) if (line[i] != "") mark[line[i]] = 1
}

# gh and awk can end their lines with a CR on Windows.
{ sub(/\r$/, ""); last = $0 }

index($0, "record {") == 1 {
  created = field($0, "created")
  if (!ok) broken = 1
  body = field($0, "body")
  if (!ok) broken = 1
  n = lines_of(body, line)
  if (mode == "moves") {
    first = line[1]
    sub(/[ \t\r]+$/, "", first)
    # stage.sh names every stage label there was before the arrow.
    old = first
    if (!sub(/^Stage: /, "", old)) next
    if (sub(/ → test$/, "", old)) {
      if (index(" " old " ", " build ")) { gap = ""; split("", mark) } # cleared
    } else if (sub(/ → build$/, "", old) && index(" " old " ", " review ")) {
      for (i = 2; i <= n; i++) if (has_gap(line[i])) { gap = created; mark[norm(line[i])] = 1 }
    }
  } else if (created > since) {
    for (i = 1; i <= n; i++) look(line[i])
  }
}

END {
  if (broken || last != "complete") exit 11
  if (mode == "moves") {
    if (gap == "") exit 10
    print gap
    for (i in mark) print i
    exit 9
  }
  file = ENVIRON["GAP_FILE"]
  if (file != "") {
    while ((got = (getline text < file)) > 0) {
      if (!seen++) sub(/^\357\273\277/, "", text)
      n = split(text, part, "\r")
      for (i = 1; i <= n; i++) look(part[i])
    }
    if (got < 0) exit 12
  }
  left = 0
  for (i in mark) left++
  if (left == 0) exit 13
  if (rule && cases) exit 9
  if (!rule) print "missing: a line \"Safe rule without exceptions: <why it is safe>.\" or \"Rule with exceptions: <each exception and where it occurs>.\""
  if (!cases) print "missing: a line \"Cases tried: <number>. <what they changed, or that all were right>.\""
  exit 10
}
'

# records <mode> <first line> [since]: read these records and run the
# rules over them. Sets OUT and VERDICT (9, 10 or 13). The rows can be too long for an
# argument, so they only go through a pipe.
records() {
  _what="the \"$2\" records of #$ISSUE"
  _rows=$(sh "$DIR/comments.sh" all "$ISSUE" "$2") || cannot_read "$_what"
  OUT=$(printf '%s\n' "$_rows" |
    awk -v mode="$1" -v since="${3-}" -v SETTLED="$SETTLED" "$RULES")
  VERDICT=$?
  case $VERDICT in
    9|10|13) ;;
    11) cannot_read "$_what" ;;
    12) cannot_read "$GAP_FILE" ;;
    *) echo "$PROG: the rules did not run" >&2; exit 3 ;;
  esac
}

records moves "Stage:"
if [ "$VERDICT" -eq 10 ]; then
  echo "not needed: no return from Review with a gap since the last move to Test"
  exit 0
fi

# The marked lines go the way of the file name, for their backslashes.
NL='
'
SINCE=${OUT%%"$NL"*}
GAP_MARKS=${OUT#*"$NL"}
records lines "## Build: deviation" "$SINCE"
if [ "$VERDICT" -eq 13 ]; then
  echo "found: why no rule was rewritten"
  exit 0
fi
if [ "$VERDICT" -eq 9 ]; then
  echo "found: the record of the rewritten rule"
  exit 0
fi
printf '%s\n' "$OUT"
exit 1
