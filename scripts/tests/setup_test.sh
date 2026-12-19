#!/usr/bin/env sh
# Test that setup.sh sets a repository up and changes nothing on a second run.
#
#   sh scripts/tests/setup_test.sh
#
# Covers INSTALL-2.1 to INSTALL-2.7, INSTALL-3.1 to INSTALL-3.3 in
# docs/specs/installation/spec.md; the cases are in
# docs/changes/183-gimli-plugin/test-design.md (INSTALL-2.1 to 2.5, 3.1 to 3.3)
# and docs/changes/185-setup-worktrees-line-endings/test-design.md
# (INSTALL-2.6, 2.7). setup.sh runs in throwaway git
# repositories under a temporary folder, with a stub gh and a stub claude
# first on PATH and an empty HOME, so no network, no real gh and no jq is
# used. "No file changed" is measured twice: by cksum of every file outside
# .git, and by find -newer a mark file written between two runs. Cases that
# need another template or version run a copy of the plugin made by mkplugin.
# Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)

PASS=0
FAIL=0
CASE_BAD=''
CTX=''
CEIL=''

LABELS="stage:refine stage:plan stage:build stage:test stage:evidence stage:assess stage:review stage:merge risk:low risk:medium risk:high risk:critical lesson"
MSG='setup.sh: .claude/settings.json lacks the Gimli entries; add these, then run setup again:'

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/bin" "$T/home"

# --- The stubs ---

cat > "$T/bin/gh" <<'STUB'
#!/bin/sh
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
    head -n "$_limit" "$STUB_LABELS"
    exit 0 ;;
  "label create")
    _name=${3:-}
    if tr '[:upper:]' '[:lower:]' < "$STUB_LABELS" | grep -qxF "$(printf '%s' "$_name" | tr '[:upper:]' '[:lower:]')"; then
      echo "label with name \"$_name\" already exists" >&2
      exit 1
    fi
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
        cat > "$STUB_INPUT"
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
chmod 755 "$T/bin/gh"

cat > "$T/bin/claude" <<'STUB'
#!/bin/sh
echo "$*" >> "$STUB_CLAUDE_LOG"
exit 0
STUB
chmod 755 "$T/bin/claude"

PATH="$T/bin:$PATH"
export PATH
STUB_LOG=$T/gh.log
STUB_LABELS=$T/labels
STUB_INPUT=$T/stub.input
STUB_CLAUDE_LOG=$T/claude.log
STUB_REPO=''
STUB_RULESET_IDS=''
STUB_CREATE_FAIL=''
STUB_LIST_FAIL=''
export STUB_LOG STUB_LABELS STUB_INPUT STUB_CLAUDE_LOG STUB_REPO STUB_RULESET_IDS STUB_CREATE_FAIL STUB_LIST_FAIL

: > "$STUB_LOG"
: > "$STUB_LABELS"
gh repo view --json nameWithOwner > "$T/probe.out" 2>&1 < /dev/null
if [ "$(cat "$T/probe.out")" != "owner/target" ] || [ "$(cat "$STUB_LOG")" != "repo view --json nameWithOwner" ]; then
  echo "FAIL setup_test: the gh stub is not the first gh on PATH"
  exit 1
fi

# --- Reporting ---

ok() { echo "ok $1: $2"; PASS=$((PASS + 1)); }
bad() { echo "FAIL $1: $2"; FAIL=$((FAIL + 1)); }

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
    echo "     failed checks: $CASE_BAD"
  fi
  CASE_BAD=''
  CTX=''
}

# --- Helpers ---

g() { env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE git "$@"; }

PL=$ROOT
SETUP=$ROOT/scripts/setup.sh
REPO=''
WD=''
RC=0

# newrepo <case> [<name>]: a fresh repository with no commit, set in REPO and WD.
newrepo() {
  rm -rf "$T/$1"
  REPO=$T/$1/${2:-repo}
  mkdir -p "$REPO"
  g init -q "$REPO"
  WD=$REPO
  PL=$ROOT
  SETUP=$ROOT/scripts/setup.sh
  CEIL=''
  : > "$STUB_LABELS"
  : > "$STUB_LOG"
  rm -f "$STUB_INPUT" "$STUB_CLAUDE_LOG"
  STUB_RULESET_IDS=''
  STUB_CREATE_FAIL=''
  STUB_LIST_FAIL=''
  CASE_BAD=''
  CTX=''
}

# run_setup <setup.sh> <args>...: run it from WD; RC, $T/out and $T/err.
run_setup() {
  _rs=$1
  shift
  (
    cd "$WD" || exit 99
    if [ -n "$CEIL" ]; then
      GIT_CEILING_DIRECTORIES=$CEIL
      export GIT_CEILING_DIRECTORIES
    fi
    env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE HOME="$T/home" \
      sh "$_rs" "$@" > "$T/out" 2> "$T/err" < /dev/null
  )
  RC=$?
  tr -d '\r' < "$T/out" > "$T/out.c" && mv "$T/out.c" "$T/out"
  tr -d '\r' < "$T/err" > "$T/err.c" && mv "$T/err.c" "$T/err"
  chk 'HOME stays empty' test -z "$(ls -A "$T/home")"
  chk 'no claude call' test ! -e "$STUB_CLAUDE_LOG"
}

# mkplugin <dir> [<version>]: a copy of the sources of setup.sh.
mkplugin() {
  _d=$1
  rm -rf "$_d"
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

# render <source> <ref>
render() {
  tr -d '\r' < "$1" | sed "s|__GIMLI_REF__|$2|g"
}

# block <template>: the lines setup writes into CLAUDE.md.
block() {
  echo '<!-- gimli:begin -->'
  tr -d '\r' < "$1" | awk '{ print }'
  echo '<!-- gimli:end -->'
}

# items <status>: the expected item lines for the plugin in PL.
items() {
  for _f in "$PL"/.github/ISSUE_TEMPLATE/*; do
    [ -f "$_f" ] && echo ".github/ISSUE_TEMPLATE/${_f##*/}: $1"
  done
  echo ".github/PULL_REQUEST_TEMPLATE.md: $1"
  for _f in "$PL"/templates/workflows/*; do
    [ -f "$_f" ] && echo ".github/workflows/${_f##*/}: $1"
  done
  for _l in $LABELS; do
    echo "label $_l: $1"
  done
  echo ".claude/settings.json: $1"
  echo "CLAUDE.md: $1"
  echo ".gitignore: $1"
  echo "ruleset protect-main: skipped"
}

# refd: the workflows of PL whose template holds __GIMLI_REF__.
refd() {
  for _f in "$PL"/templates/workflows/*; do
    if [ -f "$_f" ] && grep -q __GIMLI_REF__ "$_f"; then
      echo "${_f##*/}"
    fi
  done
}

# exp <status> [<item> <status>]...: the expected output, sorted, in $T/exp.sorted.
exp() {
  _base=$1
  shift
  items "$_base" > "$T/exp.raw"
  while [ $# -ge 2 ]; do
    awk -v k="$1: " 'index($0, k) != 1' "$T/exp.raw" > "$T/exp.tmp"
    printf '%s: %s\n' "$1" "$2" >> "$T/exp.tmp"
    mv "$T/exp.tmp" "$T/exp.raw"
    shift 2
  done
  LC_ALL=C sort "$T/exp.raw" > "$T/exp.sorted"
}

# exp_update: every item unchanged, but the settings and the REFD workflows updated.
exp_update() {
  set -- unchanged .claude/settings.json updated
  for _w in $(refd); do
    set -- "$@" ".github/workflows/$_w" updated
  done
  exp "$@"
}

out_is_exp() {
  LC_ALL=C sort "$T/out" > "$T/got.sorted"
  cmp -s "$T/exp.sorted" "$T/got.sorted"
}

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
  printf '%s\n' "$@" | LC_ALL=C sort > "$T/creates.want"
  awk '$1 == "label" && $2 == "create" { print $3 }' "$STUB_LOG" | LC_ALL=C sort > "$T/creates.got"
  cmp -s "$T/creates.want" "$T/creates.got" || return 1
  [ -z "$(awk '$1 " " $2 != "label list" && $1 " " $2 != "label create"' "$STUB_LOG")" ] || return 1
  if grep -q -- '--force' "$STUB_LOG"; then return 1; fi
  return 0
}

no_creates() { ! grep -q '^label create ' "$STUB_LOG"; }

no_staged() {
  [ -z "$(g -C "$REPO" ls-files)" ] || return 1
  if g -C "$REPO" rev-parse -q --verify HEAD > /dev/null 2>&1; then return 1; fi
  return 0
}

nothing_written() {
  [ -z "$(cd "$REPO" && find . -name .git -prune -o -type f -print)" ]
}

same_as_render() { # <written file> <source> <ref>
  render "$2" "$3" | cmp -s - "$1"
}

has_no_cr() {
  [ "$(cksum < "$1")" = "$(tr -d '\r' < "$1" | cksum)" ]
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

# files_ok <ref> [<words>]: the files of REPO equal the rendered sources of PL;
# the words (one quoted argument) skip settings, claude (CLAUDE.md), gitignore.
files_ok() {
  _ref=$1
  _skip=" ${2:-} "
  for _f in "$PL"/.github/ISSUE_TEMPLATE/*; do
    chk "${_f##*/} equals its source" same_as_render "$REPO/.github/ISSUE_TEMPLATE/${_f##*/}" "$_f" "$_ref"
    chk "${_f##*/} has no CR" has_no_cr "$REPO/.github/ISSUE_TEMPLATE/${_f##*/}"
  done
  chk 'PR template equals its source' same_as_render "$REPO/.github/PULL_REQUEST_TEMPLATE.md" "$PL/.github/PULL_REQUEST_TEMPLATE.md" "$_ref"
  for _f in "$PL"/templates/workflows/*; do
    chk "workflow ${_f##*/} equals its source" same_as_render "$REPO/.github/workflows/${_f##*/}" "$_f" "$_ref"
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
      block "$PL/templates/CLAUDE.gimli.md" > "$T/want.claude"
      chk 'CLAUDE.md is the block' cmp -s "$T/want.claude" "$REPO/CLAUDE.md" ;;
  esac
  case $_skip in
    *" gitignore "*) ;;
    *) chk '.gitignore is the entry' gitignore_is_entry ;;
  esac
  chk 'no __GIMLI_REF__ written' test -z "$(grep -rl __GIMLI_REF__ --exclude-dir=.git "$REPO" 2> /dev/null)"
}

snap() { # <repo>
  (cd "$1" && find . -name .git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r _f; do cksum "$_f"; done)
}

snap_eq() { # <before>
  snap "$REPO" > "$T/snap.after"
  cmp -s "$1" "$T/snap.after"
}

# changed_eq <before> <path>...: the files whose checksum lines differ.
changed_eq() {
  snap "$REPO" > "$T/snap.after"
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
  (cd "$REPO" && find . -name .git -prune -o -type f -newer "$_m" -print) | LC_ALL=C sort > "$T/newer.got"
  if [ $# -gt 0 ]; then printf '%s\n' "$@" | LC_ALL=C sort > "$T/newer.want"; else : > "$T/newer.want"; fi
  cmp -s "$T/newer.want" "$T/newer.got"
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

# --- Sanity of the sources ---

V=v$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$ROOT/.claude-plugin/plugin.json" | head -n 1)
if ! printf '%s\n' "$V" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
  bad INSTALL-3.1 "setup, the version of .claude-plugin/plugin.json gives '$V', not v<n>.<n>.<n>"
  exit 1
fi
OTHER=v0.2.0
if [ "$V" = "$OTHER" ]; then OTHER=v0.3.0; fi
PL=$ROOT
if ! refd | grep -qx ci.yml; then
  bad INSTALL-3.2 "setup, templates/workflows/ci.yml does not hold __GIMLI_REF__"
  exit 1
fi

# =====================================================================
# INSTALL-2.1: first run creates everything
# =====================================================================

# a
newrepo 21a
run_setup "$SETUP" --ref v0.1.0
chk 'status 0' test "$RC" -eq 0
chk 'standard error empty' err_empty
exp created
chk 'items created, ruleset skipped' out_is_exp
chk '23 lines' test "$(wc -l < "$T/out" | tr -d ' ')" -eq 23
files_ok v0.1.0
chk 'ci.yml names v0.1.0' grep -qF v0.1.0 "$REPO/.github/workflows/ci.yml"
chk '13 label creates' creates $LABELS
chk 'nothing staged or committed' no_staged
verdict INSTALL-2.1 a "the first run creates every item"

# b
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

# c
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

# d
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

# e
newrepo 21e
printf '%s\n' stage:build lesson > "$STUB_LABELS"
mkdir -p "$REPO/.github"
tr -d '\r' < "$ROOT/.github/PULL_REQUEST_TEMPLATE.md" > "$REPO/.github/PULL_REQUEST_TEMPLATE.md"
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

# f
newrepo 21f outside
rm -rf "$WD/.git"
CEIL=$(cd "$T/21f" && pwd -P)
if (cd "$WD" && GIT_CEILING_DIRECTORIES=$CEIL g rev-parse --show-toplevel > /dev/null 2>&1); then
  bad INSTALL-2.1 "f, setup: git finds a repository at $WD above $T"
else
  rm -rf "$WD/.git"
  run_setup "$SETUP" --ref v0.1.0
  chk 'status 2' test "$RC" -eq 2
  chk 'standard output empty' out_empty
  printf '%s\n' 'setup.sh: not in a git repository' > "$T/want.err"
  chk 'the one line on standard error' cmp -s "$T/want.err" "$T/err"
  chk 'the folder is still empty' test -z "$(ls -A "$WD")"
  chk 'no gh call' log_empty
  verdict INSTALL-2.1 f "outside a repository exits 2 and writes nothing"
fi

# g
_n=0
for _args in '--ref' '--foo' 'x' '--ref=v0.1.0' '--ref v1 --ref v2' '--ruleset --ruleset'; do
  _n=$((_n + 1))
  newrepo "21g$_n"
  CTX="$_args: "
  # shellcheck disable=SC2086
  run_setup "$SETUP" $_args
  chk 'status 2' test "$RC" -eq 2
  chk 'standard output empty' out_empty
  chk 'the synopsis on standard error' grep -qF 'setup.sh [--ref <tag>] [--ruleset]' "$T/err"
  chk 'nothing written' nothing_written
  chk 'no gh call' log_empty
done
verdict INSTALL-2.1 g "a usage error exits 2 and writes nothing"

# h
_n=0
for _ref in 'v1;x' 'a b' '-x' ''; do
  _n=$((_n + 1))
  newrepo "21h$_n"
  CTX="'$_ref': "
  run_setup "$SETUP" --ref "$_ref"
  chk 'status 2' test "$RC" -eq 2
  chk 'standard output empty' out_empty
  if grep -qF 'setup.sh [--ref <tag>] [--ruleset]' "$T/err"; then
    chk 'a usage error is accepted for -x' test "$_ref" = '-x'
  else
    chk 'one line' test "$(wc -l < "$T/err" | tr -d ' ')" -eq 1
    chk 'starts with setup.sh: ' grep -q '^setup\.sh: ' "$T/err"
    chk 'holds the value in quotes' grep -qF "'$_ref'" "$T/err"
  fi
  chk 'nothing written' nothing_written
  chk 'no gh call' log_empty
done
verdict INSTALL-2.1 h "an invalid ref exits 2 and writes nothing"

# i
newrepo 21i
STUB_CREATE_FAIL=stage:plan
run_setup "$SETUP" --ref v0.1.0
chk 'status 1' test "$RC" -eq 1
exp created "label stage:plan" failed
chk 'stage:plan failed, the rest created' out_is_exp
chk 'a line for stage:plan on standard error' grep -q '^setup\.sh: label stage:plan: ' "$T/err"
files_ok v0.1.0
verdict INSTALL-2.1 i "a label that cannot be created fails alone"

# j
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

# k: setup refuses the repository of its own plugin copy
rm -rf "$T/21k"
mkdir -p "$T/21k"
mkplugin "$T/21k/self"
g init -q "$T/21k/self"
: > "$STUB_LOG"
: > "$STUB_LABELS"
REPO=$T/21k/self
WD=$REPO
CEIL=''
snap "$REPO" > "$T/snap.before"
run_setup "$T/21k/self/scripts/setup.sh" --ref v0.1.0
chk 'status 2' test "$RC" -eq 2
chk 'standard output empty' out_empty
chk 'names the Gimli repository' grep -qF 'is the Gimli repository itself' "$T/err"
chk 'nothing written' snap_eq "$T/snap.before"
chk 'no gh call' log_empty
verdict INSTALL-2.1 k "setup refuses the repository its own scripts come from"

# l: ... and a linked worktree of it
g -C "$T/21k/self" add -A 2> /dev/null
g -C "$T/21k/self" -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -q --no-verify -m fixture
g -C "$T/21k/self" worktree add -q --detach "$T/21k/wt"
REPO=$T/21k/wt
WD=$REPO
snap "$REPO" > "$T/snap.before"
run_setup "$T/21k/self/scripts/setup.sh" --ref v0.1.0
chk 'status 2' test "$RC" -eq 2
chk 'standard output empty' out_empty
chk 'names the Gimli repository' grep -qF 'is the Gimli repository itself' "$T/err"
chk 'nothing written' snap_eq "$T/snap.before"
chk 'no gh call' log_empty
verdict INSTALL-2.1 l "setup refuses a linked worktree of its own repository"

# =====================================================================
# INSTALL-2.2: second run changes nothing
# =====================================================================

# a
first_run 22a
snap "$REPO" > "$T/snap.before"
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

# b
first_run 22b
(cd "$REPO" && find . -name .git -prune -o -type f -print) > "$T/files.list"
while IFS= read -r _f; do tocrlf "$REPO/$_f"; done < "$T/files.list"
snap "$REPO" > "$T/snap.before"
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

# c
newrepo 22c
_i=1
while [ "$_i" -le 40 ]; do echo "other-$_i"; _i=$((_i + 1)); done > "$STUB_LABELS"
run_setup "$SETUP" --ref v0.1.0
chk 'first run status 0' test "$RC" -eq 0
snap "$REPO" > "$T/snap.before"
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

# d
first_run 22d
sed -e 's/^stage:build$/Stage:Build/' -e 's/^risk:low$/RISK:LOW/' -e 's/^lesson$/Lesson/' "$STUB_LABELS" > "$T/labels.new"
mv "$T/labels.new" "$STUB_LABELS"
snap "$REPO" > "$T/snap.before"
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

# e
first_run 22e
echo '# edited by hand' >> "$REPO/.github/workflows/ci.yml"
snap "$REPO" > "$T/snap.before"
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

# f
first_run 22f
rm "$REPO/.github/ISSUE_TEMPLATE/config.yml"
snap "$REPO" > "$T/snap.before"
mark 22f
: > "$STUB_LOG"
run_setup "$SETUP" --ref v0.1.0
chk 'status 0' test "$RC" -eq 0
exp unchanged .github/ISSUE_TEMPLATE/config.yml created
chk 'only config.yml created' out_is_exp
chk 'config.yml equals its source' same_as_render "$REPO/.github/ISSUE_TEMPLATE/config.yml" "$ROOT/.github/ISSUE_TEMPLATE/config.yml" v0.1.0
chk 'only config.yml is newer than the mark' newer_eq "$T/22f.mark" ./.github/ISSUE_TEMPLATE/config.yml
verdict INSTALL-2.2 f "a removed file is created again and nothing else is touched"

# g
newrepo 22g
run_setup "$SETUP" --ref v0.1.0 --ruleset
chk 'first run status 0' test "$RC" -eq 0
snap "$REPO" > "$T/snap.before"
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

# h: trial break
first_run 22h
snap "$REPO" > "$T/snap.before"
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
own > "$T/init"
{ own; echo; block "$TPL"; } > "$T/want"
claude_case a "the block is appended to the project's own text" updated

# b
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

# c
printf 'Our own rules.' > "$T/init"
{ printf 'Our own rules.\n\n'; block "$TPL"; } > "$T/want"
claude_case c "a file without a final newline gets one before the block" updated

# d
: > "$T/init"
block "$TPL" > "$T/want"
claude_case d "an empty file becomes the block alone" updated

# e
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

# f
{ own; echo; block "$TPL" | awk 'NR == 2 { print "EDITED BY HAND"; next } { print }'; printf 'Tail.\n'; } > "$T/init"
{ own; echo; block "$TPL"; printf 'Tail.\n'; } > "$T/want"
claude_case f "a hand-edited block is put back and the rest kept" updated

# g
{ own; block "$TPL"; printf 'More own text.\n'; } > "$T/init"
cp "$T/init" "$T/want"
claude_case g "a matching block in the middle is unchanged" unchanged

# h
{ own; printf '%s\n' 'We keep `<!-- gimli:begin -->` markers.' '<!-- gimli:begin --> '; } > "$T/init"
{ cat "$T/init"; echo; block "$TPL"; } > "$T/want"
claude_case h "lines that only look like markers are not markers" updated

# i
{ own; echo '<!-- gimli:begin -->'; echo 'half a block'; } > "$T/init"
cp "$T/init" "$T/want"
claude_case i "a begin marker without an end marker fails" failed

# j
{ own; echo '<!-- gimli:end -->'; echo 'middle'; echo '<!-- gimli:begin -->'; } > "$T/init"
cp "$T/init" "$T/want"
claude_case j "an end marker before the begin marker fails" failed
{ own; block "$TPL"; block "$TPL"; } > "$T/init"
cp "$T/init" "$T/want"
claude_case j "two complete blocks fail" failed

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
printf '{\n  "permissions": { "allow": [] }\n}\n' > "$T/init"
settings_case a "settings without the entries fail and are not touched" v0.1.0

# b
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

# c
own_settings | sed 's|"gimli": {|"other": { "source": { "repo": "x/y", "ref": "main", "source": "github" } }, "gimli": {|' > "$T/init"
settings_case c "settings with the entries for another ref and a second ref key fail" v0.2.0

# d
own_settings | sed 's/"gimli@gimli": true/"gimli@gimli": false/' > "$T/init"
settings_case d "settings that disable the plugin fail" v0.1.0

# e
: > "$T/init"
settings_case e "an empty settings file is never overwritten" v0.1.0

# f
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

# g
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

# =====================================================================
# INSTALL-2.5: ruleset only when asked
# =====================================================================

# a
newrepo 25a
run_setup "$SETUP" --ref v0.1.0
chk 'status 0' test "$RC" -eq 0
exp created
chk 'ruleset skipped' out_is_exp
chk 'ruleset line' grep -qx 'ruleset protect-main: skipped' "$T/out"
chk 'no api or repo view call' test -z "$(awk '$1 == "api" || ($1 == "repo" && $2 == "view")' "$STUB_LOG")"
chk 'no ruleset input' test ! -e "$STUB_INPUT"
verdict INSTALL-2.5 a "without --ruleset the ruleset is skipped and gh is not asked"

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
  chk 'standard output holds only item lines' test "$(wc -l < "$T/out" | tr -d ' ')" -eq 23
}

# b
ruleset_run b x created --ref v0.1.0 --ruleset
chk 'the calls in order' log_in_order \
  'repo view --json nameWithOwner --jq <jq>' \
  'api -X PATCH repos/owner/target ' \
  'api --paginate repos/owner/target/rulesets?includes_parents=false --jq <jq>' \
  'api -X POST repos/owner/target/rulesets --input - --jq <jq>'
chk 'the ruleset is sent' grep -qF '"name": "protect-main"' "$STUB_INPUT"
verdict INSTALL-2.5 b "--ruleset creates the ruleset through protect-main.sh"

# c
ruleset_run c x updated --ref v0.1.0 --ruleset
chk 'the ruleset is put' grep -qxF 'api -X PUT repos/owner/target/rulesets/42 --input - --jq <jq>' "$STUB_LOG"
verdict INSTALL-2.5 c "--ruleset updates an existing ruleset"

# d
ruleset_run d x created --ruleset --ref v0.1.0
chk 'the ruleset is posted' grep -qxF 'api -X POST repos/owner/target/rulesets --input - --jq <jq>' "$STUB_LOG"
verdict INSTALL-2.5 d "the options in the other order"

# e
ruleset_run e x failed --ref v0.1.0 --ruleset
verdict INSTALL-2.5 e "two rulesets of the name fail the ruleset item only"

# =====================================================================
# INSTALL-3.1: default ref
# =====================================================================

# a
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

# b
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

# c
newrepo 31c
run_setup "$SETUP" --ref "$OTHER"
chk 'first run status 0' test "$RC" -eq 0
: > "$STUB_LOG"
run_setup "$SETUP"
chk 'status 0' test "$RC" -eq 0
chk 'standard error empty' err_empty
exp_update
chk 'settings and REFD workflows updated, the rest unchanged' out_is_exp
files_ok "$V"
chk 'no label written' no_creates
verdict INSTALL-3.1 c "no --ref means the default, not the pin already there"

# d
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
  chk 'one line' test "$(wc -l < "$T/err" | tr -d ' ')" -eq 1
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
  for _w in $(refd); do echo "./.github/workflows/$_w"; done
}

# ref_change <ref> <old>: run with --ref <ref> on the repository, expecting an update.
ref_change() {
  _new=$1
  _old=$2
  snap "$REPO" > "$T/snap.before"
  mark "32x$$"
  : > "$STUB_LOG"
  run_setup "$SETUP" --ref "$_new"
  chk "$_new: status 0" test "$RC" -eq 0
  chk "$_new: standard error empty" err_empty
  exp_update
  chk "$_new: settings and REFD workflows updated" out_is_exp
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
first_run 32a
ref_change v0.2.0 v0.1.0
verdict INSTALL-3.2 a "a new ref updates the settings and the workflows that name it"

# b
snap "$REPO" > "$T/snap.before"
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

# e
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

# =====================================================================
# INSTALL-3.3: move the ref in settings setup did not write
# =====================================================================

# a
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

# =====================================================================
# INSTALL-2.6: Build's worktrees are ignored
# =====================================================================

# again <mark name> [mark]: the second run, same arguments: all unchanged, nothing written.
again() {
  snap "$REPO" > "$T/snap.before"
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
rm -f "$T/init"
printf '.claude/worktrees/\n' > "$T/want"
GI_MARK2=1
gi_run a created
GI_MARK2=''
chk '23 lines' test "$(wc -l < "$T/out.first" | tr -d ' ')" -eq 23
chk 'CLAUDE.md, .gitignore, ruleset on consecutive lines' awk '
  index($0, "CLAUDE.md: ") == 1 { a = NR }
  index($0, ".gitignore: ") == 1 { b = NR }
  index($0, "ruleset protect-main") == 1 { c = NR }
  END { exit !(a > 0 && b == a + 1 && c == b + 1) }' "$T/out.first"
chk '19 bytes' test "$(wc -c < "$REPO/.gitignore" | tr -d ' ')" -eq 19
chk 'git ignores the worktrees' g -C "$REPO" check-ignore -q .claude/worktrees/x
chk 'the files are those of a first run plus .gitignore' files_are
chk 'nothing staged or committed' no_staged
verdict INSTALL-2.6 a "no .gitignore is created with the entry, after CLAUDE.md"

# b
printf 'node_modules/\n*.log\n' > "$T/init"
printf 'node_modules/\n*.log\n.claude/worktrees/\n' > "$T/want"
gi_run b updated
chk 'git ignores the worktrees' g -C "$REPO" check-ignore -q .claude/worktrees/x
verdict INSTALL-2.6 b "the entry is appended to a .gitignore without it"

# c
printf 'node_modules/\n.claude/worktrees/\n*.log\n' > "$T/init"
cp "$T/init" "$T/want"
GI_MARK1=1
gi_case c "a .gitignore with the entry is left alone" unchanged
GI_MARK1=''

# d
_n=0
GI_MARK1=1
for _fx in '/.claude/worktrees/\n' '.claude/worktrees\n' '/.claude/worktrees\n'; do
  _n=$((_n + 1))
  CTX="$_fx: "
  gi_fix "d$_n" unchanged 0 "node_modules/\\n$_fx"
done
GI_MARK1=''
verdict INSTALL-2.6 d "the other forms of the entry are recognised"

# e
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

# f
CTX='build: '
gi_fix f1 updated 1 'build/\ndist/' 'build/\ndist/\n.claude/worktrees/\n'
CTX='dist: '
gi_fix f2 updated 1 'dist/' 'dist/\n.claude/worktrees/\n'
verdict INSTALL-2.6 f "a last line without a newline is ended before the entry"

# g
gi_fix g updated 1 'node_modules/\r\n*.log\r\n' 'node_modules/\r\n*.log\r\n.claude/worktrees/\r\n'
verdict INSTALL-2.6 g "a CRLF .gitignore gets the entry in CRLF"

# h
gi_fix h updated 1 'build/\r\ndist' 'build/\r\ndist\r\n.claude/worktrees/\r\n'
verdict INSTALL-2.6 h "a CRLF .gitignore without a last newline gets a CRLF first"

# i
_n=0
for _fx in 'node_modules/\r\n.claude/worktrees/\r\n' '*.log\r\n/.claude/worktrees\r\n' 'a\r\n.claude/worktrees/'; do
  _n=$((_n + 1))
  CTX="$_fx: "
  _c=1
  if [ "$_n" -eq 2 ]; then _c=0; fi
  gi_fix "i$_n" unchanged "$_c" "$_fx"
done
verdict INSTALL-2.6 i "a CR does not hide the entry"

# j
gi_fix j updated 1 '' '.claude/worktrees/\n'
verdict INSTALL-2.6 j "an empty .gitignore becomes the entry alone"

# k
_n=0
for _fx in '.claude/\n' '.claude/*\n' '.claude/worktrees/*\n' '# .claude/worktrees/\n' '!.claude/worktrees/\n' 'docs/.claude/worktrees/\n' ' .claude/worktrees/\n' '.claude/worktrees/ \n'; do
  _n=$((_n + 1))
  CTX="$_fx: "
  gi_fix "k$_n" updated 1 "$_fx" "$_fx.claude/worktrees/\\n"
done
verdict INSTALL-2.6 k "rules that are not the entry are not taken for it"

# l
CTX='LF first: '
gi_fix l1 updated 1 'a\nb\r\n' 'a\nb\r\n.claude/worktrees/\n'
CTX='CRLF first: '
gi_fix l2 updated 1 'a\r\nb\n' 'a\r\nb\n.claude/worktrees/\r\n'
verdict INSTALL-2.6 l "the ending of the first line decides"

# m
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

# n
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
own_crlf > "$T/init"
{ own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
C7_MARK=1
cl7 a "a CRLF file gets the block in CRLF" updated

# b
{ own_crlf; block_crlf; printf 'More own text.\r\n'; } > "$T/init"
cp "$T/init" "$T/want"
C7_MARK=1
cl7 b "a matching CRLF block is unchanged" unchanged

# c
mixed_v010 > "$T/init"
{ own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
chk 'the fixture is mixed' not_crlf "$T/init"
C7_MARK=1
cl7_run c updated
chk 'the files are those of a first run plus .gitignore' files_are
cp "$REPO/CLAUDE.md" "$T/result7c"
verdict INSTALL-2.7 c "the file v0.1.0 wrote is repaired to CRLF once"
cl7_reset

# d
{ mixed_v010; printf 'Tail.\r\n'; } > "$T/init"
{ own_crlf; printf '\r\n'; block_crlf; printf 'Tail.\r\n'; } > "$T/want"
cl7 d "a repaired file keeps the text after the block" updated

# e
{ own_crlf; printf '\r\n'; block "$TPL" | awk 'NR == 2 { print "EDITED BY HAND"; next } { print }' | crlf; printf 'Tail.\r\n'; } > "$T/init"
{ own_crlf; printf '\r\n'; block_crlf; printf 'Tail.\r\n'; } > "$T/want"
cl7 e "a stale CRLF block is put back in CRLF" updated

# f
printf '# My project\r\n\r\nOur own rules.' > "$T/init"
{ own_crlf; printf '\r\n'; block_crlf; } > "$T/want"
cl7 f "a CRLF file without a final newline is ended with CRLF" updated

# g
printf '# My project\r\nOur own rules.\nMore.\r\n' > "$T/init"
{ printf '# My project\r\nOur own rules.\r\nMore.\r\n\r\n'; block_crlf; } > "$T/want"
cl7 g "a CRLF file is CRLF throughout, its LF-only lines included" updated

# h
own > "$T/init"
{ own; echo; block "$TPL"; } > "$T/want"
C7_END=lf
cl7 h "an LF file stays LF" updated

# i
{ own; block "$TPL"; printf 'More own text.\n'; } > "$T/init"
cp "$T/init" "$T/want"
C7_END=lf
C7_MARK=1
cl7 i "an LF file with a matching block is untouched" unchanged

# j
rm -f "$T/init"
mkplugin "$T/pl-7j"
for _f in $(source_files "$T/pl-7j"); do tocrlf "$_f"; done
block "$TPL" > "$T/want"
C7_END=lf
C7_PL=$T/pl-7j
cl7 j "a new CLAUDE.md is LF whatever the template holds" created

# k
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

# l
{ own_crlf; printf '<!-- gimli:begin -->\r\nhalf a block\r\n'; } > "$T/init"
cp "$T/init" "$T/want"
C7_END=none
cl7 l "half a block fails and the file is not touched" failed

# m
{ own_crlf; printf '\r\n'; } > "$T/init"
{ own_crlf; printf '\r\n\r\n'; block_crlf; } > "$T/want"
cl7 m "one blank line is added after a file that ends with one" updated

# n
: > "$T/init"
block "$TPL" > "$T/want"
C7_END=lf
cl7 n "an empty file becomes the block in LF" updated

# o: trial break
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

echo "setup_test: $PASS passed, $FAIL failed"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
