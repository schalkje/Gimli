#!/usr/bin/env sh
# Test that setup.sh sets a repository up and changes nothing on a second run.
#
#   sh scripts/tests/setup_test.sh
#
# Covers INSTALL-2.1 to INSTALL-2.13, INSTALL-3.1 to INSTALL-3.4 in
# docs/specs/installation/spec.md; the cases are in
# docs/changes/183-gimli-plugin/test-design.md (INSTALL-2.1 to 2.5, 3.1 to 3.3)
# and docs/changes/185-setup-worktrees-line-endings/test-design.md
# (INSTALL-2.6, 2.7), and in
# docs/changes/215-pin-review-and-templates/test-design.md (INSTALL-2.8, 3.2,
# 3.4), and in docs/changes/339-ci-systems/test-design.md (INSTALL-2.9 to
# 2.13). setup.sh runs in throwaway git
# repositories under a temporary folder, with a stub gh and a stub claude
# first on PATH and an empty HOME, so no network, no real gh and no jq is
# used. "No file changed" is measured twice: by cksum of every file outside
# .git, and by find -newer a mark file written between two runs. Cases that
# need another template or version run a copy of the plugin made by mkplugin.
# Prints one line per case and a summary; exits 1 if any case fails.
#
# How it runs (docs/changes/213-fast-setup-test/test-design.md): a case is a
# function, registered as a group by the line after it; cases that build on
# each other share one group. Workers run the groups side by side, each group
# in its own process with its own temporary folder, stub logs, labels file and
# HOME. The results are printed at the end, in the order of registration, and a
# group that stops before its last command is reported and fails the test.
# SETUP_TEST_JOBS sets the number of workers; the default is the number of
# cores, at most 12.
#
# Starting a process is slow in Git Bash, so checks that run often use the
# shell's builtins.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)

PASS=0
FAIL=0
CASE_BAD=''
CTX=''
CEIL=''

NL='
'
CR=$(printf '\r')
LABELS="stage:refine stage:plan stage:build stage:test stage:evidence stage:assess stage:review stage:merge risk:low risk:medium risk:high risk:critical lesson"
SYNOPSIS='setup.sh [--ref <tag>] [--ci-systems <list>] [--ruleset]'
MSG='setup.sh: .claude/settings.json lacks the Gimli entries; add these, then run setup again:'

JOBS=${SETUP_TEST_JOBS:-}
case $JOBS in
  '') ;;
  *[!0-9]*) JOBS=bad ;;
  *[!0]*)
    while :; do
      case $JOBS in
        0*) JOBS=${JOBS#0} ;;
        *) break ;;
      esac
    done ;;
  *) JOBS=bad ;;
esac
if [ "$JOBS" = bad ]; then
  printf '%s\n' "FAIL setup_test: SETUP_TEST_JOBS must be a positive number: $SETUP_TEST_JOBS"
  exit 1
fi
if [ -z "$JOBS" ]; then
  JOBS=${NUMBER_OF_PROCESSORS:-$(getconf _NPROCESSORS_ONLN 2> /dev/null)}
  case $JOBS in
    ''|0*|*[!0-9]*) JOBS=4 ;;
  esac
  if [ "$JOBS" -gt 12 ]; then JOBS=12; fi
fi

# P is the folder of the whole run; T is that of the group that is running.
P=$(mktemp -d) && [ -n "$P" ] || exit 1
T=$P
trap 'rm -rf "${P:?}"' EXIT

# stop <status>: on a signal. Background jobs may ignore it, so the workers are
# told by a file, which run_setup checks, and awaited before P is removed.
stop() {
  trap '' INT TERM HUP
  : > "$P/stop"
  wait
  exit "$1"
}
trap 'stop 130' INT
trap 'stop 143' TERM
trap 'stop 129' HUP

mkdir "$P/bin" "$P/home" "$P/rendered" "$P/gittemplate" "$P/gittemplate/info"
: > "$P/gittemplate/info/exclude"

# --- The stubs ---

# gh runs 13 times in a first run, so this one uses builtins where it can.
cat > "$P/bin/gh" <<'STUB'
#!/bin/sh
_nl='
'
_line=""
_prev=""
for _a in "$@"; do
  case "$_prev" in
    --jq) _a='<jq>' ;;
  esac
  _line="${_line:+$_line }$_a"
  _prev=$_a
done
printf '%s\n' "$_line" >> "$STUB_LOG"
case "$1 ${2:-}" in
  "label list")
    if [ -n "${STUB_LIST_FAIL:-}" ]; then
      echo "gh stub: label list failed" >&2
      exit 1
    fi
    _limit=30
    _prev=""
    for _a in "$@"; do
      if [ "$_prev" = "--limit" ]; then _limit=$_a; fi
      _prev=$_a
    done
    _n=0
    while [ "$_n" -lt "$_limit" ] && IFS= read -r _l; do
      printf '%s\n' "$_l"
      _n=$((_n + 1))
    done < "$STUB_LABELS"
    exit 0 ;;
  "label create")
    _name=${3:-}
    _want=$_name
    _have=""
    while IFS= read -r _l || [ -n "$_l" ]; do
      _have=$_have$_l$_nl
    done < "$STUB_LABELS"
    # Names are compared without letter case; tr starts only if there is one.
    case $_want$_have in
      *[[:upper:]]*)
        _both=$(printf '%s\n%sx' "$_want" "$_have" | tr '[:upper:]' '[:lower:]')
        _want=${_both%%"$_nl"*}
        _have=${_both#*"$_nl"}
        _have=${_have%x} ;;
    esac
    case $_nl$_have in
      *"$_nl$_want$_nl"*)
        echo "label with name \"$_name\" already exists" >&2
        exit 1 ;;
    esac
    if [ -n "${STUB_CREATE_FAIL:-}" ] && [ "$_name" = "$STUB_CREATE_FAIL" ]; then
      echo "gh stub: cannot create $_name" >&2
      exit 1
    fi
    printf '%s\n' "$_name" >> "$STUB_LABELS"
    exit 0 ;;
  "repo view")
    printf '%s\n' "${STUB_REPO:-owner/target}"
    exit 0 ;;
  "api --paginate")
    if [ -n "${STUB_RULESET_IDS:-}" ]; then
      printf '%s\n' "$STUB_RULESET_IDS"
    fi
    exit 0 ;;
  "api -X")
    case "${3:-}" in
      POST|PUT)
        while IFS= read -r _l || [ -n "$_l" ]; do
          printf '%s\n' "$_l"
        done > "$STUB_INPUT"
        echo 42
        exit 0 ;;
    esac
    echo '{}'
    exit 0 ;;
  "api "*)
    echo '{}'
    exit 0 ;;
esac
echo "gh stub: unexpected call: $*" >&2
exit 1
STUB
chmod 755 "$P/bin/gh"

cat > "$P/bin/claude" <<'STUB'
#!/bin/sh
echo "$*" >> "$STUB_CLAUDE_LOG"
exit 0
STUB
chmod 755 "$P/bin/claude"

PATH="$P/bin:$PATH"
export PATH
STUB_LOG=$P/gh.log
STUB_LABELS=$P/labels
STUB_INPUT=$P/stub.input
STUB_CLAUDE_LOG=$P/claude.log
STUB_REPO=''
STUB_RULESET_IDS=''
STUB_CREATE_FAIL=''
STUB_LIST_FAIL=''
export STUB_LOG STUB_LABELS STUB_INPUT STUB_CLAUDE_LOG STUB_REPO STUB_RULESET_IDS STUB_CREATE_FAIL STUB_LIST_FAIL

# git works on the fixtures only, also when the test runs from a git hook.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

: > "$STUB_LOG"
: > "$STUB_LABELS"
gh repo view --json nameWithOwner > "$P/probe.out" 2>&1 < /dev/null
if [ "$(cat "$P/probe.out")" != "owner/target" ] || [ "$(cat "$STUB_LOG")" != "repo view --json nameWithOwner" ]; then
  echo "FAIL setup_test: the gh stub is not the first gh on PATH"
  exit 1
fi

# --- Reporting ---

# RESULTS counts the result lines of a group, for its end marker.
RESULTS=0
ok() { echo "ok $1: $2"; RESULTS=$((RESULTS + 1)); }
bad() { echo "FAIL $1: $2"; RESULTS=$((RESULTS + 1)); }

# chk <what> <command>...: run the command; a failure is noted for verdict.
chk() {
  _what=$1
  shift
  if "$@"; then
    return 0
  fi
  CASE_BAD="$CASE_BAD[$CTX$_what] "
  return 0
}

# verdict <id> <letter> <description>
verdict() {
  if [ -z "$CASE_BAD" ]; then
    ok "$1" "$2, $3"
  else
    bad "$1" "$2, $3"
    printf '     failed checks: %s\n' "$CASE_BAD"
  fi
  CASE_BAD=''
  CTX=''
}

# --- Groups ---

N=0
ORDER=''

# add <function> <name> <part>: a group to run. The name is that of the first
# case it reports.
add() {
  N=$((N + 1))
  eval "GFN_$N=\$1 GNAME_$N=\$2 GPART_$N=\$3"
}

# group <function> <name>: a group whose result lines are printed here.
group() {
  add "$1" "$2" ''
  ORDER="$ORDER g$N"
}

# later: print here what the group registered as $LATER wrote to $T/later, for
# a case that depends on an earlier one but is printed after other cases.
later() {
  ORDER="$ORDER l$LATER"
}

# split <function> <parts> <id> <letter> <description>: one case run as several
# groups; the function runs the fixtures of part $PART and ends in part_verdict.
split() {
  _first=$((N + 1))
  _p=1
  while [ "$_p" -le "$2" ]; do
    add "$1" "$3 $4 part $_p" "$_p"
    _p=$((_p + 1))
  done
  ORDER="$ORDER s$_first"
  eval "SPARTS_$_first=\$2 SID_$_first=\$3 SLET_$_first=\$4 SDESC_$_first=\$5"
}

# in_part <number> <parts>: succeed if the fixture of this number is of $PART.
in_part() { [ $((($1 - 1) % $2 + 1)) -eq "$PART" ]; }

# part_verdict: hand the failed checks of a part to the parent. The final "."
# shows that they were written in full.
part_verdict() { printf '%s.' "$CASE_BAD" > "$T/bad"; }

# run_group <number>: its own folder, logs, labels and HOME. The end marker is
# the last command: a group that stops before it has none. It holds the number
# of result lines, so that lines lost on a full disk are noticed.
run_group() {
  (
    T=$P/g$1
    mkdir "$T/home"
    STUB_LOG=$T/gh.log
    STUB_LABELS=$T/labels
    STUB_INPUT=$T/stub.input
    STUB_CLAUDE_LOG=$T/claude.log
    eval "PART=\$GPART_$1 _fn=\$GFN_$1"
    "$_fn"
    echo "$RESULTS" > "$T/end"
  ) > "$P/g$1/results"
}

# claim <number>: take the group, which only one worker can. The shell creates
# the file itself and fails if it exists (set -C). mkdir is not safe for this:
# that of uutils, on Ubuntu 26.04, can succeed for two workers at once.
claim() {
  [ ! -e "$P/claim$1" ] || return 1
  (set -C; : > "$P/claim$1") 2> /dev/null
}

# worker: run the next group that no worker has taken, until none is left.
worker() {
  _g=1
  while [ "$_g" -le "$N" ] && [ ! -e "$P/stop" ]; do
    if claim "$_g"; then
      mkdir "$P/g$_g"
      run_group "$_g"
    fi
    _g=$((_g + 1))
  done
}

# print_file <file>: print it, if there, and count its result lines.
print_file() {
  [ -f "$1" ] || return 0
  while IFS= read -r _pl || [ -n "$_pl" ]; do
    printf '%s\n' "$_pl"
    case $_pl in
      'ok '*) PASS=$((PASS + 1)) ;;
      'FAIL '*) FAIL=$((FAIL + 1)) ;;
    esac
  done < "$1"
}

# complete <number>: the group wrote its end marker and every result line.
complete() {
  _got=0
  for _rf in "$P/g$1/results" "$P/g$1/later"; do
    [ -f "$_rf" ] || continue
    while IFS= read -r _pl; do
      case $_pl in
        'ok '*|'FAIL '*) _got=$((_got + 1)) ;;
      esac
    done < "$_rf"
  done
  slurp "$P/g$1/end" && [ "$TEXT" = "$_got$NL" ]
}

# ended <number>: report the group if it stopped early or lost a result.
ended() {
  if complete "$1"; then return 0; fi
  eval "_name=\$GNAME_$1"
  printf '%s\n' "FAIL setup_test: group $_name stopped early"
  FAIL=$((FAIL + 1))
}

# split_result <first number>: the one result of a split case.
split_result() {
  eval "_parts=\$SPARTS_$1 _id=\$SID_$1 _let=\$SLET_$1 _desc=\$SDESC_$1"
  _all=''
  _whole=1
  _k=$1
  while [ "$_k" -lt $(($1 + _parts)) ]; do
    _part=''
    if complete "$_k" && slurp "$P/g$_k/bad"; then _part=$TEXT; fi
    case $_part in
      *.) _all=$_all${_part%.} ;;
      *) _whole='' ;;
    esac
    _k=$((_k + 1))
  done
  if [ -n "$_whole" ] && [ -z "$_all" ]; then
    ok "$_id" "$_let, $_desc"
    PASS=$((PASS + 1))
  else
    bad "$_id" "$_let, $_desc"
    FAIL=$((FAIL + 1))
    if [ -n "$_all" ]; then printf '     failed checks: %s\n' "$_all"; fi
  fi
  _k=$1
  while [ "$_k" -lt $(($1 + _parts)) ]; do
    print_file "$P/g$_k/results"
    ended "$_k"
    _k=$((_k + 1))
  done
}

# --- Helpers ---

PL=$ROOT
SETUP=$ROOT/scripts/setup.sh
REPO=''
WD=''
RC=0

# slurp <file>: set TEXT to the file byte for byte, final newlines and carriage
# returns included. Fails, with TEXT empty, if it cannot be read.
slurp() {
  TEXT=''
  [ -f "$1" ] && [ -r "$1" ] || return 1
  _end=$NL
  while [ -n "$_end" ]; do
    IFS= read -r _sl || _end=''
    TEXT=$TEXT$_sl$_end
  done < "$1"
}

# lines_in <file> <n>: the file has <n> newlines.
lines_in() {
  _count=0
  while IFS= read -r _sl; do _count=$((_count + 1)); done < "$1"
  [ "$_count" -eq "$2" ]
}

# want <lines>: the lines that take has to use up, each once, in any order.
want() {
  LEFT=$NL
  if [ -n "$1" ]; then LEFT=$NL$1$NL; fi
}

# take <line>: fails if the line is not, or no longer, wanted.
take() {
  [ -n "$1" ] || return 1
  case $LEFT in
    *"$NL$1$NL"*) LEFT=${LEFT%%"$NL$1$NL"*}$NL${LEFT#*"$NL$1$NL"} ;;
    *) return 1 ;;
  esac
}

all_taken() { [ "$LEFT" = "$NL" ]; }

# same_lines <file> <lines>: the file holds these lines and no other.
same_lines() {
  want "$2"
  while IFS= read -r _sl || [ -n "$_sl" ]; do
    take "$_sl" || return 1
  done < "$1"
  all_taken
}

# dir_empty <dir>
dir_empty() {
  for _e in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    if [ -e "$_e" ] || [ -h "$_e" ]; then return 1; fi
  done
  return 0
}

# newrepo <case> [<name>]: a fresh repository with no commit, set in REPO and WD.
# It keeps CASE_BAD, so a case with several repositories reports all of them.
newrepo() {
  if [ -e "${T:?}/${1:?}" ]; then rm -rf "${T:?}/${1:?}"; fi
  REPO=$T/$1/${2:-repo}
  mkdir -p "$REPO"
  git init -q --template="$P/gittemplate" "$REPO"
  WD=$REPO
  PL=$ROOT
  SETUP=$ROOT/scripts/setup.sh
  CEIL=''
  : > "$STUB_LABELS"
  : > "$STUB_LOG"
  if [ -e "$STUB_INPUT" ] || [ -e "$STUB_CLAUDE_LOG" ]; then
    rm -f "$STUB_INPUT" "$STUB_CLAUDE_LOG"
  fi
  STUB_RULESET_IDS=''
  STUB_CREATE_FAIL=''
  STUB_LIST_FAIL=''
}

# strip_cr <file>: remove carriage returns, if it has any.
strip_cr() {
  slurp "$1" || return 0
  case $TEXT in
    *"$CR"*) tr -d '\r' < "$1" > "$1.c" && mv "$1.c" "$1" ;;
  esac
}

# run_setup <setup.sh> <args>...: run it from WD; RC, $T/out and $T/err.
run_setup() {
  [ ! -e "$P/stop" ] || exit 1
  _rs=$1
  shift
  (
    cd "$WD" || exit 99
    if [ -n "$CEIL" ]; then
      GIT_CEILING_DIRECTORIES=$CEIL
      export GIT_CEILING_DIRECTORIES
    fi
    HOME=$T/home
    export HOME
    exec sh "$_rs" "$@" > "$T/out" 2> "$T/err" < /dev/null
  )
  RC=$?
  strip_cr "$T/out"
  strip_cr "$T/err"
  chk 'HOME stays empty' dir_empty "$T/home"
  chk 'no claude call' test ! -e "$STUB_CLAUDE_LOG"
}

# mkplugin <dir> [<version>]: a copy of the sources of setup.sh.
mkplugin() {
  _d=$1
  rm -rf "${_d:?}"
  mkdir -p "$_d/.github/ISSUE_TEMPLATE" "$_d/templates/workflows" "$_d/.claude-plugin" "$_d/scripts"
  cp "$ROOT"/.github/ISSUE_TEMPLATE/* "$_d/.github/ISSUE_TEMPLATE/"
  cp "$ROOT/.github/PULL_REQUEST_TEMPLATE.md" "$_d/.github/"
  cp "$ROOT"/templates/workflows/* "$_d/templates/workflows/"
  cp "$ROOT/templates/settings.json" "$ROOT/templates/CLAUDE.gimli.md" "$_d/templates/"
  cp "$ROOT/.claude-plugin/plugin.json" "$_d/.claude-plugin/"
  cp "$ROOT/scripts/setup.sh" "$ROOT/scripts/lib.sh" "$ROOT/scripts/protect-main.sh" "$_d/scripts/"
  if [ $# -ge 2 ]; then
    sed 's/\("version"[[:space:]]*:[[:space:]]*"\)[^"]*"/\1'"$2"'"/' "$_d/.claude-plugin/plugin.json" > "$_d/pj.tmp"
    mv "$_d/pj.tmp" "$_d/.claude-plugin/plugin.json"
  fi
}

# tocrlf <file>: the file with CRLF line endings.
tocrlf() {
  tr -d '\r' < "$1" | awk '{ printf "%s\r\n", $0 }' > "$1.crlf"
  mv "$1.crlf" "$1"
}

# source_files <plugin>: the source files that carry content to a target.
source_files() {
  ls "$1"/.github/ISSUE_TEMPLATE/* "$1"/.github/PULL_REQUEST_TEMPLATE.md "$1"/templates/workflows/* \
    "$1/templates/settings.json" "$1/templates/CLAUDE.gimli.md" "$1/.claude-plugin/plugin.json" 2> /dev/null
}

# render <source> <ref>: in the issue and pull request templates the links to
# Gimli on main are pinned to the ref too.
render() {
  case $1 in
    */.github/ISSUE_TEMPLATE/*|*/.github/PULL_REQUEST_TEMPLATE.md)
      tr -d '\r' < "$1" | sed -e "s|__GIMLI_REF__|$2|g" -e "s|schalkje/Gimli/blob/main/|schalkje/Gimli/blob/$2/|g" ;;
    *)
      # A release tag is written out in full in a workflow; no other ref is.
      _full=$(printf '%s\n' "$2" | sed 's|^v[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*$|refs/tags/&|')
      tr -d '\r' < "$1" | sed -e "s| ref: \"__GIMLI_REF__\"| ref: \"$_full\"|" -e "s|__GIMLI_REF__|$2|g" ;;
  esac
}

# rendered_for <source> <ref>: set RENDERED to a file holding the source as
# setup writes it. The parent renders the plugin's own sources for v0.1.0 once.
rendered_for() {
  case $2:$1 in
    "v0.1.0:$ROOT/"*) RENDERED=$P/rendered/${1##*/} ;;
    *)
      RENDERED=$T/rendered
      render "$1" "$2" > "$RENDERED" ;;
  esac
}

# block <template>: the lines setup writes into CLAUDE.md.
block() {
  echo '<!-- gimli:begin -->'
  tr -d '\r' < "$1" | awk '{ print }'
  echo '<!-- gimli:end -->'
}

# items <status>: set ITEMS to the expected item lines for the plugin in PL.
items() {
  ITEMS=''
  for _f in "$PL"/.github/ISSUE_TEMPLATE/*; do
    if [ -f "$_f" ]; then ITEMS="$ITEMS.github/ISSUE_TEMPLATE/${_f##*/}: $1$NL"; fi
  done
  ITEMS="$ITEMS.github/PULL_REQUEST_TEMPLATE.md: $1$NL"
  for _f in "$PL"/templates/workflows/*; do
    if [ -f "$_f" ]; then ITEMS="$ITEMS.github/workflows/${_f##*/}: $1$NL"; fi
  done
  for _l in $LABELS; do
    ITEMS="${ITEMS}label $_l: $1$NL"
  done
  ITEMS="$ITEMS.claude/settings.json: $1${NL}CLAUDE.md: $1$NL.gitignore: $1${NL}ruleset protect-main: skipped"
}

# refd: set REFD to the workflows of PL whose template holds __GIMLI_REF__.
refd() {
  REFD=''
  for _f in "$PL"/templates/workflows/*; do
    if [ -f "$_f" ] && slurp "$_f"; then
      case $TEXT in
        *__GIMLI_REF__*) REFD="$REFD ${_f##*/}" ;;
      esac
    fi
  done
}

# linked: set LINKED to the templates of PL whose source links Gimli on main,
# as paths from the top level.
linked() {
  LINKED=''
  for _f in "$PL"/.github/ISSUE_TEMPLATE/* "$PL/.github/PULL_REQUEST_TEMPLATE.md"; do
    if [ -f "$_f" ] && slurp "$_f"; then
      case $TEXT in
        *schalkje/Gimli/blob/main/*) LINKED="$LINKED ${_f#"$PL/"}" ;;
      esac
    fi
  done
}

# exp <status> [<item> <status>]...: set EXP to the expected output lines.
exp() {
  items "$1"
  shift
  while [ $# -ge 2 ]; do
    _rest=$ITEMS$NL
    EXP=''
    while [ -n "$_rest" ]; do
      _item=${_rest%%"$NL"*}
      _rest=${_rest#*"$NL"}
      case $_item in
        "$1: "*) ;;
        *) EXP=$EXP$_item$NL ;;
      esac
    done
    ITEMS="$EXP$1: $2"
    shift 2
  done
  EXP=$ITEMS
}

# exp_update: every item unchanged, but the settings, the REFD workflows and
# the LINKED templates updated.
exp_update() {
  set -- unchanged .claude/settings.json updated
  refd
  for _w in $REFD; do
    set -- "$@" ".github/workflows/$_w" updated
  done
  linked
  for _w in $LINKED; do
    set -- "$@" "$_w" updated
  done
  exp "$@"
}

out_is_exp() { same_lines "$T/out" "$EXP"; }

err_empty() { [ ! -s "$T/err" ]; }
out_empty() { [ ! -s "$T/out" ]; }
log_empty() { [ ! -s "$STUB_LOG" ]; }

# log_only_list: every line of the gh log starts with "label list".
log_only_list() {
  [ -z "$(awk '$1 " " $2 != "label list"' "$STUB_LOG")" ]
}

# creates <name>...: the log holds one "label create" for each name, no other
# create, only label list lines besides, and no --force.
creates() {
  _names=''
  for _name in "$@"; do _names=${_names:+$_names$NL}$_name; done
  want "$_names"
  while read -r _c1 _c2 _c3 _more; do
    case "$_c1 $_c2 $_c3 $_more" in
      *--force*) return 1 ;;
    esac
    case "$_c1 $_c2" in
      'label create') take "$_c3" || return 1 ;;
      'label list') ;;
      *) return 1 ;;
    esac
  done < "$STUB_LOG"
  all_taken
}

no_creates() { ! grep -q '^label create ' "$STUB_LOG"; }

no_staged() {
  [ -z "$(git -C "$REPO" ls-files)" ] || return 1
  if git -C "$REPO" rev-parse -q --verify HEAD > /dev/null 2>&1; then return 1; fi
  return 0
}

nothing_written() {
  [ -z "$(cd "$REPO" && find . -name .git -prune -o -type f -print)" ]
}

same_as_render() { # <written file> <source> <ref>
  rendered_for "$2" "$3"
  slurp "$RENDERED" || return 1
  _wanted=$TEXT
  slurp "$1" && [ "$TEXT" = "$_wanted" ]
}

has_no_cr() {
  slurp "$1" || return 1
  case $TEXT in
    *"$CR"*) return 1 ;;
  esac
  return 0
}

# settings_entries <file> <ref>: the file, white space removed, holds the entries.
settings_entries() {
  _flat=$(tr -d ' \t\r\n' < "$1")
  for _s in '"extraKnownMarketplaces"' '"source":"github"' '"repo":"schalkje/Gimli"' "\"ref\":\"$2\"" '"gimli@gimli":true'; do
    case $_flat in
      *"$_s"*) ;;
      *) return 1 ;;
    esac
  done
  return 0
}

gitignore_is_entry() { printf '.claude/worktrees/\n' | cmp -s - "$REPO/.gitignore"; }

# crlf: LF text on standard input, CRLF text on standard output.
crlf() { awk '{ printf "%s\r\n", $0 }'; }

# ends_crlf <file>: non-empty, every LF is preceded by a CR and no other CR exists.
ends_crlf() {
  [ -s "$1" ] || return 1
  # tr -s: macOS od puts two spaces before a byte, GNU od one.
  _h=$(od -An -v -tx1 "$1" | tr '\n' ' ' | tr -s ' ')
  _h=$(printf '%s' "$_h" | sed 's/ 0d 0a//g')
  case $_h in
    (*" 0d"*|*" 0a"*) return 1 ;;
  esac
  return 0
}

# no_0d <file>: no carriage return byte, read with od.
no_0d() { ! od -An -v -tx1 "$1" | grep -q ' 0d'; }

# entry_count <file>: how many lines are .claude/worktrees/ (CR removed).
entry_count() { tr -d '\r' < "$1" | grep -cxF '.claude/worktrees/'; }

no_ref_written() { ! grep -rq __GIMLI_REF__ --exclude-dir=.git "$REPO" 2> /dev/null; }

# files_ok <ref> [<words>]: the files of REPO equal the rendered sources of PL;
# the words (one quoted argument) skip settings, claude (CLAUDE.md), gitignore,
# ci (the content of ci.yml).
files_ok() {
  _ref=$1
  _skip=" ${2:-} "
  for _f in "$PL"/.github/ISSUE_TEMPLATE/*; do
    chk "${_f##*/} equals its source" same_as_render "$REPO/.github/ISSUE_TEMPLATE/${_f##*/}" "$_f" "$_ref"
    chk "${_f##*/} has no CR" has_no_cr "$REPO/.github/ISSUE_TEMPLATE/${_f##*/}"
  done
  chk 'PR template equals its source' same_as_render "$REPO/.github/PULL_REQUEST_TEMPLATE.md" "$PL/.github/PULL_REQUEST_TEMPLATE.md" "$_ref"
  for _f in "$PL"/templates/workflows/*; do
    case ${_f##*/}:$_skip in
      ci.yml:*" ci "*) ;;
      *) chk "workflow ${_f##*/} equals its source" same_as_render "$REPO/.github/workflows/${_f##*/}" "$_f" "$_ref" ;;
    esac
    chk "workflow ${_f##*/} has no CR" has_no_cr "$REPO/.github/workflows/${_f##*/}"
  done
  case $_skip in
    *" settings "*) ;;
    *)
      chk 'settings equal the rendered template' same_as_render "$REPO/.claude/settings.json" "$PL/templates/settings.json" "$_ref"
      chk 'settings hold the entries' settings_entries "$REPO/.claude/settings.json" "$_ref"
      chk 'settings have no CR' has_no_cr "$REPO/.claude/settings.json" ;;
  esac
  case $_skip in
    *" claude "*) ;;
    *)
      _block=$P/block
      if [ "$PL" != "$ROOT" ]; then
        _block=$T/want.claude
        block "$PL/templates/CLAUDE.gimli.md" > "$_block"
      fi
      chk 'CLAUDE.md is the block' cmp -s "$_block" "$REPO/CLAUDE.md" ;;
  esac
  case $_skip in
    *" gitignore "*) ;;
    *) chk '.gitignore is the entry' gitignore_is_entry ;;
  esac
  chk 'no __GIMLI_REF__ written' no_ref_written
}

# snap <repo> <into>: the cksum lines of its files, in the order of their names.
snap() {
  (cd "$1" && find . -name .git -prune -o -type f -exec cksum {} +) | LC_ALL=C sort -k 3 > "$2"
}

snap_eq() { # <before>
  snap "$REPO" "$T/snap.after"
  cmp -s "$1" "$T/snap.after"
}

# changed_eq <before> <path>...: the files whose checksum lines differ.
changed_eq() {
  snap "$REPO" "$T/snap.after"
  _b=$1
  shift
  diff "$_b" "$T/snap.after" | awk '/^[<>]/ { print $4 }' | LC_ALL=C sort -u > "$T/chg.got"
  if [ $# -gt 0 ]; then printf '%s\n' "$@" | LC_ALL=C sort -u > "$T/chg.want"; else : > "$T/chg.want"; fi
  cmp -s "$T/chg.want" "$T/chg.got"
}


# newer_eq <mark> <path>...: the files newer than the mark.
newer_eq() {
  _m=$1
  shift
  (cd "$REPO" && find . -name .git -prune -o -type f -newer "$_m" -print) > "$T/newer.got"
  _names=''
  for _name in "$@"; do _names=${_names:+$_names$NL}$_name; done
  same_lines "$T/newer.got" "$_names"
}

# mark <name>: a mark file a second after the last write, and a second before the next.
mark() {
  sleep 1
  touch "$T/$1.mark"
  sleep 1
}

# first_run <case>: a fresh repository set up with --ref v0.1.0.
first_run() {
  newrepo "$1"
  run_setup "$SETUP" --ref v0.1.0
  chk 'first run status 0' test "$RC" -eq 0
}

# log_in_order <prefix>...: the log holds lines starting so, in this order.
log_in_order() {
  _pos=0
  for _p in "$@"; do
    _n=$(awk -v p="$_p" -v s="$_pos" 'NR > s && index($0, p) == 1 { print NR; exit }' "$STUB_LOG")
    [ -n "$_n" ] || return 1
    _pos=$_n
  done
  return 0
}

# holds <file> <text>, lacks <file> <text>: both fail if it cannot be read.
holds() {
  slurp "$1" || return 1
  case $TEXT in
    *"$2"*) return 0 ;;
  esac
  return 1
}
lacks() {
  slurp "$1" || return 1
  case $TEXT in
    *"$2"*) return 1 ;;
  esac
  return 0
}

fails() { ! "$@"; }

# no_local_path <written template>: no docs/ or scripts/ is left once every
# link to Gimli at v0.1.0 is removed.
no_local_path() {
  ! sed 's|https://github\.com/schalkje/Gimli/blob/v0\.1\.0/[A-Za-z0-9._/#-]*||g' "$1" |
    grep -qE 'docs/|scripts/'
}

# review_pinned <file>: the review workflow checks Gimli out at v0.1.0 into
# .gimli, after the repository's own checkout, and takes that folder as its
# one marketplace. The checkout action's pin is read from ci.yml.
review_pinned() {
  _co=''
  while IFS= read -r _sl; do
    case $_sl in
      *'- uses: actions/checkout@'*)
        _co=${_sl#*- uses: }
        _co=${_co%"$CR"}
        break ;;
    esac
  done < "$ROOT/templates/workflows/ci.yml"
  [ -n "$_co" ] || return 1
  _blk="    steps:
      - uses: $_co
        with:
          fetch-depth: 1

      # A pull request can have a link at .gimli, which the checkout would follow.
      - name: Remove what the repository has at .gimli
        run: rm -rf \"\$GITHUB_WORKSPACE/.gimli\"

      - name: Check out Gimli at the pinned ref
        uses: $_co
        with:
          repository: schalkje/Gimli
          ref: \"refs/tags/v0.1.0\"
          path: .gimli
          fetch-depth: 1
          persist-credentials: false

      - uses: anthropics/claude-code-action@"
  _mp='          plugin_marketplaces: "${{ github.workspace }}/.gimli"'
  holds "$1" "$_blk" || return 1
  lacks "$1" schalkje/Gimli.git || return 1
  _n=0
  while IFS= read -r _sl || [ -n "$_sl" ]; do
    case $_sl in
      *plugin_marketplaces:*)
        [ "$_sl" = "$_mp" ] || return 1
        _n=$((_n + 1)) ;;
    esac
  done < "$1"
  [ "$_n" -eq 1 ]
}

# clears_gimli <file>: the step right before the checkout of Gimli, run as the
# workflow has it, removes a link, a folder and a file at .gimli, and leaves the
# target of the link alone.
clears_gimli() {
  _run=$(awk '{ sub(/\r$/, "") }
    /^      - name: Check out Gimli at the pinned ref$/ { print step; exit }
    /^      - / { step = "" }
    /^        run: / { step = substr($0, 14) }' "$1")
  [ -n "$_run" ] || return 1
  _ws=$T/ws
  for _kind in link folder file; do
    rm -rf "$_ws"
    mkdir -p "$_ws/.claude-pr/evil" || return 1
    echo keep > "$_ws/.claude-pr/evil/f"
    case $_kind in
      (link) (cd "$_ws" && MSYS=winsymlinks:nativestrict ln -s .claude-pr/evil .gimli) 2> /dev/null || continue ;;
      (folder) mkdir "$_ws/.gimli" && echo x > "$_ws/.gimli/f" ;;
      (file) echo x > "$_ws/.gimli" ;;
    esac
    GITHUB_WORKSPACE=$_ws sh -c "$_run" || return 1
    if [ -e "$_ws/.gimli" ] || [ -L "$_ws/.gimli" ]; then return 1; fi
    [ -f "$_ws/.claude-pr/evil/f" ] || return 1
  done
}

# --- Sanity of the sources ---

V=v$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$ROOT/.claude-plugin/plugin.json" | head -n 1)
if ! printf '%s\n' "$V" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
  bad INSTALL-3.1 "setup, the version of .claude-plugin/plugin.json gives '$V', not v<n>.<n>.<n>"
  exit 1
fi
OTHER=v0.2.0
if [ "$V" = "$OTHER" ]; then OTHER=v0.3.0; fi
PL=$ROOT
refd
case "$REFD " in
  *" ci.yml "*) ;;
  *)
    bad INSTALL-3.2 "setup, templates/workflows/ci.yml does not hold __GIMLI_REF__"
    exit 1 ;;
esac

# What the groups read and never write.
for _f in "$ROOT"/.github/ISSUE_TEMPLATE/* "$ROOT/.github/PULL_REQUEST_TEMPLATE.md" \
    "$ROOT"/templates/workflows/* "$ROOT/templates/settings.json"; do
  render "$_f" v0.1.0 > "$P/rendered/${_f##*/}"
done
block "$ROOT/templates/CLAUDE.gimli.md" > "$P/block"

# =====================================================================
# INSTALL-2.1: first run creates everything
# =====================================================================

# a
t21a() {
  newrepo 21a
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created, ruleset skipped' out_is_exp
  chk '23 lines' lines_in "$T/out" 23
  files_ok v0.1.0
  chk 'ci.yml names v0.1.0' grep -qF v0.1.0 "$REPO/.github/workflows/ci.yml"
  chk '13 label creates' creates $LABELS
  chk 'nothing staged or committed' no_staged
  verdict INSTALL-2.1 a "the first run creates every item"
}
group t21a 'INSTALL-2.1 a'

# b
t21b() {
  newrepo 21b
  mkdir -p "$REPO/sub/dir"
  WD=$REPO/sub/dir
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok v0.1.0
  chk 'nothing under sub/' test -z "$(find "$REPO/sub" -type f)"
  chk '13 label creates' creates $LABELS
  chk 'nothing staged' no_staged
  verdict INSTALL-2.1 b "run from a subfolder writes at the top level"
}
group t21b 'INSTALL-2.1 b'

# c
t21c() {
  newrepo 21c "my repo"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok v0.1.0
  chk '13 label creates' creates $LABELS
  chk 'nothing staged' no_staged
  verdict INSTALL-2.1 c "a repository path with a space"
}
group t21c 'INSTALL-2.1 c'

# d
t21d() {
  newrepo 21d
  mkplugin "$T/pl-crlf"
  for _f in $(source_files "$T/pl-crlf"); do tocrlf "$_f"; done
  chk 'the sources hold CR' test "$(cksum < "$T/pl-crlf/templates/settings.json")" != "$(tr -d '\r' < "$T/pl-crlf/templates/settings.json" | cksum)"
  PL=$T/pl-crlf
  SETUP=$T/pl-crlf/scripts/setup.sh
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok v0.1.0
  chk '13 label creates' creates $LABELS
  verdict INSTALL-2.1 d "CRLF sources are written without carriage returns"
}
group t21d 'INSTALL-2.1 d'

# e
t21e() {
  newrepo 21e
  printf '%s\n' stage:build lesson > "$STUB_LABELS"
  mkdir -p "$REPO/.github"
  render "$ROOT/.github/PULL_REQUEST_TEMPLATE.md" v0.1.0 > "$REPO/.github/PULL_REQUEST_TEMPLATE.md"
  mark 21e
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created .github/PULL_REQUEST_TEMPLATE.md unchanged "label stage:build" unchanged "label lesson" unchanged
  chk 'three items unchanged, the rest created' out_is_exp
  files_ok v0.1.0
  set -- $LABELS
  _want=''
  for _l in $LABELS; do
    case $_l in
      stage:build|lesson) ;;
      *) _want="$_want $_l" ;;
    esac
  done
  chk '11 label creates' creates $_want
  chk 'the existing file keeps its time' test -z "$(cd "$REPO" && find .github/PULL_REQUEST_TEMPLATE.md -newer "$T/21e.mark")"
  verdict INSTALL-2.1 e "existing items are unchanged, the rest created"
}
group t21e 'INSTALL-2.1 e'

# f
t21f() {
  newrepo 21f outside
  rm -rf "${WD:?}/.git"
  CEIL=$(cd "$T/21f" && pwd -P)
  if (cd "$WD" && GIT_CEILING_DIRECTORIES=$CEIL git rev-parse --show-toplevel > /dev/null 2>&1); then
    bad INSTALL-2.1 "f, setup: git finds a repository at $WD above $T"
  else
    rm -rf "${WD:?}/.git"
    run_setup "$SETUP" --ref v0.1.0
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    printf '%s\n' 'setup.sh: not in a git repository' > "$T/want.err"
    chk 'the one line on standard error' cmp -s "$T/want.err" "$T/err"
    chk 'the folder is still empty' test -z "$(ls -A "$WD")"
    chk 'no gh call' log_empty
    verdict INSTALL-2.1 f "outside a repository exits 2 and writes nothing"
  fi
}
group t21f 'INSTALL-2.1 f'

# g
t21g() {
  _n=0
  for _args in '--ref' '--foo' 'x' '--ref=v0.1.0' '--ref v1 --ref v2' '--ruleset --ruleset'; do
    _n=$((_n + 1))
    newrepo "21g$_n"
    CTX="$_args: "
    # shellcheck disable=SC2086
    run_setup "$SETUP" $_args
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    chk 'the synopsis on standard error' grep -qF "$SYNOPSIS" "$T/err"
    chk 'nothing written' nothing_written
    chk 'no gh call' log_empty
  done
  verdict INSTALL-2.1 g "a usage error exits 2 and writes nothing"
}
group t21g 'INSTALL-2.1 g'

# h
t21h() {
  _n=0
  for _ref in 'v1;x' 'a b' '-x' ''; do
    _n=$((_n + 1))
    newrepo "21h$_n"
    CTX="'$_ref': "
    run_setup "$SETUP" --ref "$_ref"
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    if grep -qF "$SYNOPSIS" "$T/err"; then
      chk 'a usage error is accepted for -x' test "$_ref" = '-x'
    else
      chk 'one line' lines_in "$T/err" 1
      chk 'starts with setup.sh: ' grep -q '^setup\.sh: ' "$T/err"
      chk 'holds the value in quotes' grep -qF "'$_ref'" "$T/err"
    fi
    chk 'nothing written' nothing_written
    chk 'no gh call' log_empty
  done
  verdict INSTALL-2.1 h "an invalid ref exits 2 and writes nothing"
}
group t21h 'INSTALL-2.1 h'

# i
t21i() {
  newrepo 21i
  STUB_CREATE_FAIL=stage:plan
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 1' test "$RC" -eq 1
  exp created "label stage:plan" failed
  chk 'stage:plan failed, the rest created' out_is_exp
  chk 'a line for stage:plan on standard error' grep -q '^setup\.sh: label stage:plan: ' "$T/err"
  files_ok v0.1.0
  verdict INSTALL-2.1 i "a label that cannot be created fails alone"
}
group t21i 'INSTALL-2.1 i'

# j
t21j() {
  newrepo 21j
  STUB_LIST_FAIL=1
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 1' test "$RC" -eq 1
  set -- created
  for _l in $LABELS; do set -- "$@" "label $_l" failed; done
  exp "$@"
  chk 'all labels failed, the files created' out_is_exp
  files_ok v0.1.0
  chk 'no label create' no_creates
  verdict INSTALL-2.1 j "a failed label list fails all labels, not the files"
}
group t21j 'INSTALL-2.1 j'

# k: setup refuses the repository of its own plugin copy
t21kl() {
  rm -rf "${T:?}/21k"
  mkdir -p "$T/21k"
  mkplugin "$T/21k/self"
  git init -q "$T/21k/self"
  : > "$STUB_LOG"
  : > "$STUB_LABELS"
  REPO=$T/21k/self
  WD=$REPO
  CEIL=''
  snap "$REPO" "$T/snap.before"
  run_setup "$T/21k/self/scripts/setup.sh" --ref v0.1.0
  chk 'status 2' test "$RC" -eq 2
  chk 'standard output empty' out_empty
  chk 'names the Gimli repository' grep -qF 'is the Gimli repository itself' "$T/err"
  chk 'nothing written' snap_eq "$T/snap.before"
  chk 'no gh call' log_empty
  # The same folder in another letter case, where the filesystem ignores case.
  if [ "$T/21K/SELF" -ef "$REPO" ]; then
    run_setup "$T/21K/SELF/scripts/setup.sh" --ref v0.1.0
    chk 'other letter case: status 2' test "$RC" -eq 2
    chk 'other letter case: nothing written' snap_eq "$T/snap.before"
  fi
  verdict INSTALL-2.1 k "setup refuses the repository its own scripts come from"

  # l: ... and a linked worktree of it
  git -C "$T/21k/self" add -A 2> /dev/null
  git -C "$T/21k/self" -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -q --no-verify -m fixture
  git -C "$T/21k/self" worktree add -q --detach "$T/21k/wt"
  REPO=$T/21k/wt
  WD=$REPO
  snap "$REPO" "$T/snap.before"
  run_setup "$T/21k/self/scripts/setup.sh" --ref v0.1.0
  chk 'status 2' test "$RC" -eq 2
  chk 'standard output empty' out_empty
  chk 'names the Gimli repository' grep -qF 'is the Gimli repository itself' "$T/err"
  chk 'nothing written' snap_eq "$T/snap.before"
  chk 'no gh call' log_empty
  verdict INSTALL-2.1 l "setup refuses a linked worktree of its own repository"
}
group t21kl 'INSTALL-2.1 k'

# =====================================================================
# INSTALL-2.2: second run changes nothing
# =====================================================================

# a
t22a() {
  first_run 22a
  snap "$REPO" "$T/snap.before"
  mark 22a
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/22a.mark"
  chk 'only label list in the log' log_only_list
  verdict INSTALL-2.2 a "a second run changes nothing"
}
group t22a 'INSTALL-2.2 a'

# b
t22b() {
  first_run 22b
  (cd "$REPO" && find . -name .git -prune -o -type f -print) > "$T/files.list"
  while IFS= read -r _f; do tocrlf "$REPO/$_f"; done < "$T/files.list"
  snap "$REPO" "$T/snap.before"
  mark 22b
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/22b.mark"
  chk 'only label list in the log' log_only_list
  verdict INSTALL-2.2 b "files that differ only in carriage returns are a match"
}
group t22b 'INSTALL-2.2 b'

# c
t22c() {
  newrepo 22c
  _i=1
  while [ "$_i" -le 40 ]; do echo "other-$_i"; _i=$((_i + 1)); done > "$STUB_LABELS"
  run_setup "$SETUP" --ref v0.1.0
  chk 'first run status 0' test "$RC" -eq 0
  snap "$REPO" "$T/snap.before"
  mark 22c
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/22c.mark"
  chk 'only label list in the log' log_only_list
  verdict INSTALL-2.2 c "labels beyond the first 30 of the list are seen"
}
group t22c 'INSTALL-2.2 c'

# d
t22d() {
  first_run 22d
  sed -e 's/^stage:build$/Stage:Build/' -e 's/^risk:low$/RISK:LOW/' -e 's/^lesson$/Lesson/' "$STUB_LABELS" > "$T/labels.new"
  mv "$T/labels.new" "$STUB_LABELS"
  snap "$REPO" "$T/snap.before"
  mark 22d
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/22d.mark"
  chk 'only label list in the log' log_only_list
  verdict INSTALL-2.2 d "a label name differing only in case matches"
}
group t22d 'INSTALL-2.2 d'

# e
t22e() {
  first_run 22e
  echo '# edited by hand' >> "$REPO/.github/workflows/ci.yml"
  snap "$REPO" "$T/snap.before"
  mark 22e
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  exp unchanged .github/workflows/ci.yml updated
  chk 'only ci.yml updated' out_is_exp
  chk 'ci.yml equals its source again' same_as_render "$REPO/.github/workflows/ci.yml" "$ROOT/templates/workflows/ci.yml" v0.1.0
  chk 'only ci.yml differs in the snapshot' changed_eq "$T/snap.before" ./.github/workflows/ci.yml
  chk 'only ci.yml is newer than the mark' newer_eq "$T/22e.mark" ./.github/workflows/ci.yml
  verdict INSTALL-2.2 e "an edited workflow is put back and nothing else is touched"
}
group t22e 'INSTALL-2.2 e'

# f
t22f() {
  first_run 22f
  rm "$REPO/.github/ISSUE_TEMPLATE/config.yml"
  snap "$REPO" "$T/snap.before"
  mark 22f
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  exp unchanged .github/ISSUE_TEMPLATE/config.yml created
  chk 'only config.yml created' out_is_exp
  chk 'config.yml equals its source' same_as_render "$REPO/.github/ISSUE_TEMPLATE/config.yml" "$ROOT/.github/ISSUE_TEMPLATE/config.yml" v0.1.0
  chk 'only config.yml is newer than the mark' newer_eq "$T/22f.mark" ./.github/ISSUE_TEMPLATE/config.yml
  verdict INSTALL-2.2 f "a removed file is created again and nothing else is touched"
}
group t22f 'INSTALL-2.2 f'

# g
t22g() {
  newrepo 22g
  run_setup "$SETUP" --ref v0.1.0 --ruleset
  chk 'first run status 0' test "$RC" -eq 0
  snap "$REPO" "$T/snap.before"
  mark 22g
  : > "$STUB_LOG"
  STUB_RULESET_IDS=42
  run_setup "$SETUP" --ref v0.1.0 --ruleset
  chk 'status 0' test "$RC" -eq 0
  exp unchanged "ruleset protect-main" updated
  chk 'only the ruleset updated' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/22g.mark"
  chk 'no label written' no_creates
  chk 'the log holds the ruleset update' grep -q '^api -X PUT repos/owner/target/rulesets/42 ' "$STUB_LOG"
  verdict INSTALL-2.2 g "with --ruleset only the ruleset is written again"
}
group t22g 'INSTALL-2.2 g'

# h: trial break
t22h() {
  first_run 22h
  snap "$REPO" "$T/snap.before"
  mark 22h
  touch "$REPO/CLAUDE.md"
  CASE_BAD_SAVE=$CASE_BAD
  CASE_BAD=''
  chk 'the content snapshots are still equal' snap_eq "$T/snap.before"
  # the inner check, which must fail: nothing newer than the mark
  if newer_eq "$T/22h.mark"; then
    CASE_BAD="$CASE_BAD[the inner check passed on a touched file] "
  else
    chk 'the touched file is the one reported' test "$(cat "$T/newer.got")" = ./CLAUDE.md
  fi
  CASE_BAD="$CASE_BAD_SAVE$CASE_BAD"
  verdict INSTALL-2.2 h "trial break: a touched file is found by its modification time"
}
group t22h 'INSTALL-2.2 h'

# =====================================================================
# INSTALL-2.3: CLAUDE.md keeps the project's own text
# =====================================================================

TPL=$ROOT/templates/CLAUDE.gimli.md

# claude_case <letter> <description> <status>: init in $T/init, wanted in $T/want.
claude_case() {
  newrepo "23$1"
  cp "$T/init" "$REPO/CLAUDE.md"
  run_setup "$SETUP" --ref v0.1.0
  if [ "$3" = failed ]; then
    chk 'status 1' test "$RC" -eq 1
    chk 'a CLAUDE.md line on standard error' grep -q '^setup\.sh: CLAUDE\.md: ' "$T/err"
  else
    chk 'status 0' test "$RC" -eq 0
    chk 'standard error empty' err_empty
  fi
  exp created CLAUDE.md "$3"
  chk "CLAUDE.md: $3, every other item created" out_is_exp
  chk 'CLAUDE.md byte for byte' cmp -s "$T/want" "$REPO/CLAUDE.md"
  files_ok v0.1.0 claude
  verdict INSTALL-2.3 "$1" "$2"
}

own() { printf '# My project\n\nOur own rules.\n'; }

# a
t23a() {
  own > "$T/init"
  { own; echo; block "$TPL"; } > "$T/want"
  claude_case a "the block is appended to the project's own text" updated
}
group t23a 'INSTALL-2.3 a'

# b
t23b() {
  newrepo 23b
  own > "$REPO/CLAUDE.md"
  run_setup "$SETUP" --ref v0.1.0
  chk 'first run status 0' test "$RC" -eq 0
  mkplugin "$T/pl-b"
  { tr -d '\r' < "$TPL" | awk '{ print }'; echo 'Extra rule.'; } > "$T/pl-b/templates/CLAUDE.gimli.md"
  { printf '# My project\n\nOur own rules.\nEdited.\n\n'; block "$TPL"; printf 'After the block.\n'; } > "$REPO/CLAUDE.md"
  { printf '# My project\n\nOur own rules.\nEdited.\n\n'; block "$T/pl-b/templates/CLAUDE.gimli.md"; printf 'After the block.\n'; } > "$T/want"
  PL=$T/pl-b
  run_setup "$T/pl-b/scripts/setup.sh" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged CLAUDE.md updated
  chk 'CLAUDE.md updated, the rest unchanged' out_is_exp
  chk 'CLAUDE.md byte for byte' cmp -s "$T/want" "$REPO/CLAUDE.md"
  verdict INSTALL-2.3 b "a new template replaces only the lines between the markers"
}
group t23b 'INSTALL-2.3 b'

# c
t23c() {
  printf 'Our own rules.' > "$T/init"
  { printf 'Our own rules.\n\n'; block "$TPL"; } > "$T/want"
  claude_case c "a file without a final newline gets one before the block" updated
}
group t23c 'INSTALL-2.3 c'

# d
t23d() {
  : > "$T/init"
  block "$TPL" > "$T/want"
  claude_case d "an empty file becomes the block alone" updated
}
group t23d 'INSTALL-2.3 d'

# e
t23e() {
  newrepo 23e
  { own; echo; block "$TPL"; } > "$T/want.lf"
  cp "$T/want.lf" "$REPO/CLAUDE.md"
  tocrlf "$REPO/CLAUDE.md"
  cp "$REPO/CLAUDE.md" "$T/want"
  mark 23e
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created CLAUDE.md unchanged
  chk 'CLAUDE.md unchanged, the rest created' out_is_exp
  chk 'CLAUDE.md byte for byte' cmp -s "$T/want" "$REPO/CLAUDE.md"
  chk 'CLAUDE.md not newer than the mark' test -z "$(cd "$REPO" && find CLAUDE.md -newer "$T/23e.mark")"
  verdict INSTALL-2.3 e "a CRLF file with a matching block is left alone"
}
group t23e 'INSTALL-2.3 e'

# f
t23f() {
  { own; echo; block "$TPL" | awk 'NR == 2 { print "EDITED BY HAND"; next } { print }'; printf 'Tail.\n'; } > "$T/init"
  { own; echo; block "$TPL"; printf 'Tail.\n'; } > "$T/want"
  claude_case f "a hand-edited block is put back and the rest kept" updated
}
group t23f 'INSTALL-2.3 f'

# g
t23g() {
  { own; block "$TPL"; printf 'More own text.\n'; } > "$T/init"
  cp "$T/init" "$T/want"
  claude_case g "a matching block in the middle is unchanged" unchanged
}
group t23g 'INSTALL-2.3 g'

# h
t23h() {
  { own; printf '%s\n' 'We keep `<!-- gimli:begin -->` markers.' '<!-- gimli:begin --> '; } > "$T/init"
  { cat "$T/init"; echo; block "$TPL"; } > "$T/want"
  claude_case h "lines that only look like markers are not markers" updated
}
group t23h 'INSTALL-2.3 h'

# i
t23i() {
  { own; echo '<!-- gimli:begin -->'; echo 'half a block'; } > "$T/init"
  cp "$T/init" "$T/want"
  claude_case i "a begin marker without an end marker fails" failed
}
group t23i 'INSTALL-2.3 i'

# j
t23j() {
  { own; echo '<!-- gimli:end -->'; echo 'middle'; echo '<!-- gimli:begin -->'; } > "$T/init"
  cp "$T/init" "$T/want"
  claude_case j "an end marker before the begin marker fails" failed
  { own; block "$TPL"; block "$TPL"; } > "$T/init"
  cp "$T/init" "$T/want"
  claude_case j "two complete blocks fail" failed
}
group t23j 'INSTALL-2.3 j'

# =====================================================================
# INSTALL-2.4: settings it cannot merge
# =====================================================================

# settings_case <letter> <description> <ref>: initial settings in $T/init.
settings_case() {
  newrepo "24$1"
  mkdir -p "$REPO/.claude"
  cp "$T/init" "$REPO/.claude/settings.json"
  mark "24$1"
  run_setup "$SETUP" --ref "$3"
  chk 'status 1' test "$RC" -eq 1
  exp created .claude/settings.json failed
  chk 'settings failed, the rest created' out_is_exp
  { printf '%s\n' "$MSG"; render "$ROOT/templates/settings.json" "$3"; } > "$T/want.err"
  chk 'standard error is the message and the template' cmp -s "$T/want.err" "$T/err"
  chk 'settings byte for byte' cmp -s "$T/init" "$REPO/.claude/settings.json"
  chk 'settings not newer than the mark' test -z "$(cd "$REPO" && find .claude/settings.json -newer "$T/24$1.mark")"
  files_ok "$3" settings
  verdict INSTALL-2.4 "$1" "$2"
}

own_settings() {
  cat <<'EOF'
{
    "model": "opus",
    "enabledPlugins": { "gimli@gimli": true, "other@x": false },
    "extraKnownMarketplaces": {
        "gimli": { "source": { "repo": "schalkje/Gimli", "ref": "v0.1.0", "source": "github" } }
    }
}
EOF
}

# a
t24a() {
  printf '{\n  "permissions": { "allow": [] }\n}\n' > "$T/init"
  settings_case a "settings without the entries fail and are not touched" v0.1.0
}
group t24a 'INSTALL-2.4 a'

# b
t24b() {
  newrepo 24b
  mkdir -p "$REPO/.claude"
  own_settings > "$REPO/.claude/settings.json"
  own_settings > "$T/init"
  mark 24b
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created .claude/settings.json unchanged
  chk 'settings unchanged, the rest created' out_is_exp
  chk 'settings byte for byte' cmp -s "$T/init" "$REPO/.claude/settings.json"
  chk 'settings not newer than the mark' test -z "$(cd "$REPO" && find .claude/settings.json -newer "$T/24b.mark")"
  files_ok v0.1.0 settings
  verdict INSTALL-2.4 b "settings that hold the entries are left alone"
}
group t24b 'INSTALL-2.4 b'

# c
t24c() {
  own_settings | sed 's|"gimli": {|"other": { "source": { "repo": "x/y", "ref": "main", "source": "github" } }, "gimli": {|' > "$T/init"
  settings_case c "settings with the entries for another ref and a second ref key fail" v0.2.0
}
group t24c 'INSTALL-2.4 c'

# d
t24d() {
  own_settings | sed 's/"gimli@gimli": true/"gimli@gimli": false/' > "$T/init"
  settings_case d "settings that disable the plugin fail" v0.1.0
}
group t24d 'INSTALL-2.4 d'

# e
t24e() {
  : > "$T/init"
  settings_case e "an empty settings file is never overwritten" v0.1.0
}
group t24e 'INSTALL-2.4 e'

# f
t24f() {
  first_run 24f
  tocrlf "$REPO/.claude/settings.json"
  cp "$REPO/.claude/settings.json" "$T/init"
  mark 24f
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'settings byte for byte' cmp -s "$T/init" "$REPO/.claude/settings.json"
  chk 'settings not newer than the mark' test -z "$(cd "$REPO" && find .claude/settings.json -newer "$T/24f.mark")"
  verdict INSTALL-2.4 f "the settings setup wrote, in CRLF, are unchanged"
}
group t24f 'INSTALL-2.4 f'

# g
t24g() {
  newrepo 24g
  mkdir -p "$REPO/.claude"
  printf '{"x": 1}\n' > "$REPO/.claude/settings.local.json"
  cp "$REPO/.claude/settings.local.json" "$T/init"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  exp created
  chk 'settings created' out_is_exp
  chk 'settings.local.json byte for byte' cmp -s "$T/init" "$REPO/.claude/settings.local.json"
  files_ok v0.1.0
  verdict INSTALL-2.4 g "settings.local.json is never read or written"
}
group t24g 'INSTALL-2.4 g'

# =====================================================================
# INSTALL-2.5: ruleset only when asked
# =====================================================================

# a
t25a() {
  newrepo 25a
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  exp created
  chk 'ruleset skipped' out_is_exp
  chk 'ruleset line' grep -qx 'ruleset protect-main: skipped' "$T/out"
  chk 'no api or repo view call' test -z "$(awk '$1 == "api" || ($1 == "repo" && $2 == "view")' "$STUB_LOG")"
  chk 'no ruleset input' test ! -e "$STUB_INPUT"
  verdict INSTALL-2.5 a "without --ruleset the ruleset is skipped and gh is not asked"
}
group t25a 'INSTALL-2.5 a'

# ruleset_run <letter> <description> <status> <args>...
ruleset_run() {
  _l=$1
  _d=$2
  _s=$3
  shift 3
  newrepo "25$_l"
  case $_s in
    updated) STUB_RULESET_IDS=42 ;;
    failed) STUB_RULESET_IDS='1
2' ;;
  esac
  run_setup "$SETUP" "$@"
  if [ "$_s" = failed ]; then
    chk 'status 1' test "$RC" -eq 1
    chk 'protect-main.sh reports 2 rulesets' grep -q '2 rulesets named protect-main in owner/target' "$T/err"
  else
    chk 'status 0' test "$RC" -eq 0
  fi
  exp created "ruleset protect-main" "$_s"
  chk "ruleset $_s, the rest created" out_is_exp
  files_ok v0.1.0
  chk 'standard output holds only item lines' lines_in "$T/out" 23
}

# b
t25b() {
  ruleset_run b x created --ref v0.1.0 --ruleset
  chk 'the calls in order' log_in_order \
    'repo view --json nameWithOwner --jq <jq>' \
    'api -X PATCH repos/owner/target ' \
    'api --paginate repos/owner/target/rulesets?includes_parents=false --jq <jq>' \
    'api -X POST repos/owner/target/rulesets --input - --jq <jq>'
  chk 'the ruleset is sent' grep -qF '"name": "protect-main"' "$STUB_INPUT"
  verdict INSTALL-2.5 b "--ruleset creates the ruleset through protect-main.sh"
}
group t25b 'INSTALL-2.5 b'

# c
t25c() {
  ruleset_run c x updated --ref v0.1.0 --ruleset
  chk 'the ruleset is put' grep -qxF 'api -X PUT repos/owner/target/rulesets/42 --input - --jq <jq>' "$STUB_LOG"
  verdict INSTALL-2.5 c "--ruleset updates an existing ruleset"
}
group t25c 'INSTALL-2.5 c'

# d
t25d() {
  ruleset_run d x created --ruleset --ref v0.1.0
  chk 'the ruleset is posted' grep -qxF 'api -X POST repos/owner/target/rulesets --input - --jq <jq>' "$STUB_LOG"
  verdict INSTALL-2.5 d "the options in the other order"
}
group t25d 'INSTALL-2.5 d'

# e
t25e() {
  ruleset_run e x failed --ref v0.1.0 --ruleset
  verdict INSTALL-2.5 e "two rulesets of the name fail the ruleset item only"
}
group t25e 'INSTALL-2.5 e'

# =====================================================================
# INSTALL-3.1: default ref
# =====================================================================

# a
t31a() {
  newrepo 31a
  run_setup "$SETUP"
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok "$V"
  chk 'ci.yml names the default ref' grep -qF "$V" "$REPO/.github/workflows/ci.yml"
  chk '13 label creates' creates $LABELS
  verdict INSTALL-3.1 a "the default ref is v and the version of plugin.json"
}
group t31a 'INSTALL-3.1 a'

# b
t31b() {
  newrepo 31b
  mkplugin "$T/pl9" 9.8.7
  PL=$T/pl9
  SETUP=$T/pl9/scripts/setup.sh
  run_setup "$SETUP"
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok v9.8.7
  chk 'ci.yml names v9.8.7' grep -qF v9.8.7 "$REPO/.github/workflows/ci.yml"
  verdict INSTALL-3.1 b "the default follows plugin.json"
}
group t31b 'INSTALL-3.1 b'

# c
t31c() {
  newrepo 31c
  run_setup "$SETUP" --ref "$OTHER"
  chk 'first run status 0' test "$RC" -eq 0
  : > "$STUB_LOG"
  run_setup "$SETUP"
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp_update
  chk 'settings, workflows and templates that name the ref updated, the rest unchanged' out_is_exp
  files_ok "$V"
  chk 'no label written' no_creates
  verdict INSTALL-3.1 c "no --ref means the default, not the pin already there"
}
group t31c 'INSTALL-3.1 c'

# d
t31de() {
  _n=0
  for _kind in version-1.2 no-version no-plugin-json; do
    _n=$((_n + 1))
    newrepo "31d$_n"
    CTX="$_kind: "
    case $_kind in
      version-1.2) mkplugin "$T/pl-d$_n" 1.2 ;;
      no-version)
        mkplugin "$T/pl-d$_n"
        sed '/"version"/d' "$T/pl-d$_n/.claude-plugin/plugin.json" > "$T/pl-d$_n/pj.tmp"
        mv "$T/pl-d$_n/pj.tmp" "$T/pl-d$_n/.claude-plugin/plugin.json" ;;
      no-plugin-json)
        mkplugin "$T/pl-d$_n"
        rm "$T/pl-d$_n/.claude-plugin/plugin.json" ;;
    esac
    run_setup "$T/pl-d$_n/scripts/setup.sh"
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    chk 'one line' lines_in "$T/err" 1
    chk 'starts with setup.sh: ' grep -q '^setup\.sh: ' "$T/err"
    chk 'names .claude-plugin/plugin.json' grep -qF '.claude-plugin/plugin.json' "$T/err"
    chk 'nothing written' nothing_written
    chk 'no gh call' log_empty
  done
  verdict INSTALL-3.1 d "a missing or malformed version exits 2 and writes nothing"

  # e
  newrepo 31e
  PL=$T/pl-d3
  SETUP=$T/pl-d3/scripts/setup.sh
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk 'items created' out_is_exp
  files_ok v0.1.0
  verdict INSTALL-3.1 e "plugin.json is read only for the default"
}
group t31de 'INSTALL-3.1 d'

# =====================================================================
# INSTALL-3.2: update to another ref
# =====================================================================

# no_old_left <old> <new>: no written file holds <old>, except a workflow
# whose own source holds it whatever the ref (an action pinned by a commit).
no_old_left() {
  grep -rlF "$1" --exclude-dir=.git "$REPO" 2> /dev/null > "$T/old.hits"
  while IFS= read -r _h; do
    case $_h in
      */.github/workflows/*)
        _w=${_h##*/}
        if render "$PL/templates/workflows/$_w" "$2" | grep -qF "$1"; then continue; fi ;;
    esac
    return 1
  done < "$T/old.hits"
  return 0
}

# upd_expected: the changed paths of a ref change, as "./" paths.
upd_paths() {
  echo ./.claude/settings.json
  refd
  for _w in $REFD; do echo "./.github/workflows/$_w"; done
  linked
  for _w in $LINKED; do echo "./$_w"; done
}

# ref_change <ref> <old>: run with --ref <ref> on the repository, expecting an update.
ref_change() {
  _new=$1
  _old=$2
  snap "$REPO" "$T/snap.before"
  mark "32x$$"
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref "$_new"
  chk "$_new: status 0" test "$RC" -eq 0
  chk "$_new: standard error empty" err_empty
  exp_update
  chk "$_new: settings, workflows and templates that name the ref updated" out_is_exp
  files_ok "$_new"
  chk "$_new: no $_old left" no_old_left "$_old" "$_new"
  upd_paths > "$T/upd.paths"
  # shellcheck disable=SC2046
  chk "$_new: only those files changed" changed_eq "$T/snap.before" $(cat "$T/upd.paths")
  # shellcheck disable=SC2046
  chk "$_new: only those files are newer" newer_eq "$T/32x$$.mark" $(cat "$T/upd.paths")
  chk "$_new: no label written" log_only_list
}

# a
t32abcd() {
  first_run 32a
  ref_change v0.2.0 v0.1.0
  for _f in ISSUE_TEMPLATE/work-item.yml PULL_REQUEST_TEMPLATE.md; do
    chk "${_f##*/} links v0.2.0" holds "$REPO/.github/$_f" schalkje/Gimli/blob/v0.2.0/docs/lifecycle.md
    chk "${_f##*/} holds no v0.1.0" lacks "$REPO/.github/$_f" v0.1.0
  done
  verdict INSTALL-3.2 a "a new ref updates the settings, workflows and templates that name it"

  # b
  snap "$REPO" "$T/snap.before"
  mark 32b
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.2.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp unchanged
  chk 'every item unchanged' out_is_exp
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/32b.mark"
  chk 'only label list in the log' log_only_list
  verdict INSTALL-3.2 b "the same new ref again changes nothing"

  # c
  ref_change v0.1.0 v0.2.0
  verdict INSTALL-3.2 c "going back to the old ref is an update too"

  # d
  ref_change 3d3c42e5aac5ba805825da76410c181273ba90b1 v0.1.0
  ref_change feature/x 3d3c42e5aac5ba805825da76410c181273ba90b1
  chk 'ci.yml names feature/x' grep -qF feature/x "$REPO/.github/workflows/ci.yml"
  verdict INSTALL-3.2 d "a commit and a branch are written as given"
}
group t32abcd 'INSTALL-3.2 a'

# e
t32e() {
  newrepo 32e
  mkplugin "$T/pl-plain"
  printf 'name: plain\non: push\n' > "$T/pl-plain/templates/workflows/plain.yml"
  PL=$T/pl-plain
  SETUP=$T/pl-plain/scripts/setup.sh
  run_setup "$SETUP" --ref v0.1.0
  chk 'first run status 0' test "$RC" -eq 0
  exp created
  chk 'first run: every item created' out_is_exp
  chk 'plain.yml written' test -f "$REPO/.github/workflows/plain.yml"
  ref_change v0.2.0 v0.1.0
  chk 'plain.yml unchanged' grep -qx '.github/workflows/plain.yml: unchanged' "$T/out"
  verdict INSTALL-3.2 e "a workflow without the ref is created and then left alone"
}
group t32e 'INSTALL-3.2 e'

# =====================================================================
# INSTALL-3.3: move the ref in settings setup did not write
# =====================================================================

# a
t33a() {
  newrepo 33a
  mkdir -p "$REPO/.claude"
  own_settings > "$REPO/.claude/settings.json"
  own_settings | sed 's/"ref": "v0.1.0"/"ref": "v0.2.0"/' > "$T/want.settings"
  run_setup "$SETUP" --ref v0.2.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  chk 'settings updated' grep -qx '.claude/settings.json: updated' "$T/out"
  chk 'only the ref changed' cmp -s "$T/want.settings" "$REPO/.claude/settings.json"
  mark 33a
  run_setup "$SETUP" --ref v0.2.0
  chk 'second run: settings unchanged' grep -qx '.claude/settings.json: unchanged' "$T/out"
  chk 'second run: settings not newer than the mark' test -z "$(cd "$REPO" && find .claude/settings.json -newer "$T/33a.mark")"
  verdict INSTALL-3.3 a "the ref of settings setup did not write moves, and nothing else"
}
group t33a 'INSTALL-3.3 a'

# =====================================================================
# INSTALL-2.6: Build's worktrees are ignored
# =====================================================================

# again <mark name> [mark]: the second run, same arguments: all unchanged, nothing written.
again() {
  snap "$REPO" "$T/snap.before"
  if [ -n "${2:-}" ]; then mark "$1"; fi
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0
  chk 'second run status 0' test "$RC" -eq 0
  chk 'second run standard error empty' err_empty
  exp unchanged
  chk 'second run: every item unchanged' out_is_exp
  chk 'second run: the snapshots are equal' snap_eq "$T/snap.before"
  if [ -n "${2:-}" ]; then
    chk 'second run: nothing newer than the mark' newer_eq "$T/$1.mark"
  fi
}

# files_are: the files of REPO are those of a first run, .gitignore included.
files_are() {
  {
    for _f in "$PL"/.github/ISSUE_TEMPLATE/*; do echo "./.github/ISSUE_TEMPLATE/${_f##*/}"; done
    echo ./.github/PULL_REQUEST_TEMPLATE.md
    for _f in "$PL"/templates/workflows/*; do echo "./.github/workflows/${_f##*/}"; done
    echo ./.claude/settings.json
    echo ./CLAUDE.md
    echo ./.gitignore
  } | LC_ALL=C sort > "$T/files.want"
  (cd "$REPO" && find . -name .git -prune -o -type f -print) | LC_ALL=C sort > "$T/files.got"
  cmp -s "$T/files.want" "$T/files.got"
}

GI_COUNT=1
GI_MARK1=''
GI_MARK2=''

# gi_run <id> <status>: fixture in $T/init (absent: no .gitignore), wanted in $T/want.
gi_run() {
  newrepo "26$1"
  if [ -e "$T/init" ]; then cp "$T/init" "$REPO/.gitignore"; fi
  if [ -n "$GI_MARK1" ]; then mark "26$1"; fi
  run_setup "$SETUP" --ref v0.1.0
  cp "$T/out" "$T/out.first"
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created .gitignore "$2"
  chk ".gitignore: $2, every other item created" out_is_exp
  chk '.gitignore byte for byte' cmp -s "$T/want" "$REPO/.gitignore"
  chk 'entry count' test "$(entry_count "$REPO/.gitignore")" = "$GI_COUNT"
  files_ok v0.1.0 gitignore
  if [ -n "$GI_MARK1" ]; then
    chk '.gitignore not newer than the mark' test -z "$(cd "$REPO" && find .gitignore -newer "$T/26$1.mark")"
  fi
  again "26${1}b" "$GI_MARK2"
}

# gi_case <letter> <description> <status>
gi_case() {
  gi_run "$1" "$3"
  verdict INSTALL-2.6 "$1" "$2"
}

# gi_fix <id> <status> <count> <fixture> [<wanted>]: printf %b texts.
gi_fix() {
  printf '%b' "$4" > "$T/init"
  if [ $# -ge 5 ]; then printf '%b' "$5" > "$T/want"; else cp "$T/init" "$T/want"; fi
  GI_COUNT=$3
  gi_run "$1" "$2"
  GI_COUNT=1
}

# a
t26a() {
  rm -f "$T/init"
  printf '.claude/worktrees/\n' > "$T/want"
  GI_MARK2=1
  gi_run a created
  GI_MARK2=''
  chk '23 lines' lines_in "$T/out.first" 23
  chk 'CLAUDE.md, .gitignore, ruleset on consecutive lines' awk '
    index($0, "CLAUDE.md: ") == 1 { a = NR }
    index($0, ".gitignore: ") == 1 { b = NR }
    index($0, "ruleset protect-main") == 1 { c = NR }
    END { exit !(a > 0 && b == a + 1 && c == b + 1) }' "$T/out.first"
  chk '19 bytes' test "$(wc -c < "$REPO/.gitignore" | tr -d ' ')" -eq 19
  chk 'git ignores the worktrees' git -C "$REPO" check-ignore -q .claude/worktrees/x
  chk 'the files are those of a first run plus .gitignore' files_are
  chk 'nothing staged or committed' no_staged
  verdict INSTALL-2.6 a "no .gitignore is created with the entry, after CLAUDE.md"
}
group t26a 'INSTALL-2.6 a'

# b
t26b() {
  printf 'node_modules/\n*.log\n' > "$T/init"
  printf 'node_modules/\n*.log\n.claude/worktrees/\n' > "$T/want"
  gi_run b updated
  chk 'git ignores the worktrees' git -C "$REPO" check-ignore -q .claude/worktrees/x
  verdict INSTALL-2.6 b "the entry is appended to a .gitignore without it"
}
group t26b 'INSTALL-2.6 b'

# c
t26c() {
  printf 'node_modules/\n.claude/worktrees/\n*.log\n' > "$T/init"
  cp "$T/init" "$T/want"
  GI_MARK1=1
  gi_case c "a .gitignore with the entry is left alone" unchanged
  GI_MARK1=''
}
group t26c 'INSTALL-2.6 c'

# d
t26d() {
  _n=0
  GI_MARK1=1
  for _fx in '/.claude/worktrees/\n' '.claude/worktrees\n' '/.claude/worktrees\n'; do
    _n=$((_n + 1))
    CTX="$_fx: "
    gi_fix "d$_n" unchanged 0 "node_modules/\\n$_fx"
  done
  GI_MARK1=''
  verdict INSTALL-2.6 d "the other forms of the entry are recognised"
}
group t26d 'INSTALL-2.6 d'

# e
t26e() {
  _n=0
  GI_MARK1=1
  for _fx in 'node_modules/\n.claude/worktrees/' 'node_modules/\n.claude/worktrees'; do
    _n=$((_n + 1))
    CTX="$_fx: "
    _c=1
    if [ "$_n" -eq 2 ]; then _c=0; fi
    gi_fix "e$_n" unchanged "$_c" "$_fx"
  done
  GI_MARK1=''
  verdict INSTALL-2.6 e "an entry on a last line without a newline is seen"
}
group t26e 'INSTALL-2.6 e'

# f
t26f() {
  CTX='build: '
  gi_fix f1 updated 1 'build/\ndist/' 'build/\ndist/\n.claude/worktrees/\n'
  CTX='dist: '
  gi_fix f2 updated 1 'dist/' 'dist/\n.claude/worktrees/\n'
  verdict INSTALL-2.6 f "a last line without a newline is ended before the entry"
}
group t26f 'INSTALL-2.6 f'

# g
t26g() {
  gi_fix g updated 1 'node_modules/\r\n*.log\r\n' 'node_modules/\r\n*.log\r\n.claude/worktrees/\r\n'
  verdict INSTALL-2.6 g "a CRLF .gitignore gets the entry in CRLF"
}
group t26g 'INSTALL-2.6 g'

# h
t26h() {
  gi_fix h updated 1 'build/\r\ndist' 'build/\r\ndist\r\n.claude/worktrees/\r\n'
  verdict INSTALL-2.6 h "a CRLF .gitignore without a last newline gets a CRLF first"
}
group t26h 'INSTALL-2.6 h'

# i
t26i() {
  _n=0
  for _fx in 'node_modules/\r\n.claude/worktrees/\r\n' '*.log\r\n/.claude/worktrees\r\n' 'a\r\n.claude/worktrees/'; do
    _n=$((_n + 1))
    CTX="$_fx: "
    _c=1
    if [ "$_n" -eq 2 ]; then _c=0; fi
    gi_fix "i$_n" unchanged "$_c" "$_fx"
  done
  verdict INSTALL-2.6 i "a CR does not hide the entry"
}
group t26i 'INSTALL-2.6 i'

# j
t26j() {
  gi_fix j updated 1 '' '.claude/worktrees/\n'
  verdict INSTALL-2.6 j "an empty .gitignore becomes the entry alone"
}
group t26j 'INSTALL-2.6 j'

# k
t26k() {
  _n=0
  for _fx in '.claude/\n' '.claude/*\n' '.claude/worktrees/*\n' '# .claude/worktrees/\n' '!.claude/worktrees/\n' 'docs/.claude/worktrees/\n' ' .claude/worktrees/\n' '.claude/worktrees/ \n'; do
    _n=$((_n + 1))
    in_part "$_n" 4 || continue
    CTX="$_fx: "
    gi_fix "k$_n" updated 1 "$_fx" "$_fx.claude/worktrees/\\n"
  done
  part_verdict
}
split t26k 4 INSTALL-2.6 k 'rules that are not the entry are not taken for it'

# l
t26l() {
  CTX='LF first: '
  gi_fix l1 updated 1 'a\nb\r\n' 'a\nb\r\n.claude/worktrees/\n'
  CTX='CRLF first: '
  gi_fix l2 updated 1 'a\r\nb\n' 'a\r\nb\n.claude/worktrees/\r\n'
  verdict INSTALL-2.6 l "the ending of the first line decides"
}
group t26l 'INSTALL-2.6 l'

# m
t26m() {
  newrepo 26m
  mkdir -p "$REPO/sub/dir"
  printf '.claude/worktrees/\n' > "$REPO/.git/info/exclude"
  printf '.claude/worktrees/\n' > "$REPO/sub/dir/.gitignore"
  cp "$REPO/.git/info/exclude" "$T/m.exclude"
  cp "$REPO/sub/dir/.gitignore" "$T/m.sub"
  WD=$REPO/sub/dir
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
  exp created
  chk '.gitignore created' out_is_exp
  chk 'the top-level .gitignore is the entry' gitignore_is_entry
  chk 'sub/dir/.gitignore as it was' cmp -s "$T/m.sub" "$REPO/sub/dir/.gitignore"
  chk '.git/info/exclude as it was' cmp -s "$T/m.exclude" "$REPO/.git/info/exclude"
  files_ok v0.1.0
  again 26mb
  verdict INSTALL-2.6 m "only the top-level .gitignore counts and is written"
}
group t26m 'INSTALL-2.6 m'

# n
t26n() {
  newrepo 26n
  mkdir "$REPO/.gitignore"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 1' test "$RC" -eq 1
  exp created .gitignore failed
  chk '.gitignore failed, the rest created' out_is_exp
  chk 'a .gitignore line on standard error' grep -q '^setup\.sh: \.gitignore: ' "$T/err"
  chk 'the directory is still an empty directory' test -d "$REPO/.gitignore" -a -z "$(ls -A "$REPO/.gitignore")"
  files_ok v0.1.0 gitignore
  verdict INSTALL-2.6 n "a .gitignore that is a directory fails alone"
}
group t26n 'INSTALL-2.6 n'

# =====================================================================
# INSTALL-2.7: CLAUDE.md keeps its line ending
# =====================================================================

C7_END=crlf
C7_MARK=''
C7_PL=''

own_crlf() { printf '# My project\r\n\r\nOur own rules.\r\n'; }
block_crlf() { block "$TPL" | crlf; }
mixed_v010() { own_crlf; printf '\n'; block "$TPL"; }
not_crlf() { ! ends_crlf "$1"; }

# cl7_run <id> <status>: fixture in $T/init (absent: no CLAUDE.md), wanted in $T/want.
cl7_run() {
  newrepo "27$1"
  if [ -n "$C7_PL" ]; then
    PL=$C7_PL
    SETUP=$C7_PL/scripts/setup.sh
  fi
  if [ -e "$T/init" ]; then cp "$T/init" "$REPO/CLAUDE.md"; fi
  if [ -n "$C7_MARK" ] && [ "$2" = unchanged ]; then mark "27$1"; fi
  run_setup "$SETUP" --ref v0.1.0
  if [ "$2" = failed ]; then
    chk 'status 1' test "$RC" -eq 1
    chk 'a CLAUDE.md line on standard error' grep -q '^setup\.sh: CLAUDE\.md: ' "$T/err"
  else
    chk 'status 0' test "$RC" -eq 0
    chk 'standard error empty' err_empty
  fi
  exp created CLAUDE.md "$2"
  chk "CLAUDE.md: $2, every other item created" out_is_exp
  if [ -e "$T/want" ]; then chk 'CLAUDE.md byte for byte' cmp -s "$T/want" "$REPO/CLAUDE.md"; fi
  case $C7_END in
    crlf) chk 'every line ends in CRLF' ends_crlf "$REPO/CLAUDE.md" ;;
    lf)
      chk 'no CR' has_no_cr "$REPO/CLAUDE.md"
      chk 'no 0d byte' no_0d "$REPO/CLAUDE.md" ;;
  esac
  files_ok v0.1.0 claude
  if [ -n "$C7_MARK" ] && [ "$2" = unchanged ]; then
    chk 'CLAUDE.md not newer than the mark' test -z "$(cd "$REPO" && find CLAUDE.md -newer "$T/27$1.mark")"
  fi
  if [ "$2" != failed ]; then
    again "27${1}b" "$C7_MARK"
  fi
}

cl7_reset() {
  C7_END=crlf
  C7_MARK=''
  C7_PL=''
}

# cl7 <letter> <description> <status>
cl7() {
  cl7_run "$1" "$3"
  verdict INSTALL-2.7 "$1" "$2"
  cl7_reset
}

# a
t27a() {
  own_crlf > "$T/init"
  { own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
  C7_MARK=1
  cl7 a "a CRLF file gets the block in CRLF" updated
}
group t27a 'INSTALL-2.7 a'

# b
t27b() {
  { own_crlf; block_crlf; printf 'More own text.\r\n'; } > "$T/init"
  cp "$T/init" "$T/want"
  C7_MARK=1
  cl7 b "a matching CRLF block is unchanged" unchanged
}
group t27b 'INSTALL-2.7 b'

# c
t27co() {
  mixed_v010 > "$T/init"
  { own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
  chk 'the fixture is mixed' not_crlf "$T/init"
  C7_MARK=1
  cl7_run c updated
  chk 'the files are those of a first run plus .gitignore' files_are
  cp "$REPO/CLAUDE.md" "$T/result7c"
  verdict INSTALL-2.7 c "the file v0.1.0 wrote is repaired to CRLF once"
  cl7_reset

  # o: trial break
  {
    mixed_v010 > "$T/mixed"
    CASE_BAD_SAVE=$CASE_BAD
    CASE_BAD=''
    if ends_crlf "$T/mixed"; then
      CASE_BAD="$CASE_BAD[ends_crlf passed on the mixed fixture] "
    fi
    printf '.claude/worktrees/\n.claude/worktrees/\n' > "$T/twice"
    if [ "$(entry_count "$T/twice")" = 1 ]; then
      CASE_BAD="$CASE_BAD[entry_count passed on a file with two entries] "
    fi
    chk 'entry_count prints 2' test "$(entry_count "$T/twice")" = 2
    chk 'ends_crlf holds on the result of c' ends_crlf "$T/result7c"
    CASE_BAD="$CASE_BAD_SAVE$CASE_BAD"
    verdict INSTALL-2.7 o "trial break: ends_crlf and entry_count can fail"
  } > "$T/later"
}
group t27co 'INSTALL-2.7 c'
LATER=$N

# d
t27d() {
  { mixed_v010; printf 'Tail.\r\n'; } > "$T/init"
  { own_crlf; printf '\r\n'; block_crlf; printf 'Tail.\r\n'; } > "$T/want"
  cl7 d "a repaired file keeps the text after the block" updated
}
group t27d 'INSTALL-2.7 d'

# e
t27e() {
  { own_crlf; printf '\r\n'; block "$TPL" | awk 'NR == 2 { print "EDITED BY HAND"; next } { print }' | crlf; printf 'Tail.\r\n'; } > "$T/init"
  { own_crlf; printf '\r\n'; block_crlf; printf 'Tail.\r\n'; } > "$T/want"
  cl7 e "a stale CRLF block is put back in CRLF" updated
}
group t27e 'INSTALL-2.7 e'

# f
t27f() {
  printf '# My project\r\n\r\nOur own rules.' > "$T/init"
  { own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
  cl7 f "a CRLF file without a final newline is ended with CRLF" updated
}
group t27f 'INSTALL-2.7 f'

# g
t27g() {
  printf '# My project\r\nOur own rules.\nMore.\r\n' > "$T/init"
  { printf '# My project\r\nOur own rules.\r\nMore.\r\n\r\n'; block_crlf; } > "$T/want"
  cl7 g "a CRLF file is CRLF throughout, its LF-only lines included" updated
}
group t27g 'INSTALL-2.7 g'

# h
t27h() {
  own > "$T/init"
  { own; echo; block "$TPL"; } > "$T/want"
  C7_END=lf
  cl7 h "an LF file stays LF" updated
}
group t27h 'INSTALL-2.7 h'

# i
t27i() {
  { own; block "$TPL"; printf 'More own text.\n'; } > "$T/init"
  cp "$T/init" "$T/want"
  C7_END=lf
  C7_MARK=1
  cl7 i "an LF file with a matching block is untouched" unchanged
}
group t27i 'INSTALL-2.7 i'

# j
t27j() {
  rm -f "$T/init"
  mkplugin "$T/pl-7j"
  for _f in $(source_files "$T/pl-7j"); do tocrlf "$_f"; done
  block "$TPL" > "$T/want"
  C7_END=lf
  C7_PL=$T/pl-7j
  cl7 j "a new CLAUDE.md is LF whatever the template holds" created
}
group t27j 'INSTALL-2.7 j'

# k
t27k() {
  printf '# My project\nOur own rules.\r\n' > "$T/init"
  rm -f "$T/want"
  C7_END=none
  cl7_run k updated
  awk '/^<!-- gimli:begin -->$/ { p = 1 } p { print } /^<!-- gimli:end -->$/ { p = 0 }' "$REPO/CLAUDE.md" > "$T/k.block"
  block "$TPL" > "$T/k.want"
  chk 'the block is LF and equals the block' cmp -s "$T/k.want" "$T/k.block"
  # Git Bash's awk drops CR on input, so check the block's bytes without it.
  k_no_cr() {
    _b=$(grep -n 'gimli:begin' "$REPO/CLAUDE.md" | cut -d: -f1)
    _e=$(grep -n 'gimli:end' "$REPO/CLAUDE.md" | cut -d: -f1)
    [ -n "$_b" ] && [ -n "$_e" ] || return 1
    ! head -n "$_e" "$REPO/CLAUDE.md" | tail -n +"$_b" | od -An -v -tx1 | grep -q ' 0d'
  }
  chk 'the block holds no CR byte' k_no_cr
  verdict INSTALL-2.7 k "the ending of the first line decides (LF)"
  cl7_reset
}
group t27k 'INSTALL-2.7 k'

# l
t27l() {
  { own_crlf; printf '<!-- gimli:begin -->\r\nhalf a block\r\n'; } > "$T/init"
  cp "$T/init" "$T/want"
  C7_END=none
  cl7 l "half a block fails and the file is not touched" failed
}
group t27l 'INSTALL-2.7 l'

# m
t27m() {
  { own_crlf; printf '\r\n'; } > "$T/init"
  { own_crlf; printf '\r\n\r\n'; block_crlf; } > "$T/want"
  cl7 m "one blank line is added after a file that ends with one" updated
}
group t27m 'INSTALL-2.7 m'

# n
t27n() {
  : > "$T/init"
  block "$TPL" > "$T/want"
  C7_END=lf
  cl7 n "an empty file becomes the block in LF" updated
}
group t27n 'INSTALL-2.7 n'

# o runs with c, above.
later

# =====================================================================
# INSTALL-2.8: templates name only what the target has
# INSTALL-3.4: the review plugin follows the ref
# =====================================================================

# Both read what one first run wrote, so they share a group.
t28_34() {
  first_run 28
  _gh=https://github.com/schalkje/Gimli/blob/v0.1.0
  _wi=$REPO/.github/ISSUE_TEMPLATE/work-item.yml
  _pr=$REPO/.github/PULL_REQUEST_TEMPLATE.md

  # INSTALL-2.8 a
  for _f in "$ROOT"/.github/ISSUE_TEMPLATE/* "$ROOT/.github/PULL_REQUEST_TEMPLATE.md"; do
    _w=$REPO/${_f#"$ROOT/"}
    chk "${_f##*/} is written" test -f "$_w"
    chk "${_f##*/} names no local path" no_local_path "$_w"
    chk "${_f##*/} holds no blob/main/" lacks "$_w" blob/main/
  done
  for _d in docs/lifecycle.md docs/risk-assessment.md; do
    chk "work-item.yml links $_d" holds "$_wi" "$_gh/$_d"
    chk "PR template links $_d" holds "$_pr" "$_gh/$_d"
  done
  chk 'PR template links scripts/trace.sh' holds "$_pr" "$_gh/scripts/trace.sh"
  verdict INSTALL-2.8 a "the written templates name no path of Gimli's except in a link at the ref"

  # INSTALL-2.8 b: trial break
  echo 'see docs/lifecycle.md' > "$T/bare"
  echo 'https://github.com/schalkje/Gimli/blob/main/docs/lifecycle.md' > "$T/main"
  echo "$_gh/docs/lifecycle.md" > "$T/pinned"
  chk 'a bare path is found' fails no_local_path "$T/bare"
  chk 'a link to main is found' fails no_local_path "$T/main"
  chk 'a link at the ref passes' no_local_path "$T/pinned"
  verdict INSTALL-2.8 b "trial break: a local path or a link to main is found"

  # INSTALL-3.4 a
  _rv=$REPO/.github/workflows/claude-code-review.yml
  chk 'the review workflow takes the plugin from a checkout at the ref' review_pinned "$_rv"
  verdict INSTALL-3.4 a "the review workflow loads its plugin from Gimli at the ref"

  # INSTALL-3.4 b: trial break
  sed 's|^\( *plugin_marketplaces:\).*|\1 "https://github.com/schalkje/Gimli.git"|' "$_rv" > "$T/unpinned.yml"
  chk 'the copy takes the default branch' holds "$T/unpinned.yml" 'plugin_marketplaces: "https://github.com/schalkje/Gimli.git"'
  chk 'the copy is refused' fails review_pinned "$T/unpinned.yml"
  verdict INSTALL-3.4 b "trial break: a marketplace of the default branch is refused"

  # INSTALL-3.4 d: a branch named as the release must not win from its tag
  chk 'a release is a full tag in both workflows' holds "$REPO/$CI" 'ref: "refs/tags/v0.1.0"'
  chk 'the settings keep the short name' holds "$REPO/.claude/settings.json" '"ref": "v0.1.0"'
  sed 's|refs/tags/||' "$_rv" > "$T/short.yml"
  chk 'trial break: the short name is refused' fails review_pinned "$T/short.yml"
  verdict INSTALL-3.4 d "a release is checked out as a tag, never as a branch of that name"

  # INSTALL-3.4 c: a pull request with its own .gimli
  for _wf in claude-code-review ci; do
    chk "$_wf.yml clears .gimli right before the checkout" clears_gimli "$REPO/.github/workflows/$_wf.yml"
  done
  sed 's|/\.gimli"|/.gimli/"|' "$_rv" > "$T/slash.yml"
  if [ "$(uname -s)" = Linux ]; then chk 'trial break: with a slash the link stays' fails clears_gimli "$T/slash.yml"; fi
  verdict INSTALL-3.4 c "a link, folder or file at .gimli is gone before the checkout of Gimli"
}
group t28_34 'INSTALL-2.8 a'

# =====================================================================
# INSTALL-2.9 to 2.13: the systems of the CI
# =====================================================================

U=ubuntu-latest
M=macos-latest
W=windows-latest
UMW="$U, $M, $W"
CI=.github/workflows/ci.yml

# ci_want <ref> <labels>: set CI_WANT to a file holding the rendered template
# of ci.yml with <labels> as its list of systems.
ci_want() {
  CI_WANT=$T/ci.want
  render "$PL/templates/workflows/ci.yml" "$1" | sed "s/^\( *os: \[\)[^]]*\]/\1$2]/" > "$CI_WANT"
}

# ci_is <ref> <labels>: ci.yml is that, byte for byte.
ci_is() {
  ci_want "$1" "$2"
  cmp -s "$CI_WANT" "$REPO/$CI"
}

# os_line <text>: <text> (printf %b) in place of the written os: line.
os_line() {
  printf '%b\n' "$1" > "$T/os.txt"
  awk -v f="$T/os.txt" '/^        os: \[/ { while ((getline l < f) > 0) print l; close(f); next } { print }' \
    "$REPO/$CI" > "$T/os.yml"
  cp "$T/os.yml" "$REPO/$CI"
}

# ci_run <args>...: run setup; status 0 and nothing on standard error.
ci_run() {
  : > "$STUB_LOG"
  run_setup "$SETUP" "$@"
  chk 'status 0' test "$RC" -eq 0
  chk 'standard error empty' err_empty
}

# ci_set <case> <list>: a fresh repository set up with --ci-systems <list>.
ci_set() {
  newrepo "$1"
  ci_run --ref v0.1.0 --ci-systems "$2"
}

# ci_kept <mark>: nothing was written since the snapshot and the mark.
ci_kept() {
  chk 'the snapshots are equal' snap_eq "$T/snap.before"
  chk 'nothing newer than the mark' newer_eq "$T/$1.mark"
}

# INSTALL-2.9 a and f, printed after e.
t29af() {
  ci_set 29a windows
  exp created
  chk 'every item created' out_is_exp
  chk 'ci.yml runs on windows only' ci_is v0.1.0 "$W"
  chk 'the os: line' grep -qxF "        os: [$W]" "$REPO/$CI"
  files_ok v0.1.0 ci
  verdict INSTALL-2.9 a "a first run writes the chosen system"
  {
    chk 'the three systems are not found' fails ci_is v0.1.0 "$UMW"
    chk 'the chosen system is found' ci_is v0.1.0 "$W"
    verdict INSTALL-2.9 f "trial break: the comparison tells the lists apart"
  } > "$T/later"
}
group t29af 'INSTALL-2.9 a'
LATER=$N

t29b() {
  ci_set 29b1 windows,linux
  chk 'linux comes first' ci_is v0.1.0 "$U, $W"
  newrepo 29b2
  ci_run --ci-systems macos --ref v0.1.0
  chk 'the option before --ref' ci_is v0.1.0 "$M"
  verdict INSTALL-2.9 b "the systems are written in a fixed order"
}
group t29b 'INSTALL-2.9 b'

t29c() {
  ci_set 29c windows,macos,linux
  chk 'the three systems' ci_is v0.1.0 "$UMW"
  verdict INSTALL-2.9 c "all three can be chosen, macOS included"
}
group t29c 'INSTALL-2.9 c'

t29d() {
  ci_set 29d windows
  snap "$REPO" "$T/snap.before"
  ci_run --ref v0.1.0 --ci-systems macos,linux
  exp unchanged "$CI" updated
  chk 'only ci.yml updated' out_is_exp
  chk 'the new systems' ci_is v0.1.0 "$U, $M"
  chk 'only ci.yml changed' changed_eq "$T/snap.before" "./$CI"
  verdict INSTALL-2.9 d "another choice replaces the systems"
}
group t29d 'INSTALL-2.9 d'

t29e() {
  ci_set 29e windows
  snap "$REPO" "$T/snap.before"
  mark 29e
  ci_run --ref v0.1.0 --ci-systems windows
  exp unchanged
  chk 'every item unchanged' out_is_exp
  ci_kept 29e
  verdict INSTALL-2.9 e "the same choice again writes nothing"
}
group t29e 'INSTALL-2.9 e'
later

t210a() {
  ci_set 210a windows
  snap "$REPO" "$T/snap.before"
  mark 210a
  ci_run --ref v0.1.0
  exp unchanged
  chk 'every item unchanged' out_is_exp
  ci_kept 210a
  verdict INSTALL-2.10 a "a run without the option keeps the systems"
}
group t210a 'INSTALL-2.10 a'

t210b() {
  ci_set 210b windows
  ci_run --ref v0.2.0
  exp_update
  chk 'ci.yml and the other items of a new ref updated' out_is_exp
  chk 'the systems kept at the new ref' ci_is v0.2.0 "$W"
  verdict INSTALL-2.10 b "another ref keeps the systems"
}
group t210b 'INSTALL-2.10 b'

t210c() {
  ci_set 210c macos,windows
  tocrlf "$REPO/$CI"
  cp "$REPO/$CI" "$T/ci.before"
  ci_run --ref v0.1.0
  exp unchanged
  chk 'CRLF: every item unchanged' out_is_exp
  chk 'CRLF: ci.yml kept byte for byte' cmp -s "$T/ci.before" "$REPO/$CI"
  ci_run --ref v0.2.0
  exp_update
  chk 'new ref: updated' out_is_exp
  chk 'new ref: the systems kept, in LF' ci_is v0.2.0 "$M, $W"
  verdict INSTALL-2.10 c "a CRLF ci.yml keeps the systems"
}
group t210c 'INSTALL-2.10 c'

t210d() {
  ci_set 210d windows
  os_line '          os:  [ windows-latest ,ubuntu-latest ]   # ours'
  ci_run --ref v0.1.0
  exp unchanged "$CI" updated
  chk 'only ci.yml updated' out_is_exp
  chk 'the systems of the edited line' ci_is v0.1.0 "$U, $W"
  verdict INSTALL-2.10 d "a choice edited by hand is kept"
}
group t210d 'INSTALL-2.10 d'

# The systems setup wrote by default before #485.
t210e() {
  ci_set 210e linux,macos,windows
  ci_run --ref v0.2.0
  exp_update
  chk 'new ref: updated' out_is_exp
  chk 'macOS is kept' ci_is v0.2.0 "$UMW"
  verdict INSTALL-2.10 e "a project that has macOS keeps it"
}
group t210e 'INSTALL-2.10 e'

t211a() {
  newrepo 211a
  ci_run --ref v0.1.0
  exp created
  chk 'every item created' out_is_exp
  chk 'Linux and Windows' ci_is v0.1.0 "$U, $W"
  chk 'ci.yml equals the rendered template' same_as_render "$REPO/$CI" "$ROOT/templates/workflows/ci.yml" v0.1.0
  ci_run --ref v0.1.0
  exp unchanged
  chk 'second run unchanged' out_is_exp
  verdict INSTALL-2.11 a "without a choice Linux and Windows run"
}
group t211a 'INSTALL-2.11 a'

t211b() {
  newrepo 211b
  mkdir -p "$REPO/.github/workflows"
  printf '%s\n' 'name: CI' 'on: push' 'jobs:' '  t:' '    runs-on: windows-latest' \
    '    steps:' '      - run: true' > "$REPO/$CI"
  ci_run --ref v0.1.0
  exp created "$CI" updated
  chk 'ci.yml updated' out_is_exp
  chk 'Linux and Windows' ci_is v0.1.0 "$U, $W"
  verdict INSTALL-2.11 b "a ci.yml without an os: line gets Linux and Windows"
}
group t211b 'INSTALL-2.11 b'

t211c() {
  first_run 211c1
  os_line '        # os: [windows-latest]'
  CTX='comment: '
  ci_run --ref v0.1.0
  exp unchanged "$CI" updated
  chk 'ci.yml updated' out_is_exp
  chk 'Linux and Windows' ci_is v0.1.0 "$U, $W"
  CTX=''
  first_run 211c2
  : > "$REPO/$CI"
  CTX='empty: '
  ci_run --ref v0.1.0
  exp unchanged "$CI" updated
  chk 'ci.yml updated' out_is_exp
  chk 'Linux and Windows' ci_is v0.1.0 "$U, $W"
  verdict INSTALL-2.11 c "a comment or an empty file is no choice"
}
group t211c 'INSTALL-2.11 c'

t211d() {
  for _v in ubuntu-latest self-hosted; do
    newrepo "211d$_v"
    mkdir -p "$REPO/.github/workflows"
    printf '%s\n' 'name: Ours' "        os: [$_v]" > "$REPO/$CI"
    CTX="$_v: "
    ci_run --ref v0.1.0
    exp created "$CI" updated
    chk 'ci.yml updated' out_is_exp
    chk 'Linux and Windows' ci_is v0.1.0 "$U, $W"
  done
  verdict INSTALL-2.11 d "a ci.yml that setup did not write is no choice"
}
group t211d 'INSTALL-2.11 d'

t212a() {
  _n=0
  for _v in solaris '' , linux, ,linux linux,,windows windows,windows linux,solaris \
      Windows ubuntu-latest 'linux, windows' --ruleset; do
    _n=$((_n + 1))
    newrepo "212a$_n"
    CTX="'$_v': "
    run_setup "$SETUP" --ref v0.1.0 --ci-systems "$_v"
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    printf '%s\n' "setup.sh: invalid CI systems '$_v'; give one or more of linux, macos and windows, separated by commas, each once" > "$T/want.err"
    chk 'the message' cmp -s "$T/want.err" "$T/err"
    chk 'nothing written' nothing_written
    chk 'no gh call' log_empty
  done
  verdict INSTALL-2.12 a "a wrong name exits 2, names the valid ones and writes nothing"
}
group t212a 'INSTALL-2.12 a'

t212b() {
  _n=0
  for _args in '--ci-systems' '--ci-systems linux --ci-systems windows' '--ci-systems=linux'; do
    _n=$((_n + 1))
    newrepo "212b$_n"
    CTX="$_args: "
    # shellcheck disable=SC2086
    run_setup "$SETUP" --ref v0.1.0 $_args
    chk 'status 2' test "$RC" -eq 2
    chk 'standard output empty' out_empty
    chk 'the synopsis on standard error' grep -qF "$SYNOPSIS" "$T/err"
    chk 'nothing written' nothing_written
    chk 'no gh call' log_empty
  done
  verdict INSTALL-2.12 b "a wrong use of the option is a usage error"
}
group t212b 'INSTALL-2.12 b'

t212c() {
  ci_set 212c windows
  snap "$REPO" "$T/snap.before"
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref v0.1.0 --ci-systems linux,solaris
  chk 'status 2' test "$RC" -eq 2
  chk 'nothing written' snap_eq "$T/snap.before"
  chk 'no gh call' log_empty
  verdict INSTALL-2.12 c "a wrong name leaves a set up repository alone"
}
group t212c 'INSTALL-2.12 c'

# ci_unreadable <ref>: the message for an os: line setup cannot read.
ci_unreadable() {
  printf '%s\n' "setup.sh: $CI: cannot read the CI systems back from its os: line; run setup again with --ref $1 --ci-systems <list> (linux, macos, windows)"
}

# ci_refused <ref>: run setup, which must fail ci.yml alone for its os: line,
# leave it byte for byte and not write it. EXP holds the expected items.
ci_refused() {
  cp "$REPO/$CI" "$T/ci.before"
  mark unreadable
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref "$1"
  chk 'status 1' test "$RC" -eq 1
  chk 'ci.yml failed' out_is_exp
  ci_unreadable "$1" > "$T/want.err"
  chk 'standard error is the message' cmp -s "$T/want.err" "$T/err"
  chk 'ci.yml byte for byte' cmp -s "$T/ci.before" "$REPO/$CI"
  chk 'ci.yml not newer than the mark' test -z "$(cd "$REPO" && find "$CI" -newer "$T/unreadable.mark")"
}

# INSTALL-2.13 a, one repository per part.
t213a() {
  _n=0
  for _v in \
      '        os: [self-hosted]' \
      '        os: [windows-latest, ubuntu-24.04]' \
      '        os: []' \
      '        os: [windows-latest,]' \
      '        os: [windows-latest, windows-latest]' \
      "        os: ['windows-latest']" \
      '        os: windows-latest' \
      '        os: ${{ fromJSON(vars.OS) }}' \
      '        os:\n          - windows-latest' \
      '        os: [ubuntu-latest,\n          windows-latest]' \
      '        "os": [windows-latest]' \
      '        matrix: { os: [windows-latest] }' \
      '        os: [windows-latest]\n        os: [windows-latest]' \
      '        os: [ubuntu-latest, windows-latest]\n        exclude:\n          - os: windows-latest'; do
    _n=$((_n + 1))
    in_part "$_n" 4 || continue
    ci_set "213a$_n" windows
    os_line "$_v"
    CTX="$_v: "
    exp unchanged "$CI" failed
    ci_refused v0.1.0
  done
  part_verdict
}
split t213a 4 INSTALL-2.13 a 'an os: line setup cannot read fails ci.yml and leaves it'

t213b() {
  newrepo 213b
  mkdir -p "$REPO/.github/workflows"
  printf '%s\n' "# Written by Gimli's setup (/gimli:setup); a later run of setup overwrites" \
    'os: [self-hosted]' > "$REPO/$CI"
  exp created "$CI" failed
  ci_refused v0.1.0
  verdict INSTALL-2.13 b "the other items are handled in a repository not yet set up"
}
group t213b 'INSTALL-2.13 b'

t213c() {
  first_run 213c
  os_line '        os: [self-hosted]'
  tocrlf "$REPO/$CI"
  exp unchanged "$CI" failed
  ci_refused v0.1.0
  verdict INSTALL-2.13 c "a CRLF ci.yml is left with its carriage returns"
}
group t213c 'INSTALL-2.13 c'

t213d() {
  first_run 213d
  os_line '        os: [self-hosted]'
  exp_update
  _line="$CI: updated"
  EXP=${EXP%%"$_line"*}"$CI: failed"${EXP#*"$_line"}
  ci_refused v0.2.0
  chk 'still at v0.1.0' holds "$REPO/$CI" 'ref: "refs/tags/v0.1.0"'
  verdict INSTALL-2.13 d "with another ref the file stays at the old one"
}
group t213d 'INSTALL-2.13 d'

t213e() {
  first_run 213e
  os_line '        os: [self-hosted]'
  ci_run --ref v0.1.0 --ci-systems linux
  exp unchanged "$CI" updated
  chk 'ci.yml updated' out_is_exp
  chk 'the chosen system' ci_is v0.1.0 "$U"
  verdict INSTALL-2.13 e "the option replaces a line setup cannot read"
}
group t213e 'INSTALL-2.13 e'

# --- Run the groups and print their results ---

if [ "${#JOBS}" -gt 4 ] || [ "$JOBS" -gt "$N" ]; then JOBS=$N; fi
_j=0
while [ "$_j" -lt "$JOBS" ]; do
  worker &
  _j=$((_j + 1))
done
wait

for _slot in $ORDER; do
  case $_slot in
    g*)
      print_file "$P/$_slot/results"
      ended "${_slot#g}" ;;
    s*) split_result "${_slot#s}" ;;
    l*) print_file "$P/g${_slot#l}/later" ;;
  esac
done

echo "setup_test: $PASS passed, $FAIL failed"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
