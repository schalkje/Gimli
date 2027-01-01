#!/usr/bin/env sh
# Test skill_trial.sh, which tries a skill on a fixture issue and cleans up.
#
#   sh scripts/tests/skill_trial_test.sh
#
# gh and claude are stand-ins, and origin is a git repository on disk, so nothing
# reaches GitHub and no model runs. The stand-in for gh does not apply the --jq
# filters: it prints what they should give. The cases run in groups side by side, each
# with an origin of its own. No spec has a scenario for this script, so the lines
# name no ID. Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/skill_trial.sh
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)

TOP=$(mktemp -d) || exit 1
TOP=$(cd "$TOP" && pwd -P)
trap 'rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$TOP/bin"

GIT_CONFIG_GLOBAL=$TOP/gitconfig
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n' > "$TOP/gitconfig"

# gh: $STUB/log has every call; an open pull request is a line in $STUB/prs.
cat > "$TOP/bin/gh" <<'STUB'
#!/bin/sh
file='' filter='' prev=''
for a in "$@"; do
  case $prev in --body-file) file=$a ;; --jq) filter=$a ;; esac
  prev=$a
done
echo "$*" | head -n 1 >> "$STUB/log"
case "$1 $2" in
  "issue create")
    cat "$file" > "$STUB/issue.body"
    [ ! -f "$STUB/nonumber" ] || exit 1
    echo https://github.com/o/r/issues/41 ;;
  "issue comment") [ -z "$file" ] || cat "$file" >> "$STUB/comments" ;;
  "issue view") case $filter in (*state*) echo "OPEN " ;; (*) echo ;; esac ;;
  "issue list") echo 41 ;;
  "pr list") case "$*" in *"--state merged"*) cat "$STUB/merged" 2> /dev/null; exit 0 ;; esac
    [ ! -f "$STUB/prs" ] || while read -r n b; do
      echo "$n $(git ls-remote origin "refs/heads/$b" < /dev/null | cut -f1) $b"
    done < "$STUB/prs" ;;
esac
exit 0
STUB

# claude: notes how it was called, then does what $STUB/act says.
cat > "$TOP/bin/claude" <<'STUB'
#!/bin/sh
printf '%s\n' "$@" > "$STUB/args"
cat > "$STUB/prompt"
pwd -P > "$STUB/cwd"
[ ! -f "$STUB/events" ] || cat "$STUB/events"
. "$STUB/act"
STUB
chmod 755 "$TOP/bin/gh" "$TOP/bin/claude"
PATH="$TOP/bin:$PATH"
export PATH

git init -q "$TOP/seed"
echo x > "$TOP/seed/a.md"
git -C "$TOP/seed" add -A
git -C "$TOP/seed" commit -q -m seed

report() { # <description> <status>
  if [ "$2" -eq 0 ]; then
    echo "ok skill_trial: $1"
  else
    echo "FAIL skill_trial: $1"
    echo "  status $RC, output:"
    sed 's/^/  | /' "$T/out" "$T/err"
  fi
}
# fresh: a new origin, clone and stand-in state.
fresh() {
  rm -rf "$T/origin.git" "$T/clone" "$T/stub" "$T/keep"
  git clone -q --bare "$TOP/seed" "$T/origin.git"
  git clone -q "$T/origin.git" "$T/clone"
  mkdir "$T/stub" "$T/keep"
  : > "$STUB/act"
  : > "$STUB/log"
  printf '### Goal\n\nTry it.\n' > "$T/body"
  cd "$T/clone" || exit 1
}
run() { # [<option>...]
  sh "$SCRIPT" plan plan "$T/body" --out "$T/keep" "$@" > "$T/out" 2> "$T/err"
  RC=$?
}
out() { grep -qF -- "$1" "$T/out"; }
called() { grep -q -- "$1" "$STUB/log"; }
branch() { [ -n "$(git --git-dir="$T/origin.git" for-each-ref "refs/heads/$1")" ]; }
gone() { [ ! -e "$(cat "$STUB/cwd")" ]; }                 # the clone
dead() { ! kill -0 "$(cat "$STUB/$1")" 2> /dev/null; }    # <file with a process ID>
PUSH='git checkout -q -b feature/x && echo y > b.md && git add b.md && git commit -q -m x && git push -q -u origin feature/x; echo "42 feature/x" > "$STUB/prs"'

group_run() {
  fresh
  echo "$PUSH" > "$STUB/act"
  printf '## Plan\n\nStep 1.\n' > "$T/plan"
  run --tier medium --comment "$T/plan"
  [ "$RC" -eq 0 ] && grep -qx 'Try it.' "$STUB/issue.body" && grep -q '^Skill-Trial: trial-' "$STUB/issue.body"
  report "the issue has the text of the body file and the marker" $?
  called 'issue edit 41 .*stage:plan' && called 'issue edit 41 .*risk:medium' && grep -qx '## Plan' "$STUB/comments"
  report "the issue has the stage, the tier and the comment" $?
  grep -qx '/gimli:plan 41' "$STUB/prompt" && grep -A1 -x -- '--plugin-dir' "$STUB/args" | tail -n 1 | grep -q "$(basename "$ROOT")\$"
  report "claude gets the skill, the issue and the plugin of the checkout" $?
  case $(cat "$STUB/cwd") in "$T/clone"*) false ;; */clone) true ;; *) false ;; esac
  report "claude runs in a clone of its own" $?
  grep -qF 'Skill(gimli:merge)' "$STUB/args" && grep -qF 'Bash(gh pr merge*)' "$STUB/args"
  report "the run may not merge" $?
  called '^pr close 42' && called '^issue close 41' && ! branch feature/x && branch main && gone
  report "after a good run: pull request, issue, branch and clone are gone" $?
  out 'closed: pull request #42' && out 'deleted: branch feature/x' && out 'closed: issue #41' && ! out 'left:'
  report "it says what it removed" $?
}

group_summary() {
  fresh
  cat > "$STUB/events" <<'EVENTS'
{"type":"system","subtype":"init","skills":["gimli:plan"]}
{"type":"assistant","message":{"content":[{"type":"text","text":"I read \"the plan\".\nNow \\ I go on."},{"type":"tool_use","id":"t1","name":"Skill","input":{"skill":"gimli:build","args":"41"}}]},"parent_tool_use_id":null}
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t2","name":"Bash","input":{"command":"echo '{\"type\":\"text\",\"text\":\"not a message\"}'"}}]},"parent_tool_use_id":null}
{"type":"assistant","message":{"content":[{"type":"text","text":"from a subagent"}]},"parent_tool_use_id":"t9"}
{"type":"user","message":{"content":[{"type":"tool_result","content":"#41: plan → build\n#40: plan → build\n#41: low → medium"}]},"parent_tool_use_id":null}
{"type":"user","message":{"content":[{"type":"tool_result","content":"#41: build \u2192 test"}]},"parent_tool_use_id":null,"tool_use_result":{"stdout":"#41: build \u2192 test"}}
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t3","name":"Skill","input":{"skill":"simplify"}}]},"parent_tool_use_id":null}
EVENTS
  run
  sed -n 's/^[0-9][0-9]:[0-9][0-9]:[0-9][0-9]  //p' "$T/out" > "$T/lines"
  cat > "$T/want" <<'WANT'
message: I read "the plan".
skill: gimli:build 41
stage: plan → build
stage: build → test
skill: simplify
WANT
  cmp -s "$T/lines" "$T/want"
  report "the messages, skills and stage moves, in order and with their times" $?
  grep -qx ' *Now \\ I go on\.' "$T/out"
  report "a message of more lines" $?
  ! out 'not a message' && ! out 'from a subagent' && ! out '#40'
  report "no text in a command, of a subagent or of another issue" $?
  [ "$(grep -c '^[0-9:]*	{' "$T/keep/plan-41.jsonl")" -eq 7 ] && out "transcript: $T/keep/plan-41.jsonl"
  report "the transcript is saved, each line with its time" $?
}

group_failed() {
  fresh
  # The background process outlives the run, as one of a stopped test suite does.
  echo "$PUSH; sleep 300 > /dev/null 2>&1 & echo \$! > \"\$STUB/pid\"; echo broke >&2; exit 7" > "$STUB/act"
  run
  [ "$RC" -eq 7 ] && grep -q 'claude: broke' "$T/err" && called '^pr close 42' && called '^issue close 41' && ! branch feature/x && gone
  report "after a failed run: everything is gone, and its status stays" $?
  dead pid
  report "after a failed run: a process it left behind is stopped" $?
}

group_stopped() {
  fresh
  echo "$PUSH; sleep 300 > /dev/null 2>&1 & echo \$! > \"\$STUB/pid\"; echo \$\$ > \"\$STUB/claude\"; sleep 300" > "$STUB/act"
  sh "$SCRIPT" plan plan "$T/body" --out "$T/keep" > "$T/out" 2> "$T/err" &
  _pid=$!
  _n=0
  while [ ! -s "$STUB/claude" ] && [ "$_n" -lt 60 ]; do sleep 1; _n=$((_n + 1)); done
  kill -TERM "$_pid"
  wait "$_pid"
  RC=$?
  [ "$RC" -eq 143 ] && called '^pr close 42' && called '^issue close 41' && ! branch feature/x && gone
  report "after a stop: everything is gone" $?
  dead pid && dead claude
  report "after a stop: no process of the run lives" $?
}

group_time() {
  fresh
  echo "echo \$\$ > \"\$STUB/claude\"; sleep 300" > "$STUB/act"
  # A minute is the shortest limit, so date runs fast here.
  mkdir "$T/fast"
  printf '#!/bin/sh\n[ "$1" = +%%s ] || exec "%s" "$@"\nn=$(($(cat "$STUB/clock" 2> /dev/null || echo 0) + 30))\necho $n > "$STUB/clock"\necho $n\n' "$(command -v date)" > "$T/fast/date"
  chmod 755 "$T/fast/date"
  (PATH="$T/fast:$PATH"; export PATH; run --minutes 1; echo "$RC" > "$T/rc")
  RC=$(cat "$T/rc")
  [ "$RC" -eq 124 ] && ! grep -qi killed "$T/err" && out 'more than 1 minutes' && called '^issue close 41' && dead claude && gone
  report "a run over the time limit is stopped, and everything is gone" $?
}

group_others() {
  fresh
  git push -q origin main:refs/heads/feature/before
  # The run pushes to a branch that was there, fetches one of somebody else, and
  # pushes one that somebody else then moves.
  cat > "$STUB/act" <<ACT
git push -q origin main:refs/heads/other/made 2> /dev/null
git checkout -q -b w && git commit -q --allow-empty -m w
git push -q origin w:refs/heads/feature/before
git -C "$T/clone" push -q origin main:refs/heads/other/theirs
git push -q origin w:refs/heads/feature/moved
git -C "$T/clone" push -q -f origin main:refs/heads/feature/moved
git -C "$T/clone" push -q origin main:refs/heads/other/new
git fetch -q origin
git push -q origin w:refs/heads/other/new
git push -q origin main:refs/heads/feature/shared
git fetch -q origin && git -C "$T/clone" commit -q --allow-empty -m theirs
git -C "$T/clone" push -q origin HEAD:refs/heads/feature/shared
git fetch -q origin && git checkout -q -b shared origin/feature/shared && git commit -q --allow-empty -m s
git push -q origin shared:refs/heads/feature/shared
echo 46 > "\$STUB/merged"
printf '42 other/theirs\n43 feature/before\n44 feature/moved\n45 other/made\n' > "\$STUB/prs"
ACT
  run
  branch feature/before && out 'left: branch feature/before'
  report "a branch that was there before the run stays" $?
  branch other/theirs && ! out 'branch other/theirs,'
  report "a branch that somebody else pushed stays" $?
  branch other/new && out 'left: branch other/new'
  report "a branch that somebody else made and the run pushed to stays" $?
  branch feature/shared && out 'left: branch feature/shared'
  report "a branch of the run that somebody else pushed to in between stays" $?
  out 'left: pull request #46, which the run MERGED'
  report "a pull request that the run merged is named" $?
  branch feature/moved && out 'left: branch feature/moved'
  report "a branch that moved since the run pushed it stays" $?
  ! called '^pr close 4[234]' && out 'left: pull request #42' && out 'left: pull request #43' && out 'left: pull request #44'
  report "a pull request from such a branch stays" $?
  called '^pr close 45' && ! branch other/made && called '^issue close 41' && [ "$RC" -eq 1 ]
  report "what the run made is gone, and the exit status is 1" $?
}

group_cut() {
  fresh
  # origin has the branch, and the clone has no note of the push. Of another branch,
  # at a commit that main has, nothing says who made it.
  cat > "$STUB/act" <<ACT
git checkout -q -b feature/cut && git commit -q --allow-empty -m cut && git push -q origin feature/cut
git update-ref -d refs/remotes/origin/feature/cut
git -C "$T/clone" push -q origin main:refs/heads/other/same
git -C "$T/clone" checkout -q -b pr && git -C "$T/clone" commit -q --allow-empty -m pr
git -C "$T/clone" push -q origin pr:refs/heads/other/pr pr:refs/pull/50/head
git fetch -q origin pull/50/head:pr50 && git checkout -q pr50
echo '42 feature/cut' > "\$STUB/prs"
ACT
  run
  [ "$RC" -eq 1 ] && branch feature/cut && out 'left: branch feature/cut' && out 'left: pull request #42' && ! out other/same
  report "a branch whose push was cut off is named" $?
  branch other/pr && branch other/same
  report "a branch whose pull request the run fetched stays" $?
}

group_launch() {
  fresh
  # Stopped at the moment claude is started.
  echo "echo \$\$ > \"\$STUB/claude\"; sleep 300" > "$STUB/act"
  sh "$SCRIPT" plan plan "$T/body" --out "$T/keep" > "$T/out" 2> "$T/err" &
  _pid=$!
  _n=0
  while ! out transcript: && [ "$_n" -lt 600 ]; do sleep 0.1 2> /dev/null || sleep 1; _n=$((_n + 1)); done
  kill -TERM "$_pid"
  wait "$_pid"
  RC=$?
  sleep 2
  [ "$RC" -eq 143 ] && called '^issue close 41' && { [ ! -s "$STUB/claude" ] || dead claude; }
  report "stopped while claude starts: it does not run on" $?
}

group_pipe() {
  fresh
  echo "$PUSH" > "$STUB/act"
  sh "$SCRIPT" plan plan "$T/body" --out "$T/keep" 2> "$T/err" | head -n 1 > "$T/out"
  RC=unknown
  called '^issue close 41' && ! branch feature/x
  report "nobody reads the output any more: everything is gone" $?
}

group_holder() {
  fresh
  # A process that is not found, with the output of claude open.
  echo "(cd / && exec env -u SKILL_TRIAL sleep 300) & echo \$! > \"\$STUB/pid\"" > "$STUB/act"
  _from=$(date +%s)
  run
  _took=$(($(date +%s) - _from))
  kill "$(cat "$STUB/pid")" 2> /dev/null
  [ "$RC" -eq 0 ] && [ "$_took" -lt 200 ] && called '^issue close 41'
  report "a process that holds the output open does not keep the script waiting" $?
}

group_noproc() {
  fresh
  SKILL_TRIAL_PROC=$T/none
  export SKILL_TRIAL_PROC
  run
  [ "$RC" -eq 2 ] && [ ! -s "$STUB/log" ] && grep -q 'needs /proc' "$T/err"
  report "refused before any write: a system without /proc" $?
}

group_early() {
  fresh
  : > "$STUB/nonumber"
  run
  [ "$RC" -eq 1 ] && called '^issue close 41' && [ ! -f "$STUB/args" ]
  report "stopped before the issue's number was read: the issue is found by its marker" $?
  for _case in "merge merge" "plan nostage" "nosuch plan" "../x plan"; do
    fresh
    # shellcheck disable=SC2086
    sh "$SCRIPT" $_case "$T/body" > "$T/out" 2> "$T/err"
    RC=$?
    [ "$RC" -eq 2 ] && [ ! -s "$STUB/log" ]
    report "refused before any write: $_case" $?
  done
  fresh
  printf 'ask %sclaude\n' '@' > "$T/plan"
  run --comment "$T/plan"
  [ "$RC" -eq 2 ] && [ ! -s "$STUB/log" ]
  report "refused before any write: a file with the trigger text" $?
  for _case in "--tier huge" "--minutes 0" "--minutes x" "--comment $T/none" "--plugin $T" "--other x"; do
    fresh
    # shellcheck disable=SC2086
    run $_case
    [ "$RC" -eq 2 ] && [ ! -s "$STUB/log" ]
    report "refused before any write: ${_case%% *} with a wrong value" $?
  done
}

GROUPS_="run summary failed stopped time others cut launch pipe holder early noproc"
if [ ! -r /proc/self/environ ]; then
  echo "skip skill_trial: every other case: skill_trial.sh does not run without /proc"
  GROUPS_=noproc
fi
for _g in $GROUPS_; do
  (
    T=$TOP/$_g
    STUB=$T/stub
    export STUB
    mkdir "$T"
    group_$_g
    echo done > "$T/done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g/done" ] || echo "FAIL skill_trial: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(grep -c '^ok ' "$TOP/all")
FAIL=$(grep -c '^FAIL ' "$TOP/all")
echo "skill_trial_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
