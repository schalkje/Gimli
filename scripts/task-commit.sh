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

say() { echo "$PROG: $1" >&2; }
refuse() { say "$1; nothing committed"; exit 1; }
broken() { say "$1; nothing committed"; exit 3; }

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
for _id in $IDS; do
  case ${_id#T} in
    "$_id"|''|*[!0-9]*) say "a task is T<n>, got '$_id'"; exit 2 ;;
  esac
done
[ -r "$RECORD" ] || { say "cannot read the record $RECORD"; exit 2; }
[ -z "$ATTR" ] || [ -r "$ATTR" ] || { say "cannot read $ATTR"; exit 2; }

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
trap 'exit 3' HUP INT TERM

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
  exit 2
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
    *) say "unknown line in the record: $_key $_rest"; exit 2 ;;
  esac
done < "$RECORD"
if [ -z "$TREE" ] || [ -z "$BRANCH" ] || [ -z "$HEAD" ] || [ -z "$REMOTE" ]; then
  say "the record needs a worktree, branch, head and remote line"
  exit 2
fi
RECORD=$(cd "$(dirname "$RECORD")" && pwd)/$(basename "$RECORD")

TOP=$(git rev-parse --show-toplevel) || broken "not in a git worktree"
[ "$TOP" -ef "$TREE" ] || refuse "this is $TOP, not the change's worktree $TREE"
cd "$TOP"
[ -f "$TASKS" ] || { say "no file $TASKS"; exit 2; }

# Names come NUL-ended from git, so that none is quoted. unstaged: what the
# working tree has beyond the index, untracked files included.
staged() { git diff --cached --name-only --no-renames -z | tr '\000' '\n'; }
unstaged() {
  { git diff --name-only --no-renames -z; git ls-files -o --exclude-standard -z; } | tr '\000' '\n'
}

# only_wanted <list> <what it holds>: refuse a path that is not the task's.
only_wanted() {
  _other=$(awk -v want="$T/want" '
    BEGIN { while ((getline p < want) > 0) W[p] = 1 }
    !($0 in W) { printf "%s%s", (n++ ? ", " : ""), $0 }' "$1")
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
  exit 5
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
  exit 5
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
  *) cat "$T/err" >&2; say "git cannot compare $TASKS; is it a file of this worktree?"; exit 2 ;;
esac
# An index entry that a call before this one could not take back.
git diff --cached --quiet -- "$TASKS" || attempt git reset -q -- "$TASKS" || failed "cannot unstage $TASKS"
: > "$T/want"
for _p in "$@"; do
  [ "$_p" != "$TASKS" ] || { say "$TASKS is no path of the task; the script adds it"; exit 2; }
  case $_p in
    *"$NL"*) say "a path has a line break in its name"; exit 2 ;;
  esac
  printf '%s\n' "$_p" >> "$T/want"
done
staged > "$T/staged"
only_wanted "$T/staged" staged
# below_link <path>: true when a folder of the path is a link now, so that git
# has no such file any more.
below_link() {
  _d=$(dirname -- "$1")
  while [ "$_d" != . ] && [ "$_d" != / ]; do
    [ ! -L "$_d" ] || return 0
    _d=$(dirname -- "$_d")
  done
  return 1
}
for _p in "$@"; do
  if below_link "$_p"; then
    attempt git --literal-pathspecs rm -q --cached --ignore-unmatch -- "$_p" || failed "cannot stage $_p"
    continue
  fi
  # A deletion that is staged already is in neither the tree nor the index.
  # A link counts also when its target is not there.
  if [ -e "$_p" ] || [ -L "$_p" ] || [ -n "$(git --literal-pathspecs ls-files -- "$_p")" ]; then
    attempt git --literal-pathspecs add -A -- "$_p" || failed "cannot stage $_p"
  fi
done
staged > "$T/staged"
while IFS= read -r _p; do
  grep -qxF -- "$_p" "$T/staged" || refuse "nothing changed at $_p, or it is no single file"
done < "$T/want"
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
if [ $# -eq 0 ] && cmp -s "$T/tasks" "$T/tasks.was"; then refuse "already $STATUS in $TASKS: $IDS"; fi

# --- The commit. ---

# From here on a signal is noted and no more: the shell handles it once git is
# done, and the lines below then say what became of the commit.
trap ':' HUP INT TERM
if ! { cat "$T/tasks" > "$TASKS"; } 2> "$T/err"; then
  cat "$T/err" >&2
  undo
  broken "cannot write $TASKS"
fi
if ! attempt git --literal-pathspecs add -- "$TASKS"; then
  undo
  failed "cannot stage $TASKS"
fi
# Another process may have staged a file since the first check. What is in the
# index now is the tree of the commit, by which it is recognised below.
printf '%s\n' "$TASKS" >> "$T/want"
staged > "$T/staged"
if ! (only_wanted "$T/staged" staged); then undo; exit 1; fi
CONTENT=$(git write-tree 2> "$T/err") || { undo; failed "git write-tree failed"; }
# commit: a try may come after a wait for the index, so each one starts with the
# refs.
commit() {
  if ! (check_refs); then : > "$T/moved"; return 1; fi
  git commit -q -F "$T/message" >&2
}
_rc=0
attempt commit || _rc=$?
cat "$T/err" >&2
if [ -e "$T/moved" ]; then undo; exit 1; fi

# The new commit: the first one with that content. git fails also after it made one,
# for example when it cannot write the index or is stopped in a later hook. A
# hook may change the content; then git's success says that the tip is it. When
# git failed, someone else may have committed the same content: the message
# decides.
NEW=$(git log --format='%H %T' "$HEAD..HEAD" | awk -v tree="$CONTENT" '$2 == tree { c = $1 } END { print c }')
if [ "$_rc" -eq 0 ]; then
  [ -n "$NEW" ] || NEW=$(git rev-parse HEAD)
elif [ -n "$NEW" ]; then
  git log -1 --format=%B "$NEW" > "$T/theirs"
  grep -E '^(Routed: |Refs #)' "$T/message" > "$T/lines"
  while IFS= read -r _l; do
    grep -qxF -- "$_l" "$T/theirs" || NEW=''
  done < "$T/lines"
fi
_tip=$(git rev-parse HEAD)
if [ -z "$NEW" ]; then
  undo
  [ "$_tip" = "$HEAD" ] || { say "git commit failed, nothing committed, but $BRANCH moved to $_tip during it"; exit 4; }
  failed "git commit failed"
fi
made() { say "committed $NEW, but $1"; exit 4; }
_b=$(git symbolic-ref -q HEAD) || _b="no branch"
[ "$_b" = "refs/heads/$BRANCH" ] || made "on ${_b#refs/heads/}, not on $BRANCH"
_c=$(git rev-parse -q --verify "$NEW^") || _c=none
[ "$_c" = "$HEAD" ] || made "its parent is $_c, not $HEAD: $BRANCH moved before it"
[ "$_tip" = "$NEW" ] || made "$BRANCH moved on to $_tip after it"
git diff --name-only --no-renames -z "$HEAD" "$NEW" | tr '\000' '\n' > "$T/staged"
_other=$(awk -v want="$T/want" '
  BEGIN { while ((getline p < want) > 0) W[p] = 1 }
  !($0 in W) { printf "%s%s", (n++ ? ", " : ""), $0 }' "$T/staged")
[ -z "$_other" ] || say "the commit also holds, added by a hook: $_other"
echo "$NEW"
if ! { awk -v new="$NEW" '$1 == "head" { print "head " new; next } { print }' "$RECORD" > "$T/record" &&
  cat "$T/record" > "$RECORD"; } 2> "$T/err"; then
  cat "$T/err" >&2
  say "committed $NEW, but the record $RECORD could not be written"
  exit 4
fi
