#!/usr/bin/env sh
# Try a skill on a fixture issue, and leave nothing behind.
#
#   skill_trial.sh <skill> <stage> <body file> [options]
#
#   --tier <tier>         the issue's risk label: low (the default), medium, high
#                         or critical
#   --comment <file>      post this comment on the issue first, such as a "## Plan";
#                         can be given more than once
#   --plugin <checkout>   the checkout whose plugin runs; default: this script's
#   --out <folder>        where the transcript goes; default: a new temporary one
#   --minutes <n>         stop the run after this time; default 30
#
# It makes a clone of origin in a temporary folder and an issue with the text of
# <body file> at <stage>, and runs /gimli:<skill> on it with claude -p. The transcript
# has a line per event, with the time it arrived. From it the script prints the
# messages to the user, the skills called and the stage moves. Then, also when the
# run failed or was stopped, it stops the run's processes, closes its pull requests
# and issue, and deletes the branches it pushed and the clone.
#
# It touches only what this run made, and names what it leaves. The run is denied the
# ways to merge that are known; that is no guarantee.
# Run it inside a clone of the repository. Exits with the status of claude, or: 1
# something was left; 2 usage error, before any write; 124 the time was over; 129,
# 130 or 143 stopped by a signal. See scripts/README.md, "Skill trials".

set -u

SCRIPTS=$(cd "$(dirname "$0")/.." && pwd)
. "$SCRIPTS/lib.sh"
set +f # lib.sh turns patterns off; /proc is read with one

die() { echo "$PROG: $1" >&2; exit "${2:-1}"; }

[ $# -ge 3 ] || usage >&2
SKILL=${1#gimli:}
STAGE=$2
BODY=$3
shift 3
TIER=low
PLUGIN=$SCRIPTS/..
OUT=''
MINUTES=30
T=$(mktemp -d) || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT
: > "$T/comments"
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage >&2
  case $1 in
    --tier) TIER=$2 ;;
    --comment)
      [ -f "$2" ] || die "no file '$2'" 2
      printf '%s\n' "$(cd "$(dirname "$2")" && pwd)/$(basename "$2")" >> "$T/comments" ;;
    --plugin) PLUGIN=$2 ;;
    --out) OUT=$2 ;;
    --minutes) MINUTES=$2 ;;
    *) usage >&2 ;;
  esac
  shift 2
done
case $SKILL in
  merge) die "a trial never merges; use merge_fixture.sh for /gimli:merge" 2 ;;
  ''|*[!a-z-]*) die "'$SKILL' is not a skill name" 2 ;;
esac
in_list "$STAGE" "refine plan build test evidence assess review merge" || die "unknown stage '$STAGE'" 2
in_list "$TIER" "low medium high critical" || die "unknown tier '$TIER'" 2
case $MINUTES in ''|0*|*[!0-9]*) die "--minutes takes a number above 0, got '$MINUTES'" 2 ;; esac
[ -f "$BODY" ] || die "no file '$BODY'" 2
# The at-sign is a class of its own, so that this file does not hold the trigger.
{ cat "$BODY"; while read -r _file; do cat "$_file"; done < "$T/comments"; } > "$T/texts"
! grep -qi '[@]claude' "$T/texts" || die "a file holds the at-sign followed by claude, which starts the claude.yml workflow" 2
[ -f "$PLUGIN/skills/$SKILL/SKILL.md" ] || die "$PLUGIN has no skill '$SKILL'" 2
PLUGIN=$(cd "$PLUGIN" && pwd)
ORIGIN=$(git remote get-url origin) || die "run it inside a clone of the repository" 2
if [ -n "$OUT" ]; then mkdir -p "$OUT" || exit 1; else OUT=$(mktemp -d) || exit 1; fi
OUT=$(cd "$OUT" && pwd)

ID=trial-$(date +%Y%m%d%H%M%S)-$$-x
MARK="Skill-Trial: $ID"
CLONE=$T/clone
ISSUE=''
MAKING=''
PID=''
REAPED=''
LEFT=''
RC=1

left() { echo "left: $1"; LEFT=1; }

# ours: the process IDs that belong to this run. The run gets SKILL_TRIAL in its
# environment and works in the clone, and a process inherits both. ps has no
# environment that works everywhere: /proc has it on Linux and in Git Bash, and
# macOS has lsof for the folder.
ours() {
  if [ -r /proc/self/environ ]; then
    grep -laF "SKILL_TRIAL=$ID" /proc/[0-9]*/environ | sed 's#^/proc/##; s#/.*##'
  else
    lsof -a -u "$(id -u)" -d cwd -Fpn 2> /dev/null |
      awk -v dir="$CLONE" '/^p/ { p = substr($0, 2) } /^n/ { n = substr($0, 2) "/"; if (index(n, dir "/") == 1) print p }'
  fi 2> /dev/null
}

# stop_all: stop the run's processes. In Git Bash a stopped parent leaves its
# children running and native ones are not in /proc, so there Windows stops the tree.
# It leaves the clone first: a process in there is one of the run, on macOS.
stop_all() {
  cd /
  # First the shell that starts claude, so that nothing new starts. $! has it from the
  # start, a variable only a moment later.
  # The wait keeps the shell from saying "Killed".
  # Once it has ended, its ID can be that of another program.
  [ -z "${!:-}" ] || [ -n "$REAPED" ] || { kill -9 "$!"; wait "$!"; } 2> /dev/null
  REAPED=1
  for _try in 1 2 3 4 5; do
    _pids=$(ours)
    [ -n "$_pids" ] || return 0
    for _p in $_pids; do
      if [ -r "/proc/$_p/winpid" ]; then
        _w=$(cat "/proc/$_p/winpid" 2> /dev/null) && MSYS_NO_PATHCONV=1 taskkill /T /F /PID "$_w" > /dev/null 2>&1
      fi
      kill -9 "$_p" 2> /dev/null
    done
    sleep 1
  done
  for _p in $(ours); do left "process $_p"; done
}

# tip <branch>: its commit on origin, or nothing.
tip() { git ls-remote origin "refs/heads/$1" | cut -f1; }

# by_push <branch>: this clone pushed to it at some time. Only a push writes "update
# by push" in the reflog.
by_push() { git reflog show --format=%gs "refs/remotes/origin/$1" 2> /dev/null | grep -qx 'update by push'; }

# cut_off <branch> <commit>: maybe a push of this clone that was stopped after origin
# had it and before the clone noted it: a local branch is at that commit, and the clone
# knows it from no branch of origin. A fetched pull request looks the same, so such a
# branch is named and never deleted.
cut_off() {
  ! grep -qxF "$1" "$T/before" &&
    ! git rev-parse -q --verify "refs/remotes/origin/$1" > /dev/null &&
    [ -n "$(git for-each-ref --points-at "$2" refs/heads 2> /dev/null)" ] &&
    [ -n "$(git rev-list -1 "$2" --not --remotes=origin)" ]
}

# pushed <branch> <commit>: this clone pushed that commit, and all that was ever on the
# branch: it was not on origin before the run, and each change the clone knows of was
# its own push.
pushed() {
  ! grep -qxF "$1" "$T/before" || return 1
  [ "$(git rev-parse -q --verify "refs/remotes/origin/$1")" = "$2" ] &&
    git reflog show --format=%gs "refs/remotes/origin/$1" 2> /dev/null |
      awk '$0 != "update by push" { other = 1 } END { exit !NR || other }'
}

clean_up() {
  trap '' HUP INT TERM PIPE # PIPE: whoever read the output can be gone
  stop_all
  cd "$CLONE" 2> /dev/null || { [ -z "$ISSUE$MAKING" ] || left "the issue with '$MARK': no clone"; return; }

  # Stopped between making the issue and reading its number: find it by its marker.
  if [ -z "$ISSUE" ] && [ -n "$MAKING" ]; then
    ISSUE=$(gh issue list --state open --limit 50 --json number,body \
      --jq ".[] | select(.body | contains(\"$MARK\")) | .number" | tr -d '\r' | head -n 1)
  fi
  if [ -n "$ISSUE" ]; then
    if gh pr list --state open --limit 200 --json number,headRefName,headRefOid,body \
      --jq ".[] | select(.body | test(\"Closes #$ISSUE([^0-9]|\$)\")) | \"\\(.number) \\(.headRefOid) \\(.headRefName)\"" > "$T/prs"; then
      tr -d '\r' < "$T/prs" > "$T/prs.lf"
      while read -r _pr _oid _branch; do
        if ! pushed "$_branch" "$_oid"; then
          left "pull request #$_pr, whose branch $_branch this run did not push"
        elif gh pr close "$_pr" > /dev/null < /dev/null; then
          echo "closed: pull request #$_pr"
        else
          left "pull request #$_pr: it could not be closed"
        fi
      done < "$T/prs.lf"
    else
      left "the pull requests of #$ISSUE: they could not be read"
    fi
    if gh pr list --state merged --limit 50 --json number,body \
      --jq ".[] | select(.body | test(\"Closes #$ISSUE([^0-9]|\$)\")) | .number" > "$T/merged"; then
      for _pr in $(tr -d '\r' < "$T/merged"); do left "pull request #$_pr, which the run MERGED"; done
    else
      left "the merged pull requests of #$ISSUE: they could not be read"
    fi
  fi

  if git ls-remote --heads origin > "$T/after"; then
    sed 's#^[^	]*	refs/heads/##' "$T/after" > "$T/names"
    while read -r _branch; do
      _tip=$(tip "$_branch" < /dev/null)
      if ! by_push "$_branch"; then
        ! cut_off "$_branch" "$_tip" || left "branch $_branch, which this run maybe pushed when it was stopped"
        continue
      fi
      if ! pushed "$_branch" "$_tip"; then
        left "branch $_branch, which somebody else made or moved"
      elif git push -q --no-verify --force-with-lease="refs/heads/$_branch:$_tip" origin ":refs/heads/$_branch" < /dev/null; then
        echo "deleted: branch $_branch, at $_tip"
      else
        left "branch $_branch: it could not be deleted"
      fi
    done < "$T/names"
  else
    left "the branches of the run: origin could not be read"
  fi

  if [ -n "$ISSUE" ]; then
    if sh "$SCRIPTS/stage.sh" "$ISSUE" close "Trial removed." > /dev/null; then
      echo "closed: issue #$ISSUE"
    else
      left "issue #$ISSUE: it could not be closed"
    fi
  elif [ -n "$MAKING" ]; then
    left "maybe an issue with '$MARK': none was found"
  fi
}

finish() {
  _rc=$?
  trap - EXIT
  [ -z "$1" ] || _rc=$1
  clean_up
  cd /
  # Windows lets go of a stopped process's files a moment later.
  for _try in 1 2 3; do rm -rf "$T" 2> /dev/null && break; sleep 2; done
  [ ! -e "$T" ] || left "folder $T"
  [ -z "$LEFT" ] || [ "$_rc" -ne 0 ] || _rc=1
  exit "$_rc"
}
trap 'finish ""' EXIT
trap 'finish 129' HUP
trap 'finish 130' INT
trap 'finish 143' TERM
trap 'finish 141' PIPE

git clone -q "$ORIGIN" "$CLONE" || die "could not clone $ORIGIN"
{ cat "$BODY"; printf '\n\n%s\n' "$MARK"; } > "$T/body"
cd "$CLONE" || exit 1
git ls-remote --heads origin > "$T/heads" || die "could not read the branches of origin"
sed 's#^[^	]*	refs/heads/##' "$T/heads" > "$T/before"

MAKING=1
URL=$(gh issue create --title "[Trial] $SKILL $ID" --body-file "$T/body") || die "could not make the issue"
URL=$(printf '%s' "$URL" | tr -d '\r' | tail -n 1)
case ${URL##*/} in ''|*[!0-9]*) die "no issue number in '$URL'" ;; esac
ISSUE=${URL##*/}
echo "issue: $URL"
sh "$SCRIPTS/risk.sh" "$ISSUE" "$TIER" "Trial." > /dev/null || die "could not set the tier"
while read -r _file; do
  gh issue comment "$ISSUE" --body-file "$_file" > /dev/null < /dev/null || die "could not post $_file"
done < "$T/comments"
sh "$SCRIPTS/stage.sh" "$ISSUE" "$STAGE" "Trial." > /dev/null || die "could not set the stage"

DENIED="PowerShell,Skill(gimli:merge),Bash(gh pr merge*),Bash(gh pr -R * merge*),Bash(gh pr --repo * merge*)"
DENIED="$DENIED,Bash(*pulls/*/merge*),Bash(*/merges*),Bash(*mergePullRequest*),Bash(*enablePullRequestAutoMerge*)"
DENIED="$DENIED,Bash(git push -f*),Bash(git push --force*),Bash(git push * -f*),Bash(git push * --force*),Bash(git push * +*)"
DENIED="$DENIED,Bash(git -C * push -f*),Bash(git -C * push --force*),Bash(git -C * push * -f*),Bash(git -C * push * --force*),Bash(git -C * push * +*)"

LOG=$OUT/$SKILL-$ISSUE.jsonl
: > "$LOG"
echo "transcript: $LOG"

# Each line gets the time it arrives. The prompt goes in on standard input, because
# Git Bash would turn "/gimli:..." as an argument into a path. PowerShell is denied
# because the rules are for Bash. All of it is one shell with the mark in its
# environment, so that every process of it is found.
SKILL_TRIAL=$ID sh -c '
  {
    printf "%s\n" "$1" | claude -p --plugin-dir "$2" --output-format stream-json --verbose \
      --allowedTools "Bash,Read,Write,Edit,Glob,Grep,Skill,Agent" --disallowedTools "$3" 2> "$4/err"
    echo $? > "$4/rc"
  } | while IFS= read -r line; do
    printf "%s\t%s\n" "$(date +%H:%M:%S)" "$line"
  done
' run "/gimli:$SKILL $ISSUE" "$(cygpath -m "$PLUGIN" 2> /dev/null || echo "$PLUGIN")" "$DENIED" "$T" > "$LOG" 2> /dev/null &
PID=$!

END=$(($(date +%s) + MINUTES * 60))
SIZE=0
QUIET=0
while kill -0 "$PID" 2> /dev/null; do
  # A process that claude left can hold its output open: then the end of claude counts,
  # once nothing came for a few seconds.
  if [ -s "$T/rc" ]; then
    _size=$(wc -c < "$LOG")
    if [ "$_size" = "$SIZE" ]; then QUIET=$((QUIET + 1)); else QUIET=0; SIZE=$_size; fi
    [ "$QUIET" -lt 5 ] || { { kill -9 "$PID"; wait "$PID"; } 2> /dev/null; break; }
  fi
  if [ "$(date +%s)" -ge "$END" ]; then
    echo "stopped: the run took more than $MINUTES minutes"
    RC=124
    stop_all
    break
  fi
  sleep 1
done
wait "$PID" 2> /dev/null
REAPED=1
[ "$RC" -eq 124 ] || RC=$(cat "$T/rc" 2> /dev/null || echo 1)
[ ! -s "$T/err" ] || sed 's/^/claude: /' "$T/err" >&2

# The summary. Quotes inside a JSON string are escaped, so the keys below are only
# found where they are keys. The text of a subagent does not reach the user.
LC_ALL=C awk -v issue="$ISSUE" '
function string(s,   out, i, c) { # the JSON string that s starts with, without its quote
  out = ""
  while (match(s, /["\\]/)) {
    out = out substr(s, 1, RSTART - 1)
    c = substr(s, RSTART, 1)
    if (c == "\"") return out
    c = substr(s, RSTART + 1, 1)
    if (c == "n") out = out "\n          "
    else if (c == "t") out = out " "
    else if (c == "u") out = out "\\u"
    else if (c != "r") out = out c
    s = substr(s, RSTART + 2)
  }
  return out s
}
function value(s, key,   i) { # the string of a key in s
  i = index(s, "\"" key "\":\"")
  return i ? string(substr(s, i + length(key) + 4)) : ""
}
{
  i = index($0, "\t"); time = substr($0, 1, i - 1); line = substr($0, i + 1)
}
line ~ /"parent_tool_use_id":"/ && line ~ /^\{"type":"assistant"/ { next }
line ~ /^\{"type":"assistant"/ {
  text = "\"type\":\"text\",\"text\":\""; call = "\"name\":\"Skill\",\"input\":{"
  while (1) {
    t = index(line, text); k = index(line, call)
    if (!t && !k) break
    if (t && (!k || t < k)) {
      line = substr(line, t + length(text))
      print time "  message: " string(line)
    } else {
      line = substr(line, k + length(call))
      end = index(line, "}")
      input = end ? substr(line, 1, end) : line
      args = value(input, "args")
      print time "  skill: " value(input, "skill") (args == "" ? "" : " " args)
    }
  }
}
line ~ /^\{"type":"user"/ { # one event can hold the output of a command twice
  mark = "#" issue ": "; last = ""
  name = "(refine|plan|build|test|evidence|assess|review|merge|none|close|parent)"
  while (i = index(line, mark)) {
    line = substr(line, i + length(mark))
    gsub(/\\u2192/, "→", line)
    if (!match(line, "^" name " → " name)) continue # risk.sh prints such a line for a tier
    move = substr(line, 1, RLENGTH)
    if (move != last) print time "  stage: " move
    last = move
  }
}
' "$LOG"
echo "claude: exit status $RC"
exit "$RC"
