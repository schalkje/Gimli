#!/usr/bin/env sh
# Turn a green CI run into the records of Test and Evidence.
#
#   record.sh test <issue> <pr> <folder>   post the "## Test" comment
#   record.sh body <issue> <pr> <folder>   fill the pull request body
#
# Run it in the change's worktree. The folder, outside the repository, holds what
# the caller judged. For test:
#   commands      one line per command under "## Testing" in CLAUDE.md:
#                 <command> | <the check that runs it> | <text of its output>
#   criteria.md   one line "- AC<n>: <check and result>" per criterion
#   notes.md      optional: more for the comment, such as a manual check
#   scenarios     optional: IDs of scenarios to show besides the changed ones
# It adds the head commit, the run links, the checks and the lines of trace.sh,
# prints the URL of the comment and writes test-output.md in the folder. For body,
# one file per section: summary.md, evidence.md, documentation.md, test-output.md,
# limitations.md and deviations.md. The Risk assessment section is left alone.
#
# Only for a pull request whose every check but "review" passed or was skipped, at
# least one passed, on the head commit checked out here. Everything is checked
# before the first write.
# Exit 0: written. Exit 1: refused, nothing written; the last line on standard
# error says why. Exit 2: usage error. Exit 3: gh or git failed; for body,
# standard output then names each section that was written.
# See scripts/README.md; the test is scripts/tests/record_test.sh.

# No set -e: every exit is explicit, so each status keeps its meaning.
set -u

DIR=$(dirname "$0")
[ -r "$DIR/lib.sh" ] || { echo "record.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$DIR/lib.sh"

refuse() { echo "$PROG: $1; nothing written" >&2; exit 1; }
broken() { echo "$PROG: $1" >&2; exit 3; }

[ $# -eq 4 ] || usage >&2
COMMAND=$1
ISSUE=$2
PR=$3
IN=$4
case $COMMAND in test|body) ;; *) usage >&2 ;; esac
require_number "$ISSUE"
require_number "$PR"
[ "$ISSUE" -ne "$PR" ] || { echo "$PROG: issue and pull request are both #$PR" >&2; exit 2; }
[ -d "$IN" ] || refuse "there is no folder $IN"

W=$(mktemp -d) || exit 3
trap 'rm -rf "$W"' EXIT
trap 'exit 3' HUP INT TERM

# need <file>: it is in the folder and holds text that may go to GitHub.
need() {
  [ -f "$IN/$1" ] || refuse "the file $1 is missing"
  grep -q '[^[:space:]]' "$IN/$1" || refuse "the file $1 is empty"
  clean "$1"
}
clean() {
  _at='@'
  ! grep -qi "${_at}claude" "$IN/$1" ||
    refuse "the file $1 contains the at-sign followed by claude, which starts the claude.yml workflow"
}

# head_is <sha>: that is still the pull request's head commit.
head_is() {
  _now=$(gh pr view "$PR" --json headRefOid --jq .headRefOid | tr -d '\r') || _now=""
  [ -n "$_now" ] || broken "could not read the head of #$PR"
  [ "$_now" = "$1" ] || refuse "the head of #$PR is $_now, not $1"
}

# --- What both commands ask ---------------------------------------------------

HEAD=$(git rev-parse HEAD 2>/dev/null) || broken "not in a git repository"
head_is "$HEAD"

# One row "<bucket> TAB <link> TAB <name>" per check but the AI review. gh exits
# with a status about the results, so "end" says that the answer is whole.
gh pr checks "$PR" --json name,bucket,link \
  --jq '(.[] | select(.name != "review") | [.bucket, .link, .name] | @tsv), "end"' \
  2> "$W/said" | tr -d '\r' > "$W/rows"
if ! grep -qx end "$W/rows"; then
  ! grep -q "no checks reported" "$W/said" || refuse "#$PR has no check"
  cat "$W/said" >&2
  broken "could not read the checks of #$PR"
fi
sed '$d' "$W/rows" > "$W/checks"
_red=$(awk -F '\t' '$1 != "pass" && $1 != "skipping" { print $3 " is " $1 }' "$W/checks" | head -n 1)
[ -z "$_red" ] || refuse "CI is not green: $_red"
grep -q '^pass' "$W/checks" || refuse "no check of #$PR passed"

gh issue view "$ISSUE" --json body --jq .body | tr -d '\r' > "$W/issue"
[ -s "$W/issue" ] || broken "could not read issue #$ISSUE"
awk '
  /^### / { on = /^### Acceptance criteria/; next }
  on && match($0, /AC[0-9]+:/) { print substr($0, RSTART, RLENGTH - 1) }
' "$W/issue" > "$W/criteria"
[ -s "$W/criteria" ] || refuse "issue #$ISSUE has no acceptance criteria"

# --- test ---------------------------------------------------------------------

# listed: the commands under "## Testing" in CLAUDE.md, the first text between
# backticks of each bullet.
listed() {
  tr -d '\r' < "$(git rev-parse --show-toplevel)/CLAUDE.md" | awk '
    /^##? / { on = ($0 ~ /^## Testing *$/); next }
    on && /^ *[-*] / && match($0, /`[^`]+`/) { print substr($0, RSTART + 1, RLENGTH - 2) }'
}

# changed: the IDs of the scenarios in specs and spec deltas that the diff changes.
changed() {
  git diff -U100000 "origin/$BASE...HEAD" -- docs/specs docs/changes | tr -d '\r' | awk '
    /^diff / { spec = ($0 ~ /\/(spec|delta)\.md$/); id = ""; next }
    /^(\+\+\+|---) / { next }
    !spec { next }
    /^[ +-]#+ / {
      id = ""
      if (match($0, /Scenario [A-Z]+-[0-9]+\.[0-9]+:/)) id = substr($0, RSTART + 9, RLENGTH - 10)
    }
    /^[+-]/ && id != "" { print id }'
}

test_record() {
  need commands
  need criteria.md
  [ ! -f "$IN/notes.md" ] || clean notes.md
  BASE=$(gh pr view "$PR" --json baseRefName --jq .baseRefName | tr -d '\r')
  [ -n "$BASE" ] || broken "could not read the base of #$PR"

  while IFS= read -r _ac; do
    grep -Eq "^(- )?$_ac:.*[^[:space:]]" "$IN/criteria.md" || refuse "criteria.md has no line for $_ac"
  done < "$W/criteria"

  # The last two fields hold no "|"; the command may.
  tr -d '\r' < "$IN/commands" | awk '
    /^[ \t]*$/ { next }
    {
      n = split($0, f, "|")
      if (n < 3) { print "bad\t" $0; next }
      text = f[n]; check = f[n - 1]
      command = substr($0, 1, length($0) - length(text) - length(check) - 2)
      gsub(/^[ \t]+|[ \t]+$/, "", text); gsub(/^[ \t]+|[ \t]+$/, "", check); gsub(/^[ \t]+|[ \t]+$/, "", command)
      if (text == "" || check == "" || command == "") print "bad\t" $0
      else print "ok\t" command "\t" check "\t" text
    }' > "$W/commands"
  _bad=$(sed -n 's/^bad.//p' "$W/commands" | head -n 1)
  [ -z "$_bad" ] || refuse "commands has a line without a command, a check and a text: $_bad"

  listed > "$W/listed" || broken "could not read CLAUDE.md"
  [ -s "$W/listed" ] || refuse "CLAUDE.md has no '## Testing' section with test commands"
  cut -f 2 "$W/commands" | sort > "$W/given"
  sort "$W/listed" > "$W/want"
  _odd=$(comm -3 "$W/want" "$W/given" | tr -d '\t' | head -n 1)
  [ -z "$_odd" ] || refuse "commands and the '## Testing' section differ on: $_odd"

  : > "$W/lines"
  : > "$W/trace"
  while IFS='	' read -r _ok _command _check _text; do
    _link=$(awk -F '\t' -v name="$_check" '$1 == "pass" && $3 == name { print $2; exit }' "$W/checks")
    [ -n "$_link" ] || refuse "no check named '$_check' passed"
    case $_link in
      */actions/runs/*/job/*) ;;
      *) refuse "the check '$_check' is not an Actions job" ;;
    esac
    _run=${_link%/job/*}
    gh run view "${_run##*/}" --job "${_link##*/}" --log > "$W/raw" < /dev/null ||
      broken "could not read the log of '$_check'"
    # Without the job, the step and the time in front, and without the groups, in
    # which GitHub repeats the script of the step whether or not it ran.
    tr -d '\r' < "$W/raw" | LC_ALL=C sed 's/^[^	]*	[^	]*	[^ ]* //' | awk '
      /^##\[group\]/ { group = 1; next }
      /^##\[endgroup\]/ { group = 0; next }
      !group' > "$W/log"
    grep -qF -- "$_text" "$W/log" || refuse "the log of '$_check' does not have '$_text', so nothing shows that $_command ran"
    printf -- '- `%s`: passed in CI, job %s, %s\n' "$_command" "$_check" "$_run" >> "$W/lines"
    case $_command in
      *trace.sh*)
        { changed; grep -Eo '[A-Z]+-[0-9]+\.[0-9]+' "$IN/criteria.md"
          [ ! -f "$IN/scenarios" ] || grep -Eo '[A-Z]+-[0-9]+\.[0-9]+' "$IN/scenarios"; } | sort -u > "$W/ids"
        awk 'NR == FNR { want[$1]; next } ($1 in want) && $2 ~ /^(tested|evidence|not-yet|failing|uncovered)$/' \
          "$W/ids" "$W/log" > "$W/trace"
        TRACED=$_check ;;
    esac
  done < "$W/commands"

  {
    printf '**Commands**\n\n'
    cat "$W/lines"
    printf '\n**CI checks**\n\n'
    awk -F '\t' '{ sub(/\/job\/.*/, "", $2); print "- " $3 ": " ($1 == "pass" ? "pass" : "skipped") ", " $2 }' "$W/checks"
    if [ -s "$W/trace" ]; then
      printf '\n**Scenarios this change touches**, from the log of %s:\n\n```text\n' "$TRACED"
      cat "$W/trace"
      printf '```\n'
    elif [ -n "${TRACED:-}" ]; then
      printf '\nThe change touches no scenario.\n'
    fi
  } > "$W/results"
  {
    printf '## Test\n\nTested head: %s\n\n' "$HEAD"
    cat "$W/results"
    printf '\n**Acceptance criteria**\n\n'
    tr -d '\r' < "$IN/criteria.md"
    if [ -f "$IN/notes.md" ]; then
      echo
      tr -d '\r' < "$IN/notes.md"
    fi
  } > "$W/comment"

  # A push during the run would make all of it about another commit.
  head_is "$HEAD"
  _url=$(gh pr comment "$PR" --body-file "$W/comment" | tr -d '\r')
  [ -n "$_url" ] || broken "could not post the comment on #$PR"
  { printf '[The Test comment](%s), on head %s.\n\n' "$_url" "$HEAD"; cat "$W/results"; } > "$IN/test-output.md"
  echo "$_url"
}

# --- body ---------------------------------------------------------------------

# One row per section: its file and its heading.
SECTIONS='summary.md ## Summary
evidence.md ## Acceptance criteria and evidence
documentation.md ## Documentation
test-output.md ## Test output
limitations.md ## Known limitations
deviations.md ## Deviations from plan'

body_record() {
  printf '%s\n' "$SECTIONS" > "$W/sections"
  while read -r _file _heading; do
    need "$_file"
    if tr -d '\r' < "$IN/$_file" | grep -Eq '^(## |<!--)|Generated with \[Claude Code\]'; then
      refuse "the file $_file has a level-2 heading, a comment at the start of a line or an attribution line"
    fi
  done < "$W/sections"
  while IFS= read -r _ac; do
    tr -d '\r' < "$IN/evidence.md" | grep -Eq "^\| *$_ac *\| *[^| ]" || refuse "evidence.md has no evidence for $_ac"
    ! tr -d '\r' < "$IN/evidence.md" | grep -Eq "^\| *$_ac *\| *missing" || refuse "the evidence for $_ac is missing"
  done < "$W/criteria"
  _doc=$(tr -d '\r\n\t *.-' < "$IN/documentation.md")
  case $_doc in None|none) refuse "documentation.md says None without a reason" ;; esac

  while read -r _file _heading; do
    sh "$DIR/pr-section.sh" "$PR" "$_heading" > /dev/null || refuse "cannot read the section '$_heading' of #$PR"
  done < "$W/sections"
  head_is "$HEAD"
  while read -r _file _heading; do
    sh "$DIR/pr-section.sh" "$PR" "$_heading" "$IN/$_file" < /dev/null || broken "stopped at the section '$_heading' of #$PR"
  done < "$W/sections"
}

"${COMMAND}_record"
