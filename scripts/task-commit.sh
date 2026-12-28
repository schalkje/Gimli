#!/usr/bin/env sh
# Commit one finished or deferred task of a change folder, for /gimli:build.
#
#   task-commit.sh --record <file> --tasks <tasks.md> --task <T<n>[,T<m>...]>
#     --status <done|deferred> --subject <text> --issue <n>
#     [--routed <text>] [--escalated-from <text>] [--fixed-by-build]
#     [--attribution <file>] [-- <path>...]
#
# Run it in the change's worktree. <path> and <tasks.md> are files, written
# from the worktree's root. The paths are the files the task changed and
# keeps; a status alone has none.
#
# <record> holds the refs as Build last left them, one per line:
#   worktree <path of the change's worktree>
#   branch <name of the change branch>
#   head <commit of that branch>
#   remote <commit of origin's copy, or none>
#   stream <commit> <path of a stream worktree>     (any number)
#
# It fetches, stages the paths, and refuses any other changed path. Right before
# the commit it compares every ref with the record, and checks that
# each stream worktree is detached. Then it sets the tasks' status, commits
# with the lines "Routed:", "Fixed-by: build", "Escalated-from:" and "Refs" and
# the attribution, and checks the parent and the branch of the new commit. It
# writes the new commit to the record's head line and prints it.
#
# Exit status: 0 committed; 1 something differs, named on standard error, and
# nothing is committed; 2 usage; 3 git failed and nothing is committed; 4 the
# branch moved during the commit, or the commit was made but is not as it should
# be or could not be recorded, as standard error says; 5 origin could not be fetched, or the index was locked, in three tries,
# and nothing is committed, so the call can be run again. A signal during the commit does not
# stop the script: it reports what became of the commit.
# See scripts/README.md; the rule is ROUTE-3.2 in
# docs/specs/task-routing/spec.md.

set -eu

. "$(dirname "$0")/lib.sh"

# end <status>: an end this script chose; any other one is an unexpected error.
OWN=''
end() { OWN=1; exit "$1"; }
say() { echo "$PROG: $1" >&2; }
refuse() { say "$1; nothing committed"; end 1; }
broken() { say "$1; nothing committed"; end 3; }

RECORD='' TASKS='' IDS='' STATUS='' SUBJECT='' ISSUE='' ROUTED='' FROM='' FIXED='' ATTR=''
while [ $# -gt 0 ]; do
  case $1 in
    --) shift; break ;;
    --fixed-by-build) FIXED=1; shift; continue ;;
    --record|--tasks|--task|--status|--subject|--issue|--routed|--escalated-from|--attribution)
      [ $# -ge 2 ] || usage >&2 ;;
    *) usage >&2 ;;
  esac
  case $1 in
    --record) RECORD=$2 ;;
    --tasks) TASKS=$2 ;;
    --task) IDS=$(printf '%s' "$2" | tr ',' ' ') ;;
    --status) STATUS=$2 ;;
    --subject) SUBJECT=$2 ;;
    --issue) ISSUE=$2 ;;
    --routed) ROUTED=$2 ;;
    --escalated-from) FROM=$2 ;;
    --attribution) ATTR=$2 ;;
  esac
  shift 2
done
for _v in "$RECORD" "$TASKS" "$IDS" "$SUBJECT"; do
  [ -n "$_v" ] || usage >&2
done
require_number "$ISSUE"
case $STATUS in
  done) [ -n "$ROUTED" ] || { say "a done task needs --routed"; exit 2; } ;;
  deferred) [ $# -eq 0 ] || { say "a deferred task keeps no path"; exit 2; } ;;
  *) say "the status is done or deferred, got '$STATUS'"; exit 2 ;;
esac
case $IDS in *[!\ ]*) ;; *) say "no task in --task"; exit 2 ;; esac
for _id in $IDS; do
  case ${_id#T} in
    "$_id"|''|*[!0-9]*) say "a task is T<n>, got '$_id'"; exit 2 ;;
  esac
done
[ -r "$RECORD" ] || { say "cannot read the record $RECORD"; exit 2; }
[ -z "$ATTR" ] || [ -r "$ATTR" ] || { say "cannot read $ATTR"; exit 2; }

T=$(mktemp -d)
# AFTER: set from the commit on, when an error that nothing below expects must
# not end as "nothing committed".
AFTER=''
ended() {
  _s=$?
  rm -rf "$T"
  case $_s in
    0|4) exit "$_s" ;;
  esac
  if [ -z "$AFTER" ]; then
    # A status of a command that failed unexpectedly is none of this script's.
    [ -z "$OWN" ] || exit "$_s"
    say "an unexpected error; nothing committed"
    exit 3
  fi
  say "an error after git commit; look at $(git rev-parse HEAD 2> /dev/null || echo HEAD) for the commit"
  exit 4
}
trap ended EXIT
trap 'end 3' HUP INT TERM

{
  printf '%s\n\n' "$SUBJECT"
  [ -z "$ROUTED" ] || printf 'Routed: %s\n' "$ROUTED"
  [ -z "$FIXED" ] || echo "Fixed-by: build"
  [ -z "$FROM" ] || printf 'Escalated-from: %s\n' "$FROM"
  printf 'Refs #%s\n' "$ISSUE"
  if [ -n "$ATTR" ]; then echo; cat "$ATTR"; fi
} > "$T/message"
_at='@'
if grep -qi "${_at}claude" "$T/message"; then
  say "the message contains the at-sign followed by claude, which starts the claude.yml workflow; reword it"
  end 2
fi

# The record. A path may hold spaces, so it is the rest of its line.
TREE='' BRANCH='' HEAD='' REMOTE=''
: > "$T/streams"
CR=$(printf '\r')
NL='
'
while read -r _key _rest || [ -n "$_key" ]; do
  _rest=${_rest%"$CR"}
  case $_key in
    worktree) TREE=$_rest ;;
    branch) BRANCH=$_rest ;;
    head) HEAD=$_rest ;;
    remote) REMOTE=$_rest ;;
    stream) printf '%s\n' "$_rest" >> "$T/streams" ;;
    ''|"$CR") ;;
    *) say "unknown line in the record: $_key $_rest"; end 2 ;;
  esac
done < "$RECORD"
if [ -z "$TREE" ] || [ -z "$BRANCH" ] || [ -z "$HEAD" ] || [ -z "$REMOTE" ]; then
  say "the record needs a worktree, branch, head and remote line"
  end 2
fi
RECORD=$(cd "$(dirname "$RECORD")" && pwd)/$(basename "$RECORD")

TOP=$(git rev-parse --show-toplevel) || broken "not in a git worktree"
[ "$TOP" -ef "$TREE" ] || refuse "this is $TOP, not the change's worktree $TREE"
cd "$TOP"
[ -f "$TASKS" ] || { say "no file $TASKS"; end 2; }
# As git names it, whatever form was given.
TASKS=$(git --literal-pathspecs ls-files --full-name -z -- "$TASKS" 2> /dev/null | tr -d '\000')
[ -n "$TASKS" ] || { say "the tasks file is not a tracked file of this worktree"; end 2; }

# Names come NUL-ended from git, so that none is quoted. unstaged: what the
# working tree has beyond the index, untracked files included.
# An error of git must not pass for an empty list.
names() {
  if ! "$@" > "$T/raw" 2> "$T/err"; then
    cat "$T/err" >&2
    broken "git cannot list the changes"
  fi
  tr '\000' '\n' < "$T/raw"
}
staged() { names git diff --cached --name-only --no-renames -z; }
unstaged() {
  names git diff --name-only --no-renames -z
  names git ls-files -o --exclude-standard -z
}

# beyond <list> <known>: the lines of the list that the other one has not.
beyond() {
  awk -v known="$2" '
    BEGIN { while ((getline p < known) > 0) K[p] = 1 }
    !($0 in K) { printf "%s%s", (n++ ? ", " : ""), $0 }' "$1"
}

# only_wanted <list> <what it holds>: refuse a path that is not the task's.
only_wanted() {
  _other=$(beyond "$1" "$T/want")
  [ -z "$_other" ] || refuse "$2, but not a path of the task: $_other"
}

# fetch: three tries, as another git process may hold a lock for a moment.
fetch() {
  for _try in 1 2 3; do
    if git fetch -q origin 2> "$T/err"; then return 0; fi
    [ "$_try" -eq 3 ] || sleep 2
  done
  cat "$T/err" >&2
  say "git fetch failed three times; nothing committed"
  end 5
}

# attempt <command>: up to three tries while another git process has the index
# locked, as an editor does for a moment. Its errors are in $T/err.
attempt() {
  for _try in 1 2 3; do
    if "$@" 2> "$T/err"; then return 0; fi
    grep -qF index.lock "$T/err" || return 1
    [ "$_try" -eq 3 ] || sleep 2
  done
  return 1
}
# failed <what>: end after a failed attempt; nothing is committed.
failed() {
  cat "$T/err" >&2
  grep -qF index.lock "$T/err" || broken "$1"
  say "$1: the index is locked; nothing committed"
  end 5
}

# undo: tasks.md and its index entry as they were, or, when the branch moved,
# as its new commit has them.
undo() {
  git reset -q -- "$TASKS" 2> /dev/null || :
  if [ "$(git rev-parse HEAD)" = "$HEAD" ]; then
    { cat "$T/tasks.was" > "$TASKS"; } 2> /dev/null || :
  else
    git checkout -q -- "$TASKS" || :
  fi
}

# check_refs: compare every ref with the record; name the first that differs.
check_refs() {
  _b=$(git symbolic-ref -q HEAD) || _b="no branch"
  [ "$_b" = "refs/heads/$BRANCH" ] || refuse "the change's worktree is on ${_b#refs/heads/}, not on $BRANCH"
  _c=$(git rev-parse HEAD)
  [ "$_c" = "$HEAD" ] || refuse "$BRANCH moved: it is at $_c, recorded $HEAD"
  _c=$(git rev-parse -q --verify "refs/remotes/origin/$BRANCH") || _c=none
  [ "$_c" = "$REMOTE" ] || refuse "origin/$BRANCH moved: it is at $_c, recorded $REMOTE"
  while read -r _want _path; do
    _c=$(git -C "$_path" rev-parse HEAD 2> /dev/null) || refuse "the stream worktree $_path cannot be read"
    [ "$_c" = "$_want" ] || refuse "the stream worktree $_path moved: it is at $_c, recorded $_want"
    if _b=$(git -C "$_path" symbolic-ref -q HEAD); then
      refuse "the stream worktree $_path is on the branch ${_b#refs/heads/}"
    fi
  done < "$T/streams"
}

# --- What goes in. ---

# First, as it can take long: nothing slow stands between the checks and the
# commit.
fetch
_rc=0
git diff --quiet HEAD -- "$TASKS" 2> "$T/err" || _rc=$?
case $_rc in
  0) ;;
  1) refuse "$TASKS has changes of its own already" ;;
  *) cat "$T/err" >&2; say "git cannot compare $TASKS; is it a file of this worktree?"; end 2 ;;
esac
# An index entry that a call before this one could not take back.
git diff --cached --quiet -- "$TASKS" || attempt git reset -q -- "$TASKS" || failed "cannot unstage $TASKS"
: > "$T/want"
for _p in "$@"; do
  [ "$_p" != "$TASKS" ] || { say "$TASKS is no path of the task; the script adds it"; end 2; }
  case $_p in
    *"$NL"*) say "a path has a line break in its name"; end 2 ;;
    /*|[A-Za-z]:[/\\]*) say "a path is relative to the worktree, got '$_p'"; end 2 ;;
  esac
  printf '%s\n' "$_p" >> "$T/want"
done
staged > "$T/staged"
only_wanted "$T/staged" staged
unstaged > "$T/unstaged"
# A file of which only the line endings changed, where git converts them, is no
# change to commit, but git status lists it until it is staged again.
git update-index -q --refresh > /dev/null 2>&1 || :
names git diff-files --name-only -z > "$T/touched"
awk -v want="$T/want" -v real="$T/unstaged" '
  BEGIN {
    while ((getline p < want) > 0) W[p] = 1
    while ((getline p < real) > 0) R[p] = 1
  }
  ($0 in W) && !($0 in R)' "$T/touched" > "$T/again"
cat "$T/staged" "$T/unstaged" "$T/again" > "$T/changed"
unchanged() {
  _other=$(beyond "$T/want" "$1")
  [ -z "$_other" ] || refuse "nothing changed at $_other, or it is no single file"
}
unchanged "$T/changed"
only_wanted "$T/unstaged" changed
# One call for all paths: a call per path takes minutes with many of them.
# Deletions go first and do not look at the file, as its folder can be a link
# by now, or its name a folder.
names git diff --name-only --no-renames --diff-filter=D -z > /dev/null
cat "$T/raw" > "$T/deleted"
tr '\000' '\n' < "$T/deleted" > "$T/deleted.lines"
awk -v gone="$T/deleted.lines" '
  BEGIN { while ((getline p < gone) > 0) G[p] = 1 }
  !($0 in G)' "$T/unstaged" "$T/again" | tr '\n' '\000' > "$T/present"
# Forced, as a tracked file can lie in an ignored folder; the paths are checked.
stage_deleted() { git update-index -z --force-remove --stdin < "$T/deleted"; }
stage_present() { git --literal-pathspecs add -f --pathspec-from-file=- --pathspec-file-nul < "$T/present"; }
[ ! -s "$T/deleted" ] || attempt stage_deleted || failed "cannot stage the deleted files"
[ ! -s "$T/present" ] || attempt stage_present || failed "cannot stage the changed files"
staged > "$T/staged"
awk -v in_index="$T/staged" '
  BEGIN { while ((getline p < in_index) > 0) I[p] = 1 }
  !($0 in I)' "$T/again" > "$T/endings"
if [ -s "$T/endings" ]; then
  say "only the line endings changed, so not in the commit: $(tr '\n' ' ' < "$T/endings")"
  awk -v drop="$T/endings" '
    BEGIN { while ((getline p < drop) > 0) D[p] = 1 }
    !($0 in D)' "$T/want" > "$T/want.new"
  mv "$T/want.new" "$T/want"
fi
unchanged "$T/staged"
only_wanted "$T/staged" staged
unstaged > "$T/unstaged"
only_wanted "$T/unstaged" changed

# The new tasks.md, read as tasks.sh reads it: each task's one Status line. A
# task may have the status already, as a deferred one that depends on two or a
# done one that a review sent back, but then something else must change.
cp "$TASKS" "$T/tasks"
cp "$TASKS" "$T/tasks.was"
for _id in $IDS; do
  LC_ALL=C awk -v BINMODE=3 -v id="$_id" -v status="$STATUS" '
    /^```/ { fence = !fence; print; next }
    fence { print; next }
    /^##[#]? / { in_task = (index($0, "### " id ":") == 1) }
    in_task && /^- \*\*Status:\*\*/ {
      cr = /\r$/ ? "\r" : ""
      n++
      $0 = "- **Status:** " status cr
    }
    { print }
    END { exit n != 1 }
  ' "$T/tasks" > "$T/tasks.new" || refuse "$_id has no Status line in $TASKS to set to $STATUS"
  mv "$T/tasks.new" "$T/tasks"
done
if [ ! -s "$T/want" ] && cmp -s "$T/tasks" "$T/tasks.was"; then refuse "already $STATUS in $TASKS: $IDS"; fi

# --- The commit. ---

# From here on a signal is noted and no more: the shell handles it once git is
# done, and the lines below then say what became of the commit.
trap ':' HUP INT TERM
if ! { cat "$T/tasks" > "$TASKS"; } 2> "$T/err"; then
  cat "$T/err" >&2
  undo
  broken "cannot write $TASKS"
fi
# No waiting from here to the commit, so that nothing slips in between: a locked
# index ends the call, which can be run again.
if ! git --literal-pathspecs add -f -- "$TASKS" 2> "$T/err"; then
  undo
  failed "cannot stage $TASKS"
fi
cat "$T/want" > "$T/kept"
printf '%s\n' "$TASKS" >> "$T/want"
_rc=0
(
  staged > "$T/staged"
  only_wanted "$T/staged" staged
  _other=$(beyond "$T/kept" "$T/staged")
  [ -z "$_other" ] || refuse "another process took out of the index: $_other"
  check_refs
) || _rc=$?
if [ "$_rc" -ne 0 ]; then undo; end "$_rc"; fi
AFTER=1
git commit -q -F "$T/message" >&2 2> "$T/err" || _rc=$?
cat "$T/err" >&2

# The new commit: the first one after the recorded head that
# has the subject and the lines of this message, as git fails also after it made one, for example when it cannot write
# the index or is stopped in a later hook. A hook may rewrite the message; then
# git's success says that the tip is it.
git stripspace < "$T/message" > "$T/clean"
{ sed -n 1p "$T/clean"; grep -E '^(Routed: |Refs #)' "$T/clean"; } > "$T/lines"
git rev-list --reverse "$HEAD..HEAD" > "$T/new"
NEW=''
while read -r _c; do
  git log -1 --format=%B "$_c" > "$T/theirs"
  _same=1
  while IFS= read -r _l; do
    grep -qxF -- "$_l" "$T/theirs" || _same=''
  done < "$T/lines"
  if [ -n "$_same" ]; then NEW=$_c; break; fi
done < "$T/new"
_tip=$(git rev-parse HEAD)
[ -n "$NEW" ] || [ "$_rc" -ne 0 ] || NEW=$_tip
if [ -z "$NEW" ]; then
  AFTER=''
  undo
  [ "$_tip" = "$HEAD" ] || { say "git commit failed, and $BRANCH moved to $_tip during it; that is another commit, or this one with a message that a hook changed"; end 4; }
  failed "git commit failed"
fi
made() { say "committed $NEW, but $1"; end 4; }
_b=$(git symbolic-ref -q HEAD) || _b="no branch"
[ "$_b" = "refs/heads/$BRANCH" ] || made "on ${_b#refs/heads/}, not on $BRANCH"
_c=$(git rev-parse -q --verify "$NEW^") || _c=none
[ "$_c" = "$HEAD" ] || made "its parent is $_c, not $HEAD: $BRANCH moved before it"
[ "$_tip" = "$NEW" ] || made "$BRANCH moved on to $_tip after it"
git diff --name-only --no-renames -z "$HEAD" "$NEW" > "$T/raw" || made "git cannot say what it holds"
tr '\000' '\n' < "$T/raw" > "$T/holds"
_other=$(beyond "$T/staged" "$T/holds")
[ -z "$_other" ] || made "without $_other, which a hook or another process took out"
_other=$(beyond "$T/holds" "$T/want")
[ -z "$_other" ] || say "the commit also holds, added by a hook: $_other"
echo "$NEW"
if ! { awk -v new="$NEW" '$1 == "head" { print "head " new; next } { print }' "$RECORD" > "$T/record" &&
  cat "$T/record" > "$RECORD"; } 2> "$T/err"; then
  cat "$T/err" >&2
  say "committed $NEW, but the record $RECORD could not be written"
  end 4
fi
