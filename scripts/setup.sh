#!/usr/bin/env sh
# Set up the repository of the working directory for the Gimli lifecycle.
#
#   setup.sh [--ref <tag>] [--ci-systems <list>] [--ruleset]
#
# Writes at the repository's top level the issue and pull request templates,
# the workflows of templates/workflows/ with the Gimli ref filled in, the
# stage:*, risk:* and lesson labels, .claude/settings.json pinning the gimli
# marketplace to the ref, and templates/CLAUDE.gimli.md in CLAUDE.md between
# <!-- gimli:begin --> and <!-- gimli:end -->, in the line ending of the file
# (that of its first line, LF for a new one), and the line .claude/worktrees/
# in .gitignore, so that Build's worktrees are not committed. Applies the
# protect-main ruleset through protect-main.sh only with --ruleset.
#
# The CI job of ci.yml runs on the systems of --ci-systems, a comma-separated
# list of linux, macos and windows. Without the option setup keeps the systems
# of the os: line in the ci.yml it wrote there before, or takes linux and
# windows if there is none; an os: line it cannot read makes ci.yml failed, and it is not written.
#
# The templates link to Gimli's files on main; setup pins those links to the
# ref, so schalkje/Gimli/blob/main/ is written as schalkje/Gimli/blob/<ref>/.
#
# The ref defaults to v<version> of .claude-plugin/plugin.json. Prints one
# line per item, "<item>: <status>", the status being created, updated,
# unchanged, skipped or failed, and writes nothing for an item that already
# matches. An existing .claude/settings.json that setup did not write is
# never changed: without the Gimli entries it fails and standard error shows
# them. Exits 1 if an item failed, after every item; 2 before any write on a
# usage error, an invalid ref or list of systems, outside a repository, or in
# the Gimli repository itself.
# See docs/installing.md and requirement INSTALL-2 of
# docs/specs/installation/spec.md.

set -eu

# Git Bash on Windows emulates fork, so every $( ), pipe element and program
# costs tens of milliseconds there. What the shell can do itself, it does here,
# and functions that run often set a variable instead of printing.

case $0 in
  */*) HERE=${0%/*} ;;
  *) HERE=$(dirname "$0") ;; # also C:\...\setup.sh in Git Bash
esac
. "$HERE/lib.sh"

PLUGIN=$(cd "$HERE/.." && pwd)

NL='
'
CR=$(printf '\r')
TAB=$(printf '\t')
BEGIN_MARK='<!-- gimli:begin -->'
END_MARK='<!-- gimli:end -->'
LABELS="stage:refine stage:plan stage:build stage:test stage:evidence stage:assess stage:review stage:merge risk:low risk:medium risk:high risk:critical lesson"

# ref_ok <ref>: succeed if <ref> is a tag, branch or commit name we accept.
ref_ok() {
  case $1 in
    ''|-*|*[!A-Za-z0-9._/-]*) return 1 ;;
  esac
  return 0
}

# The os: list of templates/workflows/ci.yml, for a project that chose no systems.
DEFAULT_OS='ubuntu-latest, windows-latest'
# How a ci.yml that setup wrote says so, in every release.
WRITTEN="# Written by Gimli's setup (/gimli:setup)"

# os_list <list> <linux> <macos> <windows>: set OS_LIST to the labels of the
# comma-separated <list>, whose names for the systems are the other arguments,
# in the order linux, macos, windows. Fails on an unknown, empty or repeated
# name. Not split with IFS, which would drop an empty last name.
os_list() {
  OS_LIST=''
  _l=''
  _m=''
  _w=''
  _names=$1
  while :; do
    case ${_names%%,*} in
      "$2") [ -z "$_l" ] || return 1; _l=', ubuntu-latest' ;;
      "$3") [ -z "$_m" ] || return 1; _m=', macos-latest' ;;
      "$4") [ -z "$_w" ] || return 1; _w=', windows-latest' ;;
      *) return 1 ;;
    esac
    case $_names in
      *,*) _names=${_names#*,} ;;
      *) break ;;
    esac
  done
  OS_LIST=$_l$_m$_w
  OS_LIST=${OS_LIST#, }
}

# read_os <file>: set OS_LIST to the systems of the file's os: line, or to the
# default if it has none or setup did not write the file. A line counts when, without spaces, tabs and quotes, it
# is no comment and starts with os: or -os:, or holds {os: or ,os:. Status 1 if
# the choice cannot be taken back: more than one line counts, or the one that
# does is not os: [<labels>]; 2 if the file cannot be read.
read_os() {
  OS_LIST=$DEFAULT_OS
  _os=''
  _ours=''
  _count=0
  _end=$NL
  while [ -n "$_end" ]; do
    IFS= read -r _line || _end=''
    case $_line in
      "$WRITTEN"*) _ours=1 ;;
      *o*s*:*) ;;
      *) continue ;;
    esac
    replace "$_line" "$CR" ''
    replace "$REPLACED" ' ' ''
    replace "$REPLACED" "$TAB" ''
    _bare=$REPLACED
    replace "$REPLACED" '"' ''
    replace "$REPLACED" "'" ''
    case $REPLACED in
      '#'*) ;;
      os:*|-os:*|*'{os:'*|*,os:*)
        _count=$((_count + 1))
        _os=${_bare%%#*} ;;
    esac
  done < "$1" || return 2
  [ -n "$_ours" ] && [ "$_count" -ne 0 ] || return 0
  [ "$_count" -eq 1 ] || return 1
  case $_os in
    'os:['*']') ;;
    *) return 1 ;;
  esac
  _os=${_os#'os:['}
  os_list "${_os%']'}" ubuntu-latest macos-latest windows-latest
}

# json_version <file>: the top-level "version" of a JSON file, without jq.
# Nested objects are removed first, so a "version" inside one is not taken.
json_version() {
  _j=$(tr -d '\r\n' < "$1")
  _j=${_j#*\{}
  _j=${_j%\}*}
  printf '%s\n' "$_j" | sed -n -e ':a' -e 's/{[^{}]*}//g' -e 'ta' \
    -e 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'
}

# common_dir <dir>: set _common to the physical path of the git common
# directory of the repository whose top level is <dir>, to nothing if <dir> is
# not a top level. Changes the working directory: call it in a subshell.
common_dir() {
  _common=''
  cd -P "$1" || return 0
  _dirs=$(git rev-parse --show-toplevel --git-common-dir 2>/dev/null) || return 0
  [ "${_dirs%"$NL"*}" -ef . ] || return 0
  cd -P "${_dirs##*"$NL"}" && _common=$PWD
}

# is_gimli <dir>: succeed if <dir> is the plugin's folder, or if both are top
# levels of one repository, which has several when it has linked worktrees.
# Folders are compared by identity (test -ef), not by their spelling, so a path
# in another letter case on a case-insensitive filesystem is caught too.
is_gimli() (
  [ ! "$1" -ef "$PLUGIN" ] || exit 0
  common_dir "$PLUGIN"
  [ -n "$_common" ] || exit 1
  _self=$_common
  common_dir "$1"
  [ -n "$_common" ] && [ "$_self" -ef "$_common" ]
)

# --- Checks. Nothing is written and gh is not called before they pass. ---

REF=''
HAVE_REF=''
CI_SYSTEMS=''
HAVE_CI=''
RULESET=''
while [ $# -gt 0 ]; do
  case $1 in
    --ref)
      if [ -n "$HAVE_REF" ] || [ $# -lt 2 ]; then
        usage >&2
      fi
      REF=$2
      HAVE_REF=1
      shift 2 ;;
    --ci-systems)
      if [ -n "$HAVE_CI" ] || [ $# -lt 2 ]; then
        usage >&2
      fi
      CI_SYSTEMS=$2
      HAVE_CI=1
      shift 2 ;;
    --ruleset)
      if [ -n "$RULESET" ]; then
        usage >&2
      fi
      RULESET=1
      shift ;;
    *) usage >&2 ;;
  esac
done

if [ -n "$HAVE_REF" ]; then
  if ! ref_ok "$REF"; then
    echo "$PROG: invalid ref '$REF'; give a tag, branch or commit of letters, digits, '.', '_', '/' and '-'" >&2
    exit 2
  fi
else
  PJ=$PLUGIN/.claude-plugin/plugin.json
  if [ ! -f "$PJ" ]; then
    echo "$PROG: no .claude-plugin/plugin.json in $PLUGIN to take the default ref from; give --ref <tag>" >&2
    exit 2
  fi
  VERSION=$(json_version "$PJ")
  case $VERSION in
    *[!0-9.]*|.*|*.|*..*|*.*.*.*) _ok='' ;;
    *.*.*) _ok=1 ;;
    *) _ok='' ;;
  esac
  if [ -z "$_ok" ]; then
    echo "$PROG: .claude-plugin/plugin.json has no version of the form <n>.<n>.<n> (found '$VERSION'); give --ref <tag>" >&2
    exit 2
  fi
  REF=v$VERSION
fi

if [ -n "$HAVE_CI" ] && ! os_list "$CI_SYSTEMS" linux macos windows; then
  printf '%s\n' "$PROG: invalid CI systems '$CI_SYSTEMS'; give one or more of linux, macos and windows, separated by commas, each once" >&2
  exit 2
fi

TOP=$(git rev-parse --show-toplevel 2>/dev/null) || TOP=''
if [ -z "$TOP" ]; then
  echo "$PROG: not in a git repository" >&2
  exit 2
fi

# Gimli's own workflows run its in-tree scripts and are not the templates, so
# setup refuses the repository it comes from, a linked worktree included.
if is_gimli "$TOP" > /dev/null; then
  echo "$PROG: $TOP is the Gimli repository itself; run setup in the repository you want to set up" >&2
  exit 2
fi

# --- Items. A failed item never stops the others. ---

FAILED=''

item() {
  printf '%s: %s\n' "$1" "$2"
}

# fail <item> <reason>
fail() {
  item "$1" failed
  echo "$PROG: $1: $2" >&2
  FAILED=1
}

# Text is carried in variables with its final newlines. Where a command
# substitution makes it, an "x" is printed after the text, because the
# substitution would drop those newlines, and taken off again.

# replace <text> <old> <new>: set REPLACED to the text with every <old> replaced.
replace() {
  REPLACED=''
  _rest=$1
  while :; do
    case $_rest in
      *"$2"*)
        REPLACED=$REPLACED${_rest%%"$2"*}$3
        _rest=${_rest#*"$2"} ;;
      *) break ;;
    esac
  done
  REPLACED=$REPLACED$_rest
}

# is_release <ref>: the ref has the form of a release tag, v<n>.<n>.<n>.
is_release() {
  case $1 in
    v*[!0-9.]*|v.*|*.|*..*|*.*.*.*) return 1 ;;
    v*.*.*) return 0 ;;
  esac
  return 1
}

# load <file> [<ref>]: set TEXT to the file without carriage returns, every
# __GIMLI_REF__ replaced by <ref> if one is given. Fails, with TEXT empty, if
# the file cannot be read. In a workflow a release is written as refs/tags/<ref>:
# the checkout action takes a branch before a tag of the same name.
load() {
  TEXT=''
  _tag=''
  if [ -n "${2:-}" ] && is_release "$2"; then _tag=refs/tags/$2; fi
  _end=$NL
  while [ -n "$_end" ]; do
    # read fails on the text after the last newline, which it still sets.
    IFS= read -r _line || _end=''
    replace "$_line" "$CR" ''
    if [ -n "${2:-}" ]; then
      if [ -n "$_tag" ]; then
        replace "$REPLACED" ' ref: "__GIMLI_REF__"' " ref: \"$_tag\""
      fi
      replace "$REPLACED" __GIMLI_REF__ "$2"
    fi
    TEXT=$TEXT$REPLACED$_end
  done < "$1"
}

# write <file> <text>: fail quietly.
write() {
  _dir=${1%/*}
  if [ ! -d "$_dir" ]; then
    mkdir -p "$_dir" 2>/dev/null || return 1
  fi
  { printf '%s' "$2" > "$1"; } 2>/dev/null
}

# put <item> <text>: bring the file <item> under the top level to <text>.
# A file that differs from <text> only in carriage returns matches.
put() {
  _f=$TOP/$1
  if [ -f "$_f" ]; then
    if load "$_f" && [ "$TEXT" = "$2" ]; then
      item "$1" unchanged
      return 0
    fi
    _st=updated
  elif [ -e "$_f" ]; then
    fail "$1" "$_f exists and is not a file"
    return 0
  else
    _st=created
  fi
  if write "$_f" "$2"; then
    item "$1" "$_st"
  else
    fail "$1" "cannot write $_f"
  fi
}

# source_ok <item> <source>: succeed if <source> is a readable file.
source_ok() {
  if [ -f "$2" ] && [ -r "$2" ]; then
    return 0
  fi
  fail "$1" "no source file $2"
  return 1
}

# The issue and pull request templates, their links to Gimli pinned to the ref.

# put_template <item> <text>
put_template() {
  replace "$2" schalkje/Gimli/blob/main/ "schalkje/Gimli/blob/$REF/"
  put "$1" "$REPLACED"
}

set +f
for _src in "$PLUGIN"/.github/ISSUE_TEMPLATE/*; do
  [ -f "$_src" ] || continue
  if load "$_src" 2>/dev/null; then
    put_template ".github/ISSUE_TEMPLATE/${_src##*/}" "$TEXT"
  else
    fail ".github/ISSUE_TEMPLATE/${_src##*/}" "cannot read $_src"
  fi
done
set -f
if source_ok .github/PULL_REQUEST_TEMPLATE.md "$PLUGIN/.github/PULL_REQUEST_TEMPLATE.md"; then
  load "$PLUGIN/.github/PULL_REQUEST_TEMPLATE.md" || :
  put_template .github/PULL_REQUEST_TEMPLATE.md "$TEXT"
fi

# put_ci <item> <text>: put ci.yml with the chosen systems in its os: line:
# those of --ci-systems, else those read back from the file that is there.
put_ci() {
  _f=$TOP/$1
  if [ -z "$HAVE_CI" ]; then
    OS_LIST=$DEFAULT_OS
    if [ -f "$_f" ]; then
      _st=0
      read_os "$_f" 2>/dev/null || _st=$?
      if [ "$_st" -eq 2 ]; then
        fail "$1" "cannot read $_f"
        return 0
      elif [ "$_st" -ne 0 ]; then
        fail "$1" "cannot read the CI systems back from its os: line; run setup again with --ref $REF --ci-systems <list> (linux, macos, windows)"
        return 0
      fi
    fi
  fi
  replace "$2" "os: [$DEFAULT_OS]" "os: [$OS_LIST]"
  put "$1" "$REPLACED"
}

# The workflows, with the ref filled in.
set +f
for _src in "$PLUGIN"/templates/workflows/*; do
  [ -f "$_src" ] || continue
  if load "$_src" "$REF" 2>/dev/null; then
    case ${_src##*/} in
      ci.yml) put_ci .github/workflows/ci.yml "$TEXT" ;;
      *) put ".github/workflows/${_src##*/}" "$TEXT" ;;
    esac
  else
    fail ".github/workflows/${_src##*/}" "cannot read $_src"
  fi
done
set -f

# The labels. A label of the same name in any letter case matches; an
# existing label is never edited.

# label_look <label>: set _color and _description.
label_look() {
  case $1 in
    stage:refine) _color=0E8A16 ;;
    stage:plan) _color=1D76DB ;;
    stage:build) _color=5319E7 ;;
    stage:test) _color=FBCA04 ;;
    stage:evidence) _color=F9D0C4 ;;
    stage:assess) _color=D4C5F9 ;;
    stage:review) _color=0052CC ;;
    stage:merge) _color=006B75 ;;
    risk:low) _color=C2E0C6 ;;
    risk:medium) _color=FEF2C0 ;;
    risk:high) _color=F9A86C ;;
    risk:critical) _color=B60205 ;;
    *) _color=0E8A16 ;;
  esac
  case $1 in
    stage:*) _description="Lifecycle stage: ${1#stage:}" ;;
    risk:*) _description="Risk tier: ${1#risk:}" ;;
    *) _description="A lesson to feed back into the Gimli lifecycle" ;;
  esac
}

if HAVE=$(gh label list --limit 1000 --json name --jq '.[].name' < /dev/null); then
  case $HAVE in
    *[A-Z]*) HAVE=$(printf '%s\n' "$HAVE" | tr '[:upper:]' '[:lower:]') ;;
  esac
  replace "$HAVE" "$CR" ''
  HAVE=$REPLACED
  for _l in $LABELS; do
    label_look "$_l"
    # One name per line; quoted, so that a name is never taken as a pattern.
    case $NL$HAVE$NL in
      *"$NL$_l$NL"*)
        item "label $_l" unchanged
        continue ;;
    esac
    if _err=$(gh label create "$_l" --color "$_color" \
        --description "$_description" < /dev/null 2>&1 >/dev/null); then
      item "label $_l" created
    else
      fail "label $_l" "${_err:-gh label create failed}"
    fi
  done
else
  echo "$PROG: labels: gh label list failed, so no label was checked or created" >&2
  for _l in $LABELS; do
    item "label $_l" failed
  done
  FAILED=1
fi

# .claude/settings.json. A file equal to the template rendered with some ref
# is setup's own and follows the ref; any other file is only checked.
SETTINGS=.claude/settings.json
STPL=$PLUGIN/templates/settings.json

# settings_ref <template> <file>: the ref in <file> at the place of the
# template's first __GIMLI_REF__, if the text around it matches.
settings_ref() {
  awk '
    { gsub(/\r/, "") }
    FNR == NR {
      if (!n && (i = index($0, "__GIMLI_REF__"))) {
        n = FNR; p = substr($0, 1, i - 1); s = substr($0, i + 13)
      }
      next
    }
    FNR == n {
      if (length($0) >= length(p) + length(s) &&
          substr($0, 1, length(p)) == p &&
          substr($0, length($0) - length(s) + 1) == s)
        print substr($0, length(p) + 1, length($0) - length(p) - length(s))
      exit
    }' "$1" "$2"
}

# has_entries <file>: succeed if the file, white space removed, holds the
# Gimli entries for the ref, or for any ref when <ref> is "any".
has_entries() {
  _flat=$(tr -d ' \t\r\n' < "$1")
  _r="\"ref\":\"$REF\""
  [ "${2:-}" = any ] && _r='"ref":"'
  for _s in '"extraKnownMarketplaces"' '"source":"github"' '"repo":"schalkje/Gimli"' "$_r" '"gimli@gimli":true'; do
    case $_flat in
      *"$_s"*) ;;
      *) return 1 ;;
    esac
  done
  return 0
}

settings() {
  _f=$TOP/$SETTINGS
  source_ok "$SETTINGS" "$STPL" || return 0
  load "$STPL" "$REF"
  _new=$TEXT
  if [ ! -e "$_f" ]; then
    put "$SETTINGS" "$_new"
    return 0
  fi
  if [ ! -f "$_f" ]; then
    fail "$SETTINGS" "$_f exists and is not a file"
    return 0
  fi
  if ! load "$_f" 2>/dev/null; then
    fail "$SETTINGS" "cannot read $_f"
    return 0
  fi
  _cur=$TEXT
  if [ "$_cur" = "$_new" ]; then
    item "$SETTINGS" unchanged
    return 0
  fi
  _old=$(settings_ref "$STPL" "$_f")
  if ref_ok "$_old" && load "$STPL" "$_old" && [ "$TEXT" = "$_cur" ]; then
    put "$SETTINGS" "$_new"
    return 0
  fi
  if has_entries "$_f"; then
    item "$SETTINGS" unchanged
    return 0
  fi
  # A file of the owner's own, or one the claude CLI wrote, with the Gimli
  # entries at another ref and one "ref" key: move only that ref (INSTALL-3.3).
  if has_entries "$_f" any && [ "$(tr -d '\r\n' < "$_f" | grep -o '"ref"[[:space:]]*:' | wc -l)" -eq 1 ]; then
    _new=$(tr -d '\r' < "$_f" | sed "s|\(\"ref\"[[:space:]]*:[[:space:]]*\"\)[^\"]*\"|\1$REF\"|"; echo x)
    put "$SETTINGS" "${_new%x}"
    return 0
  fi
  item "$SETTINGS" failed
  echo "$PROG: $SETTINGS lacks the Gimli entries; add these, then run setup again:" >&2
  printf '%s' "$_new" >&2
  FAILED=1
}

settings

# crlf: standard input with every line ended in CRLF, an unended last line
# included.
crlf() {
  awk '{ printf "%s\r\n", $0 }'
}

# first_crlf <file>: succeed if the first line of the file ends in CRLF.
first_crlf() {
  IFS= read -r _h < "$1" || return 1
  case $_h in
    *"$CR") return 0 ;;
  esac
  return 1
}

# find_block <file>: set _marks to the marker lines of the file in order, b<n>
# for a begin marker on line <n> and e<n> for an end marker, carriage returns
# ignored; and _cur to the lines from a begin marker to the next end marker,
# both included, as they are in the file.
find_block() {
  _marks=''
  _cur=''
  _in=''
  _n=0
  _end=$NL
  while [ -n "$_end" ]; do
    IFS= read -r _line || _end=''
    _n=$((_n + 1))
    replace "$_line" "$CR" ''
    if [ "$REPLACED" = "$BEGIN_MARK" ]; then
      _marks="${_marks}b$_n "
      _in=1
    fi
    if [ -n "$_in" ]; then
      _cur=$_cur$_line$_end
    fi
    if [ "$REPLACED" = "$END_MARK" ]; then
      _marks="${_marks}e$_n "
      _in=''
    fi
  done < "$1"
}

# with_block <file> <first> <last> <block>: the file with <block> in place of
# its lines <first> to <last>.
with_block() {
  if [ "$2" -gt 1 ]; then
    head -n $(($2 - 1)) "$1"
  fi
  printf '%s' "$4"
  tail -n +$(($3 + 1)) "$1"
}

# CLAUDE.md: the template between the markers; the rest of the file is kept.
# The file's line ending is that of its first line; with CRLF every line of
# the file written ends in CRLF.
claude_md() {
  _f=$TOP/CLAUDE.md
  _tpl=$PLUGIN/templates/CLAUDE.gimli.md
  source_ok CLAUDE.md "$_tpl" || return 0
  load "$_tpl"
  case $TEXT in
    ''|*"$NL") ;;
    *) TEXT=$TEXT$NL ;;
  esac
  _block="$BEGIN_MARK$NL$TEXT$END_MARK$NL"
  if [ ! -e "$_f" ]; then
    put CLAUDE.md "$_block"
    return 0
  fi
  if [ ! -f "$_f" ]; then
    fail CLAUDE.md "$_f exists and is not a file"
    return 0
  fi
  if ! find_block "$_f" 2>/dev/null; then
    fail CLAUDE.md "cannot read $_f"
    return 0
  fi
  _crlf=''
  if first_crlf "$_f"; then
    _crlf=1
  fi
  set -- $_marks
  if [ $# -eq 0 ]; then
    if [ -n "$_crlf" ]; then
      _c=$(tr -d '\r' < "$_f" | crlf; echo x)
      _c=${_c%x}
      replace "$_block" "$NL" "$CR$NL"
      _new=$_c$CR$NL$REPLACED
    else
      _c=$(cat "$_f"; echo x)
      _c=${_c%x}
      if [ -n "$_c" ]; then
        case $_c in
          *"$NL") ;;
          *) _c=$_c$NL ;;
        esac
        _c=$_c$NL
      fi
      _new=$_c$_block
    fi
  elif [ $# -eq 2 ] && [ "${1#b}" != "$1" ] && [ "${2#e}" != "$2" ]; then
    _b=${1#b}
    _e=${2#e}
    if [ -n "$_crlf" ]; then
      # Byte for byte, the markers included: a block in LF is repaired.
      replace "$_block" "$NL" "$CR$NL"
      _want=$REPLACED
    else
      # Without carriage returns, and without the end marker's newline, which
      # the last line of the file may lack.
      replace "$_cur" "$CR" ''
      _cur=${REPLACED%"$NL"}
      _want=${_block%"$NL"}
    fi
    if [ "$_cur" = "$_want" ]; then
      item CLAUDE.md unchanged
      return 0
    fi
    if [ -n "$_crlf" ]; then
      _new=$(with_block "$_f" "$_b" "$_e" "$_block" | tr -d '\r' | crlf; echo x)
    else
      _new=$(with_block "$_f" "$_b" "$_e" "$_block"; echo x)
    fi
    _new=${_new%x}
  else
    fail CLAUDE.md "expected one $BEGIN_MARK line followed by one $END_MARK line; fix the markers by hand"
    return 0
  fi
  if write "$_f" "$_new"; then
    item CLAUDE.md updated
  else
    fail CLAUDE.md "cannot write $_f"
  fi
}

claude_md

# has_worktrees <file>: succeed if a line of the file, without carriage
# returns, is .claude/worktrees/ with or without the leading and the trailing
# slash. If not, _line is the text after the file's last newline. Status 2 if
# the file cannot be read.
has_worktrees() {
  _line=''
  _end=$NL
  while [ -n "$_end" ]; do
    IFS= read -r _line || _end=''
    replace "$_line" "$CR" ''
    case ${REPLACED#/} in
      .claude/worktrees|.claude/worktrees/) return 0 ;;
    esac
  done < "$1" || return 2
  return 1
}

# .gitignore: the line .claude/worktrees/ at its end, so that Build's
# worktrees are not committed. The file is kept byte for byte and only added
# to, in its own line ending (that of its first line). A line counts as the
# entry when, without CR, it is .claude/worktrees/ with or without the leading
# and the trailing slash.
gitignore() {
  _f=$TOP/.gitignore
  if [ ! -e "$_f" ]; then
    if write "$_f" ".claude/worktrees/$NL"; then
      item .gitignore created
    else
      fail .gitignore "cannot write $_f"
    fi
    return 0
  fi
  if [ ! -f "$_f" ]; then
    fail .gitignore "$_f exists and is not a file"
    return 0
  fi
  _st=0
  has_worktrees "$_f" 2>/dev/null || _st=$?
  if [ "$_st" -eq 0 ]; then
    item .gitignore unchanged
    return 0
  elif [ "$_st" -eq 2 ]; then
    fail .gitignore "cannot read $_f"
    return 0
  fi
  _eol=$NL
  if first_crlf "$_f"; then
    _eol=$CR$NL
  fi
  _pre=''
  if [ -n "$_line" ]; then
    _pre=$_eol
  fi
  if { printf '%s' "$_pre.claude/worktrees/$_eol" >> "$_f"; } 2>/dev/null; then
    item .gitignore updated
  else
    fail .gitignore "cannot write $_f"
  fi
}

gitignore

# The ruleset, only when asked: it changes the repository's settings.
if [ -z "$RULESET" ]; then
  item "ruleset protect-main" skipped
else
  if OUT=$(sh "$HERE/protect-main.sh" < /dev/null); then
    RC=0
  else
    RC=$?
  fi
  if [ -n "$OUT" ]; then
    printf '%s\n' "$OUT" >&2
  fi
  FIRST=${OUT%%"$NL"*}
  if [ "$RC" -ne 0 ]; then
    fail "ruleset protect-main" "protect-main.sh exited with status $RC"
  else
    case $FIRST in
      "Created ruleset "*) item "ruleset protect-main" created ;;
      "Updated ruleset "*) item "ruleset protect-main" updated ;;
      *) fail "ruleset protect-main" "protect-main.sh printed no Created or Updated line" ;;
    esac
  fi
fi

if [ -n "$FAILED" ]; then
  exit 1
fi
exit 0
