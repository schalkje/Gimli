#!/usr/bin/env sh
# Set up the repository of the working directory for the Gimli lifecycle.
#
#   setup.sh [--ref <tag>] [--ruleset]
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
# The ref defaults to v<version> of .claude-plugin/plugin.json. Prints one
# line per item, "<item>: <status>", the status being created, updated,
# unchanged, skipped or failed, and writes nothing for an item that already
# matches. An existing .claude/settings.json that setup did not write is
# never changed: without the Gimli entries it fails and standard error shows
# them. Exits 1 if an item failed, after every item; 2 before any write on a
# usage error, outside a repository, or in the Gimli repository itself.
# See docs/installing.md and requirement INSTALL-2 of
# docs/specs/installation/spec.md.

set -eu

HERE=$(dirname "$0")
. "$HERE/lib.sh"

PLUGIN=$(cd "$HERE/.." && pwd)

NL='
'
CR=$(printf '\r')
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

# json_version <file>: the top-level "version" of a JSON file, without jq.
# Nested objects are removed first, so a "version" inside one is not taken.
json_version() {
  _j=$(tr -d '\r\n' < "$1")
  _j=${_j#*\{}
  _j=${_j%\}*}
  while :; do
    _n=$(printf '%s' "$_j" | sed 's/{[^{}]*}//g')
    if [ "$_n" = "$_j" ]; then
      break
    fi
    _j=$_n
  done
  printf '%s' "$_j" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'
}

# common_dir <dir>: the physical path of the git common directory of the
# repository whose top level is <dir>; nothing if <dir> is not a top level.
common_dir() {
  _top=$(cd "$1" && git rev-parse --show-toplevel 2>/dev/null) || return 0
  [ "$(cd "$_top" && pwd -P)" = "$(cd "$1" && pwd -P)" ] || return 0
  _gcd=$(cd "$1" && git rev-parse --git-common-dir 2>/dev/null) || return 0
  (cd "$1" && cd "$_gcd" && pwd -P)
}

# --- Checks. Nothing is written and gh is not called before they pass. ---

REF=''
HAVE_REF=''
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
  if ! printf '%s\n' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    echo "$PROG: .claude-plugin/plugin.json has no version of the form <n>.<n>.<n> (found '$VERSION'); give --ref <tag>" >&2
    exit 2
  fi
  REF=v$VERSION
fi

TOP=$(git rev-parse --show-toplevel 2>/dev/null) || TOP=''
if [ -z "$TOP" ]; then
  echo "$PROG: not in a git repository" >&2
  exit 2
fi

# Gimli's own workflows run its in-tree scripts and are not the templates, so
# setup refuses the repository it comes from, a linked worktree included.
SELF=$(common_dir "$PLUGIN") || SELF=''
TARGET=$(common_dir "$TOP") || TARGET=''
if [ "$(cd "$TOP" && pwd -P)" = "$(cd "$PLUGIN" && pwd -P)" ] ||
   { [ -n "$SELF" ] && [ "$SELF" = "$TARGET" ]; }; then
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

# Text is carried in variables with an "x" after it, so that command
# substitution keeps its final newlines; write drops the "x".

# plain <file>: the file without carriage returns.
plain() {
  tr -d '\r' < "$1"
  echo x
}

# render <file> <ref>: the file without carriage returns, every
# __GIMLI_REF__ replaced by <ref>.
render() {
  tr -d '\r' < "$1" | sed "s|__GIMLI_REF__|$2|g"
  echo x
}

# write <file> <text>: write <text> without its "x"; fail quietly.
write() {
  mkdir -p "$(dirname "$1")" 2>/dev/null || return 1
  (printf '%s' "${2%x}" > "$1") 2>/dev/null
}

# put <item> <text>: bring the file <item> under the top level to <text>.
# A file that differs from <text> only in carriage returns matches.
put() {
  _f=$TOP/$1
  if [ -f "$_f" ]; then
    if [ "$(plain "$_f")" = "$2" ]; then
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

# The issue and pull request templates, copied as they are.
set +f
for _src in "$PLUGIN"/.github/ISSUE_TEMPLATE/*; do
  [ -f "$_src" ] || continue
  put ".github/ISSUE_TEMPLATE/${_src##*/}" "$(plain "$_src")"
done
set -f
if source_ok .github/PULL_REQUEST_TEMPLATE.md "$PLUGIN/.github/PULL_REQUEST_TEMPLATE.md"; then
  put .github/PULL_REQUEST_TEMPLATE.md "$(plain "$PLUGIN/.github/PULL_REQUEST_TEMPLATE.md")"
fi

# The workflows, with the ref filled in.
set +f
for _src in "$PLUGIN"/templates/workflows/*; do
  [ -f "$_src" ] || continue
  put ".github/workflows/${_src##*/}" "$(render "$_src" "$REF")"
done
set -f

# The labels. A label of the same name in any letter case matches; an
# existing label is never edited.
label_color() {
  case $1 in
    stage:refine) echo 0E8A16 ;;
    stage:plan) echo 1D76DB ;;
    stage:build) echo 5319E7 ;;
    stage:test) echo FBCA04 ;;
    stage:evidence) echo F9D0C4 ;;
    stage:assess) echo D4C5F9 ;;
    stage:review) echo 0052CC ;;
    stage:merge) echo 006B75 ;;
    risk:low) echo C2E0C6 ;;
    risk:medium) echo FEF2C0 ;;
    risk:high) echo F9A86C ;;
    risk:critical) echo B60205 ;;
    *) echo 0E8A16 ;;
  esac
}

label_description() {
  case $1 in
    stage:*) echo "Lifecycle stage: ${1#stage:}" ;;
    risk:*) echo "Risk tier: ${1#risk:}" ;;
    *) echo "A lesson to feed back into the Gimli lifecycle" ;;
  esac
}

if HAVE=$(gh label list --limit 1000 --json name --jq '.[].name' < /dev/null); then
  HAVE=$(printf '%s\n' "$HAVE" | tr '[:upper:]' '[:lower:]')
  for _l in $LABELS; do
    if printf '%s\n' "$HAVE" | grep -qxF "$_l"; then
      item "label $_l" unchanged
    elif _err=$(gh label create "$_l" --color "$(label_color "$_l")" \
        --description "$(label_description "$_l")" < /dev/null 2>&1 >/dev/null); then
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
  _new=$(render "$STPL" "$REF")
  if [ ! -e "$_f" ]; then
    put "$SETTINGS" "$_new"
    return 0
  fi
  if [ ! -f "$_f" ]; then
    fail "$SETTINGS" "$_f exists and is not a file"
    return 0
  fi
  _cur=$(plain "$_f")
  if [ "$_cur" = "$_new" ]; then
    item "$SETTINGS" unchanged
    return 0
  fi
  _old=$(settings_ref "$STPL" "$_f")
  if ref_ok "$_old" && [ "$(render "$STPL" "$_old")" = "$_cur" ]; then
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
    put "$SETTINGS" "$(tr -d '\r' < "$_f" | sed "s|\(\"ref\"[[:space:]]*:[[:space:]]*\"\)[^\"]*\"|\1$REF\"|"; echo x)"
    return 0
  fi
  item "$SETTINGS" failed
  echo "$PROG: $SETTINGS lacks the Gimli entries; add these, then run setup again:" >&2
  printf '%s' "${_new%x}" >&2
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
  _h=$(head -n 1 "$1" | od -An -v -tx1 | tr -d ' \n')
  case $_h in
    (*0d0a) return 0 ;;
  esac
  return 1
}

# CLAUDE.md: the template between the markers; the rest of the file is kept.
# The file's line ending is that of its first line; with CRLF every line of
# the file written ends in CRLF.
claude_md() {
  _f=$TOP/CLAUDE.md
  _tpl=$PLUGIN/templates/CLAUDE.gimli.md
  source_ok CLAUDE.md "$_tpl" || return 0
  _lines=$(tr -d '\r' < "$_tpl" | awk '{ print }'; echo x)
  _block="$BEGIN_MARK$NL${_lines%x}$END_MARK$NL"
  if [ ! -e "$_f" ]; then
    put CLAUDE.md "${_block}x"
    return 0
  fi
  if [ ! -f "$_f" ]; then
    fail CLAUDE.md "$_f exists and is not a file"
    return 0
  fi
  _crlf=''
  if first_crlf "$_f"; then
    _crlf=1
  fi
  _marks=$(awk -v b="$BEGIN_MARK" -v e="$END_MARK" '
    { gsub(/\r/, "") }
    $0 == b { printf "b%d ", NR }
    $0 == e { printf "e%d ", NR }' "$_f")
  set -- $_marks
  if [ $# -eq 0 ]; then
    if [ -n "$_crlf" ]; then
      _c=$(tr -d '\r' < "$_f" | crlf; echo x)
      _c=${_c%x}
      _new="$_c$CR$NL$(printf '%s' "$_block" | crlf; echo x)"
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
      _new="$_c${_block}x"
    fi
  elif [ $# -eq 2 ] && [ "${1#b}" != "$1" ] && [ "${2#e}" != "$2" ]; then
    _b=${1#b}
    _e=${2#e}
    if [ -n "$_crlf" ]; then
      # Byte for byte, the markers included: a block in LF is repaired.
      _cur=$(head -n "$_e" "$_f" | tail -n +"$_b"; echo x)
      _want=$(printf '%s' "$_block" | crlf; echo x)
    else
      _cur=$(awk -v b="$_b" -v e="$_e" 'NR > b && NR < e' "$_f" | tr -d '\r'; echo x)
      _want=$_lines
    fi
    if [ "$_cur" = "$_want" ]; then
      item CLAUDE.md unchanged
      return 0
    fi
    _new=$(
      {
        if [ "$_b" -gt 1 ]; then
          head -n $((_b - 1)) "$_f"
        fi
        printf '%s' "$_block"
        tail -n +$((_e + 1)) "$_f"
      } | if [ -n "$_crlf" ]; then tr -d '\r' | crlf; else cat; fi
      echo x
    )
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

# .gitignore: the line .claude/worktrees/ at its end, so that Build's
# worktrees are not committed. The file is kept byte for byte and only added
# to, in its own line ending (that of its first line). A line counts as the
# entry when, without CR, it is .claude/worktrees/ with or without the leading
# and the trailing slash.
gitignore() {
  _f=$TOP/.gitignore
  if [ ! -e "$_f" ]; then
    if write "$_f" ".claude/worktrees/${NL}x"; then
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
  if tr -d '\r' < "$_f" | grep -Eqx '/?\.claude/worktrees/?'; then
    item .gitignore unchanged
    return 0
  fi
  _eol=$NL
  if first_crlf "$_f"; then
    _eol=$CR$NL
  fi
  _pre=''
  _last=$(tail -c 1 "$_f" | od -An -v -tx1 | tr -d ' \n')
  if [ -n "$_last" ] && [ "$_last" != 0a ]; then
    _pre=$_eol
  fi
  if (printf '%s' "$_pre.claude/worktrees/$_eol" >> "$_f") 2>/dev/null; then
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
