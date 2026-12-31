#!/usr/bin/env sh
# Turn a green CI run into the records of Test, Evidence and Assess.
#
#   record.sh test <issue> <pr> <folder>    post the "## Test" comment
#   record.sh body <issue> <pr> <folder>    fill the pull request body
#   record.sh short <issue> <pr> <folder>   the short path: post one "## Short path"
#                                           comment and link it in the body
#
# Run it in the change's worktree. The folder, outside the repository, holds what
# the caller judged. For test and short:
#   commands      one line per command under "## Testing" in CLAUDE.md:
#                 <command> | <the check that runs it> | <text of its output>
#   criteria.md   one line "- AC<n>: <check and result>" per criterion
#   notes.md      optional: more for the comment, such as a manual check
#   scenarios     optional: IDs of scenarios to show besides the changed ones
# It adds the head commit, the run links, the checks and the lines of trace.sh, and
# prints the URL of the comment. test also writes test-output.md in the folder.
#
# For body, one file per section: summary.md, evidence.md, documentation.md,
# test-output.md, limitations.md and deviations.md. The Risk assessment section is
# left alone.
#
# short needs three more files, and that short-path.sh says the change qualifies:
#   limitations.md, deviations.md   as for body
#   risk.md                         one line: the reason for the score Low
# It adds the documents changed. Every section but the summary and the linked issue
# then links to the comment, and the tier there is risk:low.
#
# Only for a pull request whose every check but "review" passed or was skipped, at
# least one passed, on the head commit checked out here. Everything is checked
# before the first write.
# Exit 0: written. Exit 1: refused, nothing written; the last line on standard
# error says why. Exit 2: usage error. Exit 3: gh, git or short-path.sh failed;
# standard output then has the URL of the comment, if it was posted, and names each
# section that was written.
# See scripts/README.md; the test is scripts/tests/record_test.sh.

# No set -e: every exit is explicit, so each status keeps its meaning.
set -u

DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
[ -r "$DIR/lib.sh" ] || { echo "record.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$DIR/lib.sh"
# A log can hold any byte, and BSD tr stops at one that is no UTF-8.
LC_ALL=C
export LC_ALL

refuse() { echo "$PROG: $1; nothing written" >&2; exit 1; }
broken() { echo "$PROG: $1" >&2; exit 3; }

[ $# -eq 4 ] || usage >&2
COMMAND=$1
ISSUE=$2
PR=$3
IN=$4
case $COMMAND in test|body|short) ;; *) usage >&2 ;; esac
require_number "$ISSUE"
require_number "$PR"
[ "$ISSUE" -ne "$PR" ] || { echo "$PROG: issue and pull request are both #$PR" >&2; exit 2; }
[ -d "$IN" ] || refuse "there is no folder $IN"

W=$(mktemp -d) || exit 3
trap 'rm -rf "$W"' EXIT
trap 'exit 3' HUP INT TERM

# FENCE: an awk function that is true for a line of a code fence, its borders
# included. A heading or a bullet in a fence is none.
FENCE='function fenced(line,   mark, rest) {
  if (match(line, /^ ? ? ?(```+|~~~+)/)) {
    mark = substr(line, RSTART, RLENGTH); sub(/^ */, "", mark)
    rest = substr(line, RSTART + RLENGTH)
    if (fence == "") {
      if (substr(mark, 1, 1) == "`" && index(rest, "`")) return 0
      fence = mark
    } else if (substr(mark, 1, 1) == substr(fence, 1, 1) && length(mark) >= length(fence) && rest ~ /^[ \t]*$/) fence = ""
    return 1
  }
  return fence != ""
}'

# need <file>: it is in the folder and holds text that may go to GitHub.
need() {
  [ -f "$IN/$1" ] || refuse "the file $1 is missing"
  grep -q '[^[:space:]]' "$IN/$1" || refuse "the file $1 is empty"
  clean "$1"
}
clean() { triggers_nothing "$IN/$1" "the file $1"; }
triggers_nothing() { # <path> <what it is>
  _at='@'
  ! grep -qi "${_at}claude" "$1" ||
    refuse "$2 contains the at-sign followed by claude, which starts the claude.yml workflow"
}

# head_is <sha>: that is still the pull request's head commit.
head_is() {
  _now=$(gh pr view "$PR" --json headRefOid --jq .headRefOid | tr -d '\r') || _now=""
  [ -n "$_now" ] || broken "could not read the head of #$PR"
  [ "$_now" = "$1" ] || refuse "the head of #$PR is $_now, not $1"
}

# --- What every command asks --------------------------------------------------

HEAD=$(git rev-parse HEAD 2>/dev/null) || broken "not in a git repository"
IN=$(cd "$IN" && pwd) || broken "could not enter $IN"
cd "$(git rev-parse --show-toplevel)" || broken "could not enter the top folder of the worktree"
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
# @tsv doubles a backslash in a name.
sed -e '$d' -e 's/\\\\/\\/g' "$W/rows" > "$W/checks"
_red=$(awk -F '\t' '$1 != "pass" && $1 != "skipping" { print $3 " is " $1 }' "$W/checks" | head -n 1)
[ -z "$_red" ] || refuse "CI is not green: $_red"
grep -q '^pass' "$W/checks" || refuse "no check of #$PR passed"

gh issue view "$ISSUE" --json body --jq .body | tr -d '\r' > "$W/issue"
[ -s "$W/issue" ] || broken "could not read issue #$ISSUE"
# A criterion starts a bullet or a line; a mention further on in the text is none.
awk "$FENCE"'
  fenced($0) { next }
  /^### / { on = /^### Acceptance criteria/; next }
  on && /^( *[-*+] +(\[[ xX]\] +)?)?(\*\*)?AC[0-9]+(\*\*)?:/ && match($0, /AC[0-9]+/) { print substr($0, RSTART, RLENGTH) }
' "$W/issue" > "$W/criteria"
[ -s "$W/criteria" ] || refuse "issue #$ISSUE has no acceptance criteria"

# --- What test and short share ------------------------------------------------

# listed: the commands under "## Testing" in CLAUDE.md, the first text between
# backticks of each bullet, also when it is on a later line of the bullet.
listed() {
  tr -d '\r' < CLAUDE.md | awk "$FENCE"'
    fenced($0) { next }
    /^##? / { on = ($0 ~ /^## Testing *$/); bullet = 0; next }
    !on { next }
    /^[ \t]*$/ { gap = 1; next }
    /^[ \t]*[-*+][ \t]/ { bullet = 1; gap = 0 }
    gap && /^[^ \t]/ { bullet = 0 }
    { gap = 0 }
    bullet && match($0, /`[^`]+`/) { print substr($0, RSTART + 1, RLENGTH - 2); bullet = 0 }'
}

# scenarios_of <commit> <path>: each line of a scenario in that file, with its ID in
# front. A file that is not in the commit has none.
scenarios_of() {
  [ -n "$(git ls-tree --name-only "$1" -- "$2")" ] || return 0
  git show "$1:$2" > "$W/version" || return 1
  tr -d '\r' < "$W/version" | awk "$FENCE"'
    !fenced($0) && /^#+ / {
      id = ""
      if (match($0, /Scenario [A-Z]+-[0-9]+\.[0-9]+:/)) id = substr($0, RSTART + 9, RLENGTH - 10)
    }
    id != "" { print id "\t" $0 }'
}

# compare: set BASE to the base branch and FROM to the commit the change starts from.
compare() {
  BASE=$(gh pr view "$PR" --json baseRefName --jq .baseRefName | tr -d '\r')
  [ -n "$BASE" ] || broken "could not read the base of #$PR"
  FROM=$(git merge-base "origin/$BASE" HEAD) || broken "could not compare with origin/$BASE"
}

# changed: the IDs of the scenarios in specs and spec deltas that the change adds,
# edits or removes.
changed() {
  git -c core.quotePath=false diff --no-renames --name-only "$FROM" HEAD -- docs/specs docs/changes > "$W/paths" ||
    broken "could not compare with origin/$BASE"
  : > "$W/changed"
  while IFS= read -r _path; do
    case $_path in */spec.md|*/delta.md) ;; *) continue ;; esac
    { scenarios_of "$FROM" "$_path" > "$W/old" && scenarios_of HEAD "$_path" > "$W/new"; } < /dev/null ||
      broken "could not read $_path"
    diff "$W/old" "$W/new" | sed -n 's/^[<>] \([^	]*\)	.*/\1/p' >> "$W/changed"
  done < "$W/paths"
}

# log_of <job link>: its log, without the job, the step and the time in front, without
# colours, and without the group in which GitHub repeats the script of the step whether
# or not it ran. That is the first group "Run ..." of a step, and any other that names
# its shell or its inputs; one that the command prints itself stays. Where gh does not
# know the step, every such group goes.
log_of() {
  _id=${1%/job/*}
  gh run view "${_id##*/}" --job "${1##*/}" --log > "$W/raw" < /dev/null ||
    broken "could not read the log of '$_check'"
  tr -d '\r' < "$W/raw" | awk -F '\t' '
    function flush(   i) { if (!echoed) for (i = 1; i <= n; i++) print kept[i]; group = n = 0 }
    {
      step = $2; line = $0
      sub(/^[^\t]*\t[^\t]*\t[^ ]* /, "", line)
      gsub(/\033\[[0-9;]*m/, "", line)
    }
    line ~ /^##\[group\]Run / {
      flush(); group = 1; echoed = (step == "UNKNOWN STEP" || !(step in seen)); seen[step]; next
    }
    line ~ /^##\[endgroup\]/ { flush(); next }
    group { if (line ~ /^(shell: |with:$)/) echoed = 1; kept[++n] = line; next }
    { print line }
    END { flush() }' > "$W/log"
}

# given: the files of the folder that test and short have the same.
given() {
  need commands
  need criteria.md
  [ ! -f "$IN/notes.md" ] || clean notes.md
}

# prove: check the folder against the issue, CLAUDE.md and CI, and write the commands,
# the checks and the scenarios in $W/results. After given and compare.
prove() {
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

  changed
  { cat "$W/changed"; grep -Eo '[A-Z]+-[0-9]+\.[0-9]+' "$IN/criteria.md"
    [ ! -f "$IN/scenarios" ] || grep -Eo '[A-Z]+-[0-9]+\.[0-9]+' "$IN/scenarios"; } | sort -u > "$W/ids"

  : > "$W/lines"
  : > "$W/found"
  TRACED=""
  while IFS='	' read -r _ok _command _check _text; do
    # ENVIRON, as awk -v reads a backslash as an escape.
    _links=$(CHECK=$_check awk -F '\t' '$1 == "pass" && $3 == ENVIRON["CHECK"] { print $2 }' "$W/checks")
    [ -n "$_links" ] || refuse "no check named '$_check' passed"
    # Jobs of two workflows can have one name: the one with the text in its log counts.
    _run=""
    for _link in $_links; do
      case $_link in */actions/runs/*/job/*) ;; *) continue ;; esac
      _run=${_link%/job/*}
      log_of "$_link"
      ! grep -qF -- "$_text" "$W/log" || break
    done
    [ -n "$_run" ] || refuse "the check '$_check' is not an Actions job"
    grep -qF -- "$_text" "$W/log" || refuse "the log of '$_check' does not have '$_text', so nothing shows that $_command ran"
    printf -- '- `%s`: passed in CI, job %s, %s\n' "$_command" "$_check" "$_run" >> "$W/lines"
    # Another command can run trace.sh too, so its lines count in every log.
    awk 'NR == FNR { want[$1]; next } ($1 in want) && $2 ~ /^(tested|evidence|not-yet|failing|uncovered|not-run)$/' \
      "$W/ids" "$W/log" > "$W/here"
    cat "$W/here" >> "$W/found"
    case $_command in *trace.sh*) echo trace >> "$W/here" ;; esac
    if [ -s "$W/here" ]; then
      case ", $TRACED, " in *", $_check, "*) ;; *) TRACED="$TRACED${TRACED:+, }$_check" ;; esac
    fi
  done < "$W/commands"
  # A full run on Linux also logs a partial one, so not-run says something only when no
  # log has another status.
  awk 'NR == FNR { if ($2 != "not-run") known[$1]; next }
    !($2 == "not-run" && $1 in known) && !seen[$0]++' "$W/found" "$W/found" > "$W/trace"
  awk -v found="$W/trace" '
    BEGIN { while ((getline line < found) > 0) { split(line, f, " "); seen[f[1]] } }
    !($1 in seen) { printf "%s%s", (n++ ? ", " : ""), $1 }
    END { if (n) print "" }' "$W/ids" > "$W/missing"

  {
    printf '**Commands**\n\n'
    cat "$W/lines"
    printf '\n**CI checks**\n\n'
    awk -F '\t' '{ sub(/\/job\/.*/, "", $2); print "- " $3 ": " ($1 == "pass" ? "pass" : "skipped") ", " $2 }' "$W/checks"
    if [ -s "$W/trace" ]; then
      printf '\n**Scenarios this change touches**, from the log of %s:\n\n```text\n' "$TRACED"
      cat "$W/trace"
      printf '```\n'
    fi
    if [ -n "$TRACED" ] && [ ! -s "$W/ids" ]; then
      printf '\nThe change touches no scenario.\n'
    elif [ -n "$TRACED" ] && [ -s "$W/missing" ]; then
      printf '\nTouched, but without a line in the log of %s, such as a removed scenario: %s\n' "$TRACED" "$(cat "$W/missing")"
    elif [ -s "$W/missing" ]; then
      printf '\nNo log has a line of trace.sh for the scenarios this change touches: %s\n' "$(cat "$W/missing")"
    fi
  } > "$W/results"
}

# text <file>: its text, which ends with a line end, so what follows starts a line.
text() { tr -d '\r' < "$IN/$1" | awk '{ print }'; }

# shown <heading>: the comment as far as test and short have the same. After prove.
shown() {
  printf '%s\n\nTested head: %s\n\n' "$1" "$HEAD"
  cat "$W/results"
  printf '\n**Acceptance criteria**\n\n'
  text criteria.md
  if [ -f "$IN/notes.md" ]; then
    echo
    text notes.md
  fi
}

# post: the last checks, then the first write: $W/comment. Sets and prints URL.
post() {
  # The names of the checks and the lines of the log are in it now too.
  triggers_nothing "$W/comment" "the comment, with the names of the checks and the lines of the log,"

  # A push during the run would make all of it about another commit.
  head_is "$HEAD"
  URL=$(gh pr comment "$PR" --body-file "$W/comment" | tr -d '\r')
  [ -n "$URL" ] || broken "could not post the comment on #$PR"
  echo "$URL"
}

# --- What body and short share ------------------------------------------------

# One row per section: its file and its heading.
SECTIONS='summary.md ## Summary
evidence.md ## Acceptance criteria and evidence
documentation.md ## Documentation
test-output.md ## Test output
limitations.md ## Known limitations
deviations.md ## Deviations from plan'

# closed <file>: every code fence in it ends there, so it hides nothing after it.
closed() {
  tr -d '\r' < "$IN/$1" | awk "$FENCE"'{ fenced($0) } END { exit fence != "" }' ||
    refuse "the file $1 has a code fence that is not closed"
}

# need_section <file>: it is there, and its text stays inside its section.
need_section() {
  need "$1"
  # In a code fence they are pasted output, which pr-section.sh leaves alone.
  tr -d '\r' < "$IN/$1" | awk "$FENCE"'
    !fenced($0) && (/^(## |<!--)/ || index($0, "Generated with [Claude Code]")) { bad = 1 }
    END { exit bad }' ||
    refuse "the file $1 has a level-2 heading, a comment at the start of a line or an attribution line"
  closed "$1"
}

# can_fill: each section in $W/sections, rows as in SECTIONS, is in the body.
can_fill() {
  while read -r _file _heading; do
    sh "$DIR/pr-section.sh" "$PR" "$_heading" > /dev/null
    case $? in
      0) ;;
      1) refuse "cannot read the section '$_heading' of #$PR" ;;
      *) broken "could not read the section '$_heading' of #$PR; nothing written" ;;
    esac
  done < "$W/sections"
}

# fill <folder>: write each section in $W/sections from its file there.
fill() {
  while read -r _file _heading; do
    sh "$DIR/pr-section.sh" "$PR" "$_heading" "$1/$_file" < /dev/null || broken "stopped at the section '$_heading' of #$PR"
  done < "$W/sections"
}

# --- The commands -------------------------------------------------------------

test_record() {
  given
  compare
  prove
  shown '## Test' > "$W/comment"
  post
  { printf '[The Test comment](%s), on head %s.\n\n' "$URL" "$HEAD"; cat "$W/results"; } > "$IN/test-output.md"
}

body_record() {
  printf '%s\n' "$SECTIONS" > "$W/sections"
  while read -r _file _heading; do
    need_section "$_file"
  done < "$W/sections"
  while IFS= read -r _ac; do
    tr -d '\r' < "$IN/evidence.md" | grep -Eq "^\| *$_ac *\| *[^| ]" || refuse "evidence.md has no evidence for $_ac"
    ! tr -d '\r' < "$IN/evidence.md" | grep -Eq "^\| *$_ac *\| *missing" || refuse "the evidence for $_ac is missing"
  done < "$W/criteria"
  _doc=$(tr -d '\r\n\t *.-' < "$IN/documentation.md")
  case $_doc in None|none) refuse "documentation.md says None without a reason" ;; esac

  can_fill
  head_is "$HEAD"
  fill "$IN"
}

# qualifies: go on only when short-path.sh says so. Any other answer than its two is
# none.
qualifies() {
  _says=$(sh "$DIR/short-path.sh" diff "$FROM" "$HEAD")
  case $?:$_says in
    0:'short: '*) ;;
    1:'full: '*) refuse "the change does not qualify: ${_says#full: }" ;;
    *) broken "could not judge the files of the change" ;;
  esac
}

short_record() {
  given
  # The documents and the risk follow these two, and an open fence would hide them.
  closed criteria.md
  [ ! -f "$IN/notes.md" ] || closed notes.md
  need_section limitations.md
  need_section deviations.md
  need risk.md
  [ "$(grep -c '[^[:space:]]' "$IN/risk.md")" -eq 1 ] || refuse "the file risk.md is not one line"
  compare
  qualifies
  prove
  git -c core.quotePath=false diff --no-renames --name-status "$FROM" "$HEAD" > "$W/documents" ||
    broken "could not compare with origin/$BASE"

  # The sections of body, but for the summary, which the caller wrote before.
  {
    printf '%s\n' "$SECTIONS" | sed -e '/^summary\.md /d' -e 's/^[^ ]*/link.md/'
    echo 'tier.md ## Risk assessment'
  } > "$W/sections"
  can_fill

  {
    shown '## Short path'
    printf '\n**Documents changed**\n\n'
    awk -F '\t' '{ print "- `" $2 "`: " ($1 == "A" ? "added" : $1 == "D" ? "removed" : "changed") }' "$W/documents"
    printf '\n**Known limitations**\n\n'
    text limitations.md
    printf '\n**Deviations from plan**\n\n'
    text deviations.md
    printf '\n**Risk:** risk:low. '
    sed -n -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/./p' "$IN/risk.md"
  } > "$W/comment"
  post
  printf 'See the [Short path record](%s).\n' "$URL" > "$W/link.md"
  { printf '**Tier:** risk:low\n\n'; cat "$W/link.md"; } > "$W/tier.md"
  fill "$W"
}

"${COMMAND}_record"
