#!/usr/bin/env sh
# Test task-commit.sh, which commits one task of a change folder for Build.
#
#   sh scripts/tests/task_commit_test.sh
#
# Every case has its own small repository in a temporary directory, with an
# origin on disk, the change's worktree and one stream worktree; the cases run
# side by side. The script does what Build must do for ROUTE-3.2 of the task
# routing spec; that Build calls it is a run's evidence, so the lines name no
# ID. The trigger text is built from parts. Prints one line per case and a
# summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../task-commit.sh

TOP=$(mktemp -d) || exit 1
trap 'rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM

GIT_CONFIG_GLOBAL=$TOP/gitconfig
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n[advice]\n\tdetachedHead = false\n' > "$TOP/gitconfig"

TASKS=docs/tasks.md
cat > "$TOP/base.md" <<'EOT'
# Tasks

### T1: First

- **Stream:** A
- **Status:** todo

```markdown
### T1: Example
- **Status:** todo
```

### T10: Tenth

- **Stream:** B
- **Status:** todo

### T2: Second

- **Stream:** B
- **Status:** done
EOT

# setup: the repositories of one case, and its record.
setup() {
  git init -q "$T/seed"
  mkdir "$T/seed/docs"
  cat "$TOP/base.md" > "$T/seed/$TASKS"
  echo a > "$T/seed/a.txt"
  echo old > "$T/seed/old.txt"
  git -C "$T/seed" add -A
  git -C "$T/seed" commit -q -m seed
  git -C "$T/seed" branch feature/x
  git clone -q --bare "$T/seed" "$T/origin.git"
  git clone -q "$T/origin.git" "$T/main"
  git -C "$T/main" worktree add -q "$T/change tree" feature/x 2> /dev/null
  git -C "$T/main" worktree add -q --detach "$T/stream b" feature/x 2> /dev/null
  cd "$T/change tree" || exit 1
  START=$(git rev-parse HEAD)
  printf 'worktree %s\nbranch feature/x\nhead %s\nremote %s\nstream %s %s\n' \
    "$T/change tree" "$START" "$START" "$START" "$T/stream b" > "$T/record"
  cat "$T/record" > "$T/record.was"
  printf 'Co-Authored-By: Someone <s@example.invalid>\n' > "$T/attribution"
  echo b >> a.txt
  echo new > "docs/new file.md"
}

run() {
  sh "$SCRIPT" --record "$T/record" --tasks "$TASKS" --issue 7 --attribution "$T/attribution" "$@" \
    > "$T/out" 2> "$T/err"
  RC=$?
}
# done_t1 <path>...: the usual call. both: with the two files setup changed.
done_t1() { run --task T1 --status done --subject "Do the first" --routed "gimli:docs sonnet low" -- "$@"; }
both() { done_t1 a.txt "docs/new file.md"; }

report() { # <description> <status>
  if [ "$2" -eq 0 ]; then echo "ok task_commit: $1"; return; fi
  echo "FAIL task_commit: $1"
  echo "  status $RC: $(cat "$T/out" "$T/err")"
  git log --oneline -3 | sed 's/^/  /'
}
# refused <description> <status> <words>: that status and those words, no
# commit, the status in tasks.md and the record as they were.
refused() {
  [ "$RC" -eq "$2" ] && grep -qF -- "$3" "$T/err" && [ ! -s "$T/out" ] &&
    [ "$(git log --format=%s -1)" = "${HEADLINE:-seed}" ] && cmp -s "$TASKS" "${WAS:-$TOP/base.md}" &&
    cmp -s "$T/record" "$T/record.was"
  report "$1" $?
}

# ------------------------------------------------- the cases

case_commit() {
  done_t1 a.txt "docs/new file.md"
  _new=$(git rev-parse HEAD)
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$_new" ] && [ "$(git rev-parse HEAD^)" = "$START" ] &&
    [ "$(git show --format= --name-only HEAD | tr '\n' '|')" = "a.txt|docs/new file.md|$TASKS|" ] &&
    [ -z "$(git status --porcelain)" ]
  report "the paths and tasks.md in one commit, whose hash is printed" $?
  git log -1 --format=%B > "$T/message"
  printf 'Do the first\n\nRouted: gimli:docs sonnet low\nRefs #7\n\nCo-Authored-By: Someone <s@example.invalid>\n\n' > "$T/want"
  cmp -s "$T/message" "$T/want"
  report "the message has the Routed, Refs and attribution lines" $?
  awk '!n && /Status:.. todo/ { sub(/todo/, "done"); n = 1 } { print }' "$TOP/base.md" > "$T/want"
  cmp -s "$TASKS" "$T/want"
  report "only the status of T1 changes, not T10 or the example in a fence" $?
  sed "s/^head .*/head $_new/" "$T/record.was" > "$T/want"
  cmp -s "$T/record" "$T/want"
  report "the record has the new head, and nothing else changes in it" $?
}

case_next() {
  both
  rm -f old.txt
  git rm -q --cached old.txt
  run --task T10 --status done --subject "Tenth" --routed "gimli:docs opus low" \
    --escalated-from "gimli:docs sonnet low" --fixed-by-build -- old.txt
  [ "$RC" -eq 0 ] && [ "$(git show --format= --name-status HEAD | tr '\t\n' ' |')" = "M $TASKS|D old.txt|" ] &&
    git log -1 --format=%B | tr '\n' '|' | grep -qF 'Routed: gimli:docs opus low|Fixed-by: build|Escalated-from: gimli:docs sonnet low|Refs #7|'
  report "a second task from the updated record, with a deletion that was staged already" $?
}

case_status() {
  git checkout -q -- a.txt
  rm "docs/new file.md"
  run --task T1,T10 --status deferred --subject "Defer two"
  [ "$RC" -eq 0 ] && [ "$(git show --format= --name-only HEAD)" = "$TASKS" ] &&
    [ "$(grep -c 'Status:.. deferred' "$TASKS")" -eq 2 ] && ! git log -1 --format=%B | grep -q Routed
  report "two deferred tasks in one commit with only their status" $?
}

case_crlf() {
  awk '{ printf "%s\r\n", $0 }' "$TOP/base.md" > "$TASKS"
  git add "$TASKS"; git commit -q -m crlf
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  both
  [ "$RC" -eq 0 ] && [ "$(tr -cd '\r' < "$TASKS" | wc -c)" -eq "$(grep -c '' "$TASKS")" ] &&
    [ "$(git show --format= --numstat HEAD -- "$TASKS" | cut -f 1,2 | tr '\t' ' ')" = "1 1" ]
  report "a tasks.md with CRLF keeps it" $?
}

case_branch() {
  git commit -q --allow-empty -m moved
  HEADLINE=moved
  both
  refused "the change branch moved" 1 'feature/x moved'
}
case_switched() {
  git switch -q -c other
  both
  refused "the change's worktree is on another branch" 1 'is on other'
}
case_remote() {
  git -C "$T/seed" commit -q --allow-empty -m elsewhere
  git -C "$T/seed" push -q "$T/origin.git" main:feature/x
  both
  refused "origin's copy moved" 1 'origin/feature/x moved'
}
case_unpushed() {
  git --git-dir="$T/origin.git" update-ref -d refs/heads/feature/x
  git update-ref -d refs/remotes/origin/feature/x
  sed 's/^remote .*/remote none/' "$T/record.was" > "$T/record"
  both
  [ "$RC" -eq 0 ]
  report "a branch that is not on origin, recorded as none" $?
}
case_stream() {
  git -C "$T/stream b" commit -q --allow-empty -m stray
  both
  refused "a stream worktree moved" 1 "$T/stream b moved"
}
case_onbranch() {
  git -C "$T/stream b" switch -q -c stray
  both
  refused "a stream worktree on a branch, at the recorded commit" 1 'is on the branch stray'
}
case_staged() {
  git add -A
  done_t1 a.txt
  refused "a staged path outside the list" 1 'not a path of the task: docs/new file.md'
}
case_nothing() {
  done_t1 a.txt "docs/new file.md" old.txt
  refused "a path the task did not change" 1 'nothing changed at old.txt'
}
case_absolute() {
  done_t1 "$(git rev-parse --show-toplevel)/a.txt" "docs/new file.md"
  refused "an absolute path" 2 'relative to the worktree'
  done_t1 C:/x/a.txt "docs/new file.md"
  refused "an absolute path with a drive" 2 'relative to the worktree'
}
case_forms() {
  _t=$TASKS
  TASKS=./$_t
  both
  TASKS=$_t
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ]
  report "tasks.md given with ./" $?
  echo c >> a.txt
  TASKS=$(git rev-parse --show-toplevel)/$_t
  done_t1 a.txt
  TASKS=$_t
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ]
  report "tasks.md given as an absolute path, and a task that is done already" $?
  hook post-commit 'kill -KILL "$PPID"'
  echo d >> a.txt
  done_t1 a.txt
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ]
  report "an error after the commit of a task that is done already" $?
}
# broken_git <words> <status>: a git that ends so for a call with those words.
broken_git() {
  mkdir "$T/bin"
  printf '#!/bin/sh\ncase "$*" in *"%s"*) echo "fatal: x" >&2; exit %s ;; esac\nexec "%s" "$@"\n' "$1" "$2" "$(command -v git)" > "$T/bin/git"
  chmod +x "$T/bin/git"
}
case_blind() {
  broken_git "diff --cached --name-only" 128
  PATH=$T/bin:$PATH both
  refused "a git that cannot list what is staged" 3 'cannot list the changes'
}
case_ignored() {
  mkdir out
  echo x > out/f; echo out/ > .gitignore
  git add -f out/f .gitignore; git commit -q -m ignored
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  echo y >> out/f
  done_t1 a.txt "docs/new file.md" out/f
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ] && [ "$(git show HEAD:out/f | tail -n 1)" = y ]
  report "a tracked file in an ignored folder" $?
}
case_endings() {
  git config core.autocrlf true
  rm old.txt; git checkout -q -- old.txt
  echo old > old.txt
  [ -n "$(git status --porcelain -- old.txt)" ] || { report "the fixture: git status lists the file" 1; return; }
  done_t1 a.txt "docs/new file.md" old.txt
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ] && grep -qF 'only the line endings changed' "$T/err" &&
    [ -z "$(git diff HEAD^ HEAD -- old.txt)" ]
  report "a file of which only the line endings changed" $?
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record" > "$T/record.was"
  rm old.txt; git checkout -q -- old.txt
  echo old > old.txt
  done_t1 old.txt
  [ "$RC" -eq 1 ] && grep -qF 'already done' "$T/err" && cmp -s "$T/record" "$T/record.was"
  report "nothing but line endings for a task that is done already" $?
}
case_empty() {
  run --task , --status done --subject S --routed r -- a.txt "docs/new file.md"
  refused "a list without a task" 2 'no task in --task'
}
case_hidden() {
  echo docs/ > .gitignore
  git add .gitignore; git commit -q -m ignored
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  done_t1 a.txt
  [ "$RC" -eq 0 ] && git show HEAD:docs/tasks.md | grep -q 'Status:.. done'
  report "a tasks.md in an ignored folder" $?
}
case_mixed() {
  git config core.autocrlf true
  printf 'old\r\nmore\r\n' > old.txt
  git add old.txt
  printf 'old\nmore\n' > old.txt
  done_t1 a.txt "docs/new file.md" old.txt
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ] && [ "$(git show HEAD:old.txt | wc -l)" -eq 2 ]
  report "a staged change whose file then got other line endings" $?
}
case_taken() {
  # Someone empties the index entry right before tasks.md is staged.
  mkdir "$T/bin"
  printf '#!/bin/sh\ncase "$*" in *"add -f -- "*) "%s" reset -q -- a.txt ;; esac\nexec "%s" "$@"\n' "$(command -v git)" "$(command -v git)" > "$T/bin/git"
  chmod +x "$T/bin/git"
  PATH=$T/bin:$PATH both
  refused "a file of the task that is taken out before the commit" 1 'took out of the index: a.txt'
}
case_early() {
  mkdir "$T/bin"
  printf '#!/bin/sh\nexit 1\n' > "$T/bin/cp"
  chmod +x "$T/bin/cp"
  PATH=$T/bin:$PATH both
  refused "an unexpected error before the commit" 3 'nothing committed'
}
case_lost() {
  broken_git stripspace 1
  PATH=$T/bin:$PATH both
  [ "$RC" -eq 4 ] && grep -qF "look at $(git rev-parse HEAD) for the commit" "$T/err" && [ "$(git rev-parse HEAD^)" = "$START" ]
  report "an unexpected error after the commit is not a refusal" $?
}
case_many() {
  # One git call for all: this ends in seconds, also where a process is slow.
  mkdir -p many/deep/er
  _i=0
  set -- a.txt "docs/new file.md" old.txt
  while [ "$_i" -lt 150 ]; do
    echo "$_i" > "many/deep/er/$_i.txt"
    set -- "$@" "many/deep/er/$_i.txt"
    _i=$((_i + 1))
  done
  rm old.txt
  # git add for one path makes one trace line, so the calls can be counted.
  GIT_TRACE=$T/trace; export GIT_TRACE
  done_t1 "$@"
  unset GIT_TRACE
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ] && [ "$(grep -c 'built-in: git' "$T/trace")" -lt 60 ]
  report "150 files, with a number of git calls that does not grow with them" $?
}
case_foreign() {
  # A deferral has no Routed line; another commit for the issue moves the branch.
  git checkout -q -- a.txt; rm "docs/new file.md"
  hook pre-commit '[ -z "${INNER:-}" ] || exit 0; c=$(printf "other\n\nRefs #7\n" | git commit-tree -p HEAD "HEAD^{tree}"); git update-ref refs/heads/feature/x "$c"'
  run --task T1 --status deferred --subject "Defer one"
  [ "$RC" -eq 4 ] && [ ! -s "$T/out" ] && grep -qF 'git commit failed, and feature/x moved to' "$T/err" &&
    cmp -s "$T/record" "$T/record.was" && [ -z "$(git status --porcelain)" ]
  report "someone else's commit for the issue is not taken for a deferral" $?
}
case_folder() {
  done_t1 a.txt docs
  refused "a folder instead of its files" 1 'is no single file'
}
case_tasks() {
  echo x >> "$TASKS"
  cat "$TASKS" > "$T/was"
  WAS=$T/was
  both
  refused "a tasks.md with changes of its own" 1 'changes of its own'
}
case_already() {
  mv a.txt "docs/new file.md" "$T"
  git checkout -q -- a.txt
  run --task T2 --status done --subject S --routed r
  refused "a task that has the status already, with no path" 1 'already done in'
  mv "$T/a.txt" .
  mv "$T/new file.md" docs
  run --task T2 --status done --subject "Do it again" --routed r -- a.txt "docs/new file.md"
  [ "$RC" -eq 0 ] && [ "$(git show --format= --name-only HEAD | tr '\n' '|')" = "a.txt|docs/new file.md|" ]
  report "a done task that was changed again: its paths, and tasks.md as it was" $?
}
case_unknown() {
  run --task T3 --status done --subject S --routed r -- a.txt "docs/new file.md"
  refused "a task that is not there" 1 'T3 has no Status line'
}
case_elsewhere() {
  cd "$T/main" || exit 1
  both
  refused "another worktree than the recorded one" 1 "not the change's worktree"
}
case_hook() {
  printf '#!/bin/sh\necho no >&2\nexit 1\n' > "$T/main/.git/hooks/pre-commit"
  chmod +x "$T/main/.git/hooks/pre-commit"
  both
  refused "a hook that rejects the commit" 3 'git commit failed'
}
case_race() {
  # The hook stands in for someone who commits between the check and the commit.
  printf '#!/bin/sh\n[ -z "${INNER:-}" ] || exit 0\nINNER=1 git commit-tree -p HEAD -m race "HEAD^{tree}" > "%s"\ngit update-ref refs/heads/feature/x "$(cat "%s")"\n' "$T/race" "$T/race" > "$T/main/.git/hooks/prepare-commit-msg"
  chmod +x "$T/main/.git/hooks/prepare-commit-msg"
  both
  # git may see the move itself and refuse; either way it is not reported as done.
  { [ "$RC" -eq 4 ] || [ "$RC" -eq 3 ]; } && [ ! -s "$T/out" ] && cmp -s "$T/record" "$T/record.was"
  report "a branch that moves during the commit is never reported as committed" $?
}
case_record() {
  # The hook puts a folder where the record was, so it cannot be written.
  printf '#!/bin/sh\nrm -f "%s"\nmkdir "%s"\n' "$T/record" "$T/record" > "$T/main/.git/hooks/post-commit"
  chmod +x "$T/main/.git/hooks/post-commit"
  both
  [ "$RC" -eq 4 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ] && [ "$(git rev-parse HEAD^)" = "$START" ] &&
    grep -qF 'could not be written' "$T/err"
  report "a commit whose record cannot be written is reported with its hash" $?
}
case_usage() {
  run --task T1 --status done --subject S -- a.txt
  refused "a done task without its route" 2 'needs --routed'
  run --task T1 --status deferred --subject S -- a.txt
  refused "a deferred task with a path" 2 'keeps no path'
  run --task 1 --status deferred --subject S
  refused "a task ID without T" 2 'a task is T<n>'
  _at='@'
  run --task T1 --status deferred --subject "ask ${_at}Claude"
  refused "a message with the trigger" 2 'at-sign'
}

case_unlisted() {
  done_t1 a.txt
  refused "a changed file that is not in the list" 1 'changed, but not a path of the task: docs/new file.md'
}
case_pattern() {
  # The name of the first file is a pattern that matches the second.
  echo x > "[a].txt"
  done_t1 "[a].txt" "docs/new file.md"
  refused "a name that is a pattern stages no other file" 1 'changed, but not a path of the task: a.txt'
}
case_quoted() {
  _q='we"ird\.txt'
  # Windows has no such names.
  { echo x > "$_q"; } 2> /dev/null && [ "$(git ls-files -o -z | tr -cd '"\\' | wc -c)" -ge 2 ] || return 0
  done_t1 a.txt "docs/new file.md" "$_q"
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ]
  report "a name that git quotes" $?
}
case_link() {
  # Windows may refuse to make one.
  { ln -s not-there link && [ -L link ]; } 2> /dev/null || return 0
  done_t1 a.txt "docs/new file.md" link
  [ "$RC" -eq 0 ] && [ "$(git ls-tree HEAD link | cut -d ' ' -f 1)" = 120000 ]
  report "a link whose target is not there" $?
}
case_again() {
  git checkout -q -- a.txt
  rm "docs/new file.md"
  run --task T1 --status deferred --subject "Defer one"
  run --task T10,T1 --status deferred --subject "Defer the other"
  [ "$RC" -eq 0 ] && [ "$(grep -c 'Status:.. deferred' "$TASKS")" -eq 2 ]
  report "a deferral that names a task deferred before" $?
}
case_fence() {
  awk '{ print } /^### T10: / { print "\n```\n### T9: Example\n~~~\n```" } /^### T2: / { print "\n## Notes\n" }' "$TOP/base.md" > "$TASKS"
  git add "$TASKS"; git commit -q -m fence
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  run --task T10 --status done --subject Tenth --routed r -- a.txt "docs/new file.md"
  [ "$RC" -eq 0 ]
  report "a heading in a fence does not end the task" $?
  cat "$T/record" > "$T/record.was"
  cat "$TASKS" > "$T/was"
  WAS=$T/was HEADLINE=Tenth
  run --task T2 --status deferred --subject S
  refused "a level-2 heading ends the task" 1 'T2 has no Status line'
}
case_lock() {
  # The hook of the fetch stands in for another git process that takes the lock.
  git config core.fsmonitor false
  _lock=$(git rev-parse --git-path index.lock)
  printf '#!/bin/sh\n: > "%s"\n' "$_lock" > "$T/main/.git/hooks/reference-transaction"
  chmod +x "$T/main/.git/hooks/reference-transaction"
  git -C "$T/seed" push -q "$T/origin.git" main:refs/heads/elsewhere
  both
  rm -f "$_lock"
  refused "an index that stays locked" 5 'the index is locked'
}
case_stray() {
  # The hook of the fetch stands in for another agent that stages a file then.
  printf '#!/bin/sh\n[ ! -e stray.txt ] || exit 0\n: > stray.txt\ngit add stray.txt\n' > "$T/main/.git/hooks/reference-transaction"
  chmod +x "$T/main/.git/hooks/reference-transaction"
  git -C "$T/seed" push -q "$T/origin.git" main:refs/heads/elsewhere
  both
  refused "a file staged by another process during the fetch" 1 'not a path of the task: stray.txt'
}
# hook <name> <body>: a hook that git runs for the change's worktree.
hook() { printf '#!/bin/sh\n%s\n' "$2" > "$T/main/.git/hooks/$1"; chmod +x "$T/main/.git/hooks/$1"; }
# made <description> <words>: exit 4, naming the task's own commit.
made() {
  _own=$(git log --format='%H %s' | awk '/Do the first/ { print $1 }')
  [ "$RC" -eq 4 ] && [ -n "$_own" ] && grep -qF "committed $_own, but" "$T/err" && grep -qF -- "$2" "$T/err" &&
    [ ! -s "$T/out" ] && cmp -s "$T/record" "$T/record.was"
  report "$1" $?
}
case_slipped() {
  hook pre-commit ': > made.txt; git add made.txt'
  both
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ] && grep -qx "head $(git rev-parse HEAD)" "$T/record" &&
    grep -qF 'added by a hook: made.txt' "$T/err"
  report "a file that a hook adds to the commit is named" $?
}
case_waited() {
  # git finds the index locked at the commit; the script does not wait there.
  hook pre-commit 'echo "index.lock: File exists" >&2; exit 1'
  both
  refused "an index that is locked at the commit" 5 'git commit failed: the index is locked'
  rm "$T/main/.git/hooks/pre-commit"
  both
  [ "$RC" -eq 0 ]
  report "the same call after that" $?
}
case_dropped() {
  hook pre-commit 'git reset -q -- a.txt'
  both
  made "a commit without a file of the task" 'without a.txt'
}
case_formatted() {
  # A hook changes the content, and git is stopped after it made the commit.
  hook pre-commit ': > made.txt; git add made.txt'
  hook post-commit 'kill -KILL "$PPID"'
  both
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ]
  report "a commit that a hook changed, and an error after it" $?
}
case_same() {
  # Someone commits what the script staged; its own commit then has nothing.
  hook pre-commit '[ -z "${INNER:-}" ] || exit 0; INNER=1 git commit -q -m foreign'
  both
  [ "$RC" -eq 4 ] && [ ! -s "$T/out" ] && grep -qF 'git commit failed, and feature/x moved to' "$T/err" && cmp -s "$T/record" "$T/record.was"
  report "someone else's commit of the same content is not taken for the task's" $?
}
case_swap() {
  mkdir d e
  echo x > d/x
  git add d; git commit -q -m folder
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  mv d/x e/x; rmdir d
  # Windows may refuse to make a link.
  { ln -s e d && [ -L d ]; } 2> /dev/null || return 0
  done_t1 a.txt "docs/new file.md" d/x d e/x
  [ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ]
  report "a folder replaced by a link" $?
}
case_ontop() {
  hook post-commit '[ -z "${INNER:-}" ] || exit 0; INNER=1 git commit -q --allow-empty -m "on top"'
  both
  made "someone else's commit right after it" 'moved on to'
}
case_trimmed() {
  hook post-commit 'kill -KILL "$PPID"'
  run --task T1 --status done --subject " Do  it " --routed r -- a.txt "docs/new file.md"
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ]
  report "a subject that git trims, and an error after the commit" $?
}
case_tag() {
  git tag feature/x
  both
  [ "$RC" -eq 0 ]
  report "a tag with the name of the branch" $?
}
case_unlock() {
  _lock=$(git rev-parse --git-path index.lock)
  : > "$_lock"
  { sleep 1; rm -f "$_lock"; } &
  both
  wait
  [ "$RC" -eq 0 ]
  report "an index that is locked for a moment" $?
}
case_late() {
  # The commit is made, and then git is stopped in the hook that runs after it.
  printf '#!/bin/sh\nkill -KILL "$PPID"\n' > "$T/main/.git/hooks/post-commit"
  chmod +x "$T/main/.git/hooks/post-commit"
  both
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ] && [ "$(git rev-parse HEAD^)" = "$START" ] &&
    grep -qx "head $(git rev-parse HEAD)" "$T/record"
  report "an error of git after the commit was made" $?
}
case_outside() {
  cp "$TASKS" "$T/elsewhere.md"
  sh "$SCRIPT" --record "$T/record" --tasks "$T/elsewhere.md" --issue 7 --task T1 --status done \
    --subject S --routed r -- a.txt "docs/new file.md" > "$T/out" 2> "$T/err"
  RC=$?
  refused "a tasks.md outside the worktree" 2 'not a tracked file of this worktree'
}
case_tight() {
  sed 's/^- \*\*Status:\*\* todo/- **Status:**todo/' "$TOP/base.md" > "$TASKS"
  git add "$TASKS"; git commit -q -m tight
  sed "s/^head .*/head $(git rev-parse HEAD)/" "$T/record.was" > "$T/record"
  both
  [ "$RC" -eq 0 ] && grep -qx -- '- \*\*Status:\*\* done' "$TASKS"
  report "a Status line without a space, which tasks.sh accepts" $?
}
case_fetch() {
  mv "$T/origin.git" "$T/gone.git"
  both
  refused "an origin that cannot be fetched" 5 'git fetch failed three times'
}
case_signal() {
  printf '#!/bin/sh\n: > "%s"\nsleep 3\n' "$T/started" > "$T/main/.git/hooks/pre-commit"
  chmod +x "$T/main/.git/hooks/pre-commit"
  sh "$SCRIPT" --record "$T/record" --tasks "$TASKS" --issue 7 --task T1 --status done \
    --subject "Do the first" --routed r -- a.txt "docs/new file.md" > "$T/out" 2> "$T/err" &
  _pid=$!
  _i=0
  while [ ! -f "$T/started" ] && [ "$_i" -lt 60 ]; do sleep 1; _i=$((_i + 1)); done
  kill -TERM "$_pid"
  wait "$_pid"
  RC=$?
  [ "$RC" -eq 0 ] && [ "$(cat "$T/out")" = "$(git rev-parse HEAD)" ] &&
    grep -qx "head $(git rev-parse HEAD)" "$T/record" && [ "$(git rev-parse HEAD^)" = "$START" ]
  report "a signal during the commit: the commit is reported and recorded" $?
}

CASES="commit next status crlf branch switched remote unpushed stream onbranch staged nothing absolute forms blind ignored endings empty hidden mixed taken early lost many foreign folder tasks already unknown elsewhere hook race record usage unlisted pattern quoted link again fence lock stray slipped waited dropped formatted same swap ontop trimmed tag unlock late outside tight fetch signal"
_n=0
for _c in $CASES; do
  (
    T=$TOP/$_c
    mkdir "$T"
    setup
    case_$_c
    echo done > "$T/finished"
  ) > "$TOP/$_c.out" 2>&1 &
  _n=$((_n + 1))
  # At most six at once.
  [ $((_n % 6)) -ne 0 ] || wait
done
wait

for _c in $CASES; do
  cat "$TOP/$_c.out"
  [ -f "$TOP/$_c/finished" ] || echo "FAIL task_commit: the case $_c stopped early"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(grep -c '^ok ' "$TOP/all")
FAIL=$(grep -c '^FAIL ' "$TOP/all")
echo "task_commit_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
