#!/usr/bin/env sh
# Say whether the files of a change qualify for the short path: every one is a
# document that defines no behaviour. CI, record.sh, merge-check.sh and the stage
# skills all ask this script. Only reads.
#
#   short-path.sh diff <base> <head>   judge the files that differ between two commits
#   short-path.sh names                judge the names on standard input, one per line
#   short-path.sh list                 print the tracked files that qualify
#
# "diff" and "names" print one line. Both names of a renamed file count:
#   short: <n> documents      each of the n names qualifies
#   full: <file>: <why>       the first that does not, and why
#   full: no file changed
#   full: a line without a name
# "list" prints one file per line, from the top folder of the repository, and
# nothing when none qualifies.
#
# Only README.md in the top folder and the .md files under the top folder docs can
# qualify, both spelled so. Of those, the folders and names that scripts/README.md
# lists are left out, and so is a link, an executable file and a name git or gh had to
# escape. "names" cannot see a link or an executable file.
#
# Exit 0: short, or the list is printed. Exit 1: full. Exit 2: usage error.
# Exit 3: a read failed; nothing is printed and the last line on standard error
# says which. Every status but 0 means the full path.

# No set -e: every exit here is explicit, so a stray failure can never surface
# as exit 1 and be read as an answer.
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "short-path.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

# Bytes, not characters: the ranges below mean ASCII.
LC_ALL=C
export LC_ALL

NL='
'

# --- The rules --------------------------------------------------------------

# Input, by the variable "from":
#   names  a name per line
#   diff   the lines of "git diff --raw --no-renames"
#   list   the lines of "git ls-files --stage"
# All input is read, also after the first file that does not qualify, so that the
# command that writes it is never cut off.
#
# The exit status is the verdict. None is one that a failing awk gives, or one
# that did nothing:
#   10 the answer is on stdout: "short:", or the list
#   11 the answer is on stdout: "full:"
#   12 a line of git is not as expected
RULES='
function fill(list, into,   words, k) {
  for (k = split(list, words, " "); k > 0; k--) into[words[k]]
}

# The one rule for a file: why it does not qualify, "" when it does. The modes are
# "" where they are not known, and 000000 on the side where the file is not there.
function why(name, before, after,   n, i, part, path, lower, mode) {
  if (name ~ /["\\\001-\037\177]/) return "an escaped name"
  # git and gh never give one; a folder of the lists would be missed in it.
  if (name ~ /^\/|\/\/|^[A-Za-z]:/) return "not a name from the top folder"
  if (substr(name, length(name) - 2) != ".md") return "not an .md file"

  n = split(name, part, "/")
  path = ""
  for (i = 1; i < n; i++) {
    path = path part[i]
    lower = tolower(part[i])
    if (lower in folder || lower ~ /^\./ || tolower(path) in top_folder) return "under " path "/"
    path = path "/"
  }
  lower = tolower(part[n])
  if (lower in file || lower ~ /^\./ || tolower(name) in top_file) return "left out by name"
  # The rule is this line; the lists above only take away from it. So a file that
  # instructs an agent or a tool elsewhere needs no entry.
  if (name != "README.md" && name !~ /^docs\//) return "not README.md or under docs/"

  mode = is_document(before) ? after : before
  if (is_document(mode)) return ""
  if (mode == "120000") return "a link"
  if (mode == "100755") return "an executable file"
  return "not a regular file"
}
function is_document(mode) { return mode == "" || mode == "000000" || mode == "100644" }

function judge(name, before, after,   reason) {
  count++
  if (name == "") reason = "a line without a name"
  else {
    reason = why(name, before, after)
    if (reason != "") {
      gsub(/[\001-\037\177]/, "?", name)
      reason = name ": " reason
    }
  }
  if (from == "list") {
    # A file with a merge conflict has a line per side.
    if (reason == "" && name != last) print name
    last = name
  } else if (full == "") full = reason
}

BEGIN {
  # In lower case. scripts/README.md gives the same list; change both.
  fill("skills agents commands prompts templates vendor test tests fixtures", folder)
  fill("claude.md claude.local.md agents.md agents.override.md gemini.md skill.md", file)
  fill("docs/specs docs/adr docs/changes docs/architecture", top_folder)
  fill("docs/lifecycle.md docs/risk-assessment.md docs/documentation-model.md docs/releasing.md", top_file)
}

# gh can end its lines with a CR on Windows. Git escapes one in a name.
from == "names" { sub(/\r$/, ""); judge($0, "", ""); next }

{ tab = index($0, "\t"); name = substr($0, tab + 1) }
from == "diff" && /^:[0-7]+ [0-7]+ [0-9a-f]+ [0-9a-f]+ [A-Z][0-9]*\t./ {
  judge(name, substr($1, 2), $2)
  next
}
from == "list" && /^[0-7]+ [0-9a-f]+ [0-3]\t./ { judge(name, $1, $1); next }
{ broken = 1 }

END {
  if (broken) exit 12
  if (from == "list") exit 10
  if (!count) full = "no file changed"
  if (full != "") { print "full: " full; exit 11 }
  print "short: " count " documents"
  exit 10
}
'

# --- Helpers ----------------------------------------------------------------

fail() {
  printf '%s: %s\n' "$PROG" "$1" >&2
  exit 3
}

in_repository() {
  git rev-parse --git-dir > /dev/null || fail "not in a git repository"
}

# commit <argument>: set SHA to the commit it names. Git never sees an argument that
# looks like an option, and only an ID counts as an answer.
commit() {
  SHA=""
  case $1 in
    ''|-*) ;;
    *) SHA=$(git rev-parse --verify --quiet "$1^{commit}") || SHA="" ;;
  esac
  case $SHA in
    ''|*[!0-9a-f]*) fail "could not read the commit '$1'" ;;
  esac
}

# answer <status of awk> <its output> <what was read>: print it and end.
answer() {
  case $1 in
    10) _rc=0 ;;
    11) _rc=1 ;;
    12) fail "could not read $3" ;;
    *) fail "the rules did not run" ;;
  esac
  [ -z "$2" ] || printf '%s\n' "$2" || fail "could not write the answer"
  exit "$_rc"
}

# judge_rows <from> <rows> <what was read>: ROWS can be too long for an argument of
# awk, so they only go through a pipe.
judge_rows() {
  OUT=$(printf '%s' "${2:+$2$NL}" | awk -v from="$1" "$RULES")
  answer $? "$OUT" "$3"
}

# --- The commands -----------------------------------------------------------

case "$#:${1:-}" in
  3:diff)
    in_repository
    commit "$2"
    BASE=$SHA
    commit "$3"
    # The options undo what the configuration of a user or .gitmodules can hide: a
    # name written with escapes, the old name of a renamed file, a submodule, and
    # every file outside the current folder.
    ROWS=$(git -c core.quotePath=false diff --raw --no-abbrev --no-renames \
      --ignore-submodules=none --no-relative "$BASE" "$SHA" --) || fail "could not read the diff"
    judge_rows diff "$ROWS" "the diff" ;;
  1:names)
    OUT=$(awk -v from=names "$RULES")
    answer $? "$OUT" "the names" ;;
  1:list)
    in_repository
    # ":/" is the top folder, also from a folder below it.
    ROWS=$(git -c core.quotePath=false ls-files --stage --full-name -- :/) ||
      fail "could not read the tracked files"
    judge_rows list "$ROWS" "the tracked files" ;;
  *) usage >&2 ;;
esac
