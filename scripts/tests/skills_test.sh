#!/usr/bin/env sh
# Test the frontmatter and preamble of the skills in skills/ (the plugin's).
#
#   sh scripts/tests/skills_test.sh
#   SKILLS_DIR=<folder> sh scripts/tests/skills_test.sh
#
# Covers SKILL-2.1, SKILL-2.2, SKILL-3.12, SKILL-9.5, SKILL-10.2, SKILL-11.5 and
# RETRO-7.1 in docs/specs/stage-skills/spec.md and docs/specs/retro/spec.md
# (SKILL-9.5 and SKILL-14.1 read the other .md files of a skill's folder too;
# SKILL-3.12: the preamble has a section headed "Test commands and CI" and test
# and review cite it; SKILL-9.5: no skill contains git checkout,
# git switch or gh pr checkout, and plan, build, test, evidence, assess and
# review cite the preamble's section "The change's worktree"; SKILL-10.2: the
# preamble has a section headed "No accidental trigger" and no file under the
# skills folder contains the at-sign followed by claude, in any case; SKILL-11.5:
# _shared/grilling.md exists and credits mattpocock/skills, refine and plan cite
# it, and no folder grill or grilling is a skill; RETRO-7.1: retro cites the
# preamble and reference.md, credits mattpocock/skills, names "## Retro" and
# the lesson label, and retro/reference.md exists; retro is exempt from SKILL-2.2
# as setup is). Also the text checks of #225 (check_stops, lines "ok text <ID>:"):
# SKILL-1.4, SKILL-3.13, SKILL-7.10, SKILL-8.4, SKILL-8.5, SKILL-8.10 to
# SKILL-8.13, SKILL-12.1 to SKILL-12.5, SKILL-13.1, SKILL-13.2 and RETRO-6.3, and
# of #266: SKILL-7.11, SKILL-7.12, SKILL-8.14, SKILL-8.15, SKILL-12.6, SKILL-14.1,
# SKILL-14.5, SKILL-14.6 and SKILL-14.7, of #291: SKILL-3.15 and SKILL-3.16, of
# #338: SKILL-2.4 and SKILL-2.5, of #285: SKILL-8.16 and SKILL-14.8, of #268:
# SKILL-3.17, SKILL-7.15 and SKILL-8.17, and of #375: SKILL-3.18, SKILL-7.16,
# SKILL-8.20 and SKILL-8.21:
# each skill states its rule, run on the
# real skills folder and on fixtures. check_own_reads (SKILL-14.1) adds that no
# skill that reads records or objections does so with a gh query of its own.
# First checks the real skills folder (SKILLS_DIR, default skills/ under the
# repository root; SKILL-2.2 applies to the stage skills, not to setup), then runs fixture folders built in a temporary directory
# to show that the checker rejects what it must reject and accepts what it
# must accept. Prints one line per check and a summary; exits 1 if any check
# fails. Uses no network and no gh.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)
SKILLS_DIR=${SKILLS_DIR:-$ROOT/skills}

PASS=0
FAIL=0

CR=$(printf '\r')
TAB=$(printf '\t')
NL='
'

# The readers below start no process: a pipe per question made this file take
# minutes on Windows (#287).

# scan <file>: reads the file once and sets
# - FLAT: the text on one line, with CR, LF and tab turned into spaces and runs
#   of spaces squeezed, so a line break or CRLF does not hide a phrase;
# - FLAGGED: yes when the frontmatter (the block between a first line of
#   exactly --- and the next such line, or the end of the file if never closed)
#   has a line starting with disable-model-invocation: after optional spaces.
scan() {
  FLAT=
  FLAGGED=
  _front=first
  set -f
  while IFS= read -r _l || [ -n "$_l" ]; do
    case "$_front:${_l%"$CR"}" in
      (first:---) _front=in ;;
      (first:*|in:---) _front=out ;;
      (in:*disable-model-invocation:*)
        _key=${_l%%disable-model-invocation:*}
        case "$_key" in (*[!\ ]*) ;; (*) FLAGGED=yes ;; esac ;;
    esac
    IFS=" $TAB$CR"
    # Unquoted: the split at white space is what squeezes the line.
    # shellcheck disable=SC2086
    set -- $_l
    [ $# -eq 0 ] || FLAT="$FLAT $*"
    unset IFS
  done < "$1"
  set +f
}

# expected_stage: sets STAGE to the first `stage:<name>` in backticks in FLAT
# whose name is a lifecycle stage, or to nothing when there is none.
expected_stage() {
  STAGE=
  _rest=$FLAT
  while :; do
    case "$_rest" in (*'`stage:'*) ;; (*) return 0 ;; esac
    _rest=${_rest#*'`stage:'}
    case "${_rest%%'`'*}" in
      (refine|plan|build|test|evidence|assess|review|merge)
        case "$_rest" in (*'`'*) STAGE=${_rest%%'`'*}; return 0 ;; esac ;;
    esac
  done
}

# slurp <file>: sets TEXT to the lines of the file, without carriage returns at
# their ends, each with a line break before and after it.
slurp() {
  TEXT=$NL
  while IFS= read -r _l || [ -n "$_l" ]; do
    TEXT=$TEXT${_l%"$CR"}$NL
  done < "$1"
}

# has_heading <file> <text>: true when the file has the heading, at any level,
# with an optional "N. " before the text and spaces after it.
has_heading() {
  while IFS= read -r _l || [ -n "$_l" ]; do
    case "$_l" in ('#'*"$2"*) ;; (*) continue ;; esac
    _l=${_l%"$CR"}
    _l=${_l%"${_l##*[! ]}"}
    _marks=${_l%%[!#]*}
    [ "${#_marks}" -le 6 ] || continue
    _l=${_l#"$_marks"}
    case "$_l" in (' '*) _l=${_l#?} ;; (*) continue ;; esac
    _num=${_l%%[!0-9]*}
    [ -z "$_num" ] || _l=${_l#"$_num. "}
    [ "$_l" = "$2" ] && return 0
  done < "$1"
  return 1
}

# check_skills <dir>: for each skill folder in <dir> (a direct subfolder whose
# name does not start with _), prints the SKILL-2.1, SKILL-2.2 and SKILL-9.5
# lines. A folder with no SKILL.md gets no SKILL-9.5 line.
# Returns 0 only when it printed no FAIL line.
check_skills() {
  _dir=$1
  _n=0
  _bad=0
  for _p in "$_dir"/*/; do
    [ -d "$_p" ] || continue
    _skill=${_p%/}
    _skill=${_skill##*/}
    case "$_skill" in _*) continue ;; esac
    _n=$((_n + 1))
    _f="$_p/SKILL.md"
    if [ ! -f "$_f" ]; then
      echo "FAIL SKILL-2.2: $_skill has no SKILL.md"
      _bad=$((_bad + 1))
      continue
    fi
    scan "$_f"
    if [ "$FLAGGED" = yes ]; then
      echo "FAIL SKILL-2.1: $_skill sets disable-model-invocation in its frontmatter"
      _bad=$((_bad + 1))
    else
      echo "ok SKILL-2.1: $_skill does not set disable-model-invocation"
    fi
    # SKILL-2.2 applies to stage skills; setup and retro are skills, not stages.
    if [ "$_skill" != setup ] && [ "$_skill" != retro ]; then
    expected_stage
    _stage=$STAGE
    _cite=no
    case "$FLAT" in (*_shared/preamble.md*) _cite=yes ;; esac
    if [ "$_cite" = no ]; then
      echo "FAIL SKILL-2.2: $_skill does not cite _shared/preamble.md"
      _bad=$((_bad + 1))
    fi
    if [ -z "$_stage" ]; then
      echo "FAIL SKILL-2.2: $_skill does not name its expected stage as stage:<stage>"
      _bad=$((_bad + 1))
    fi
    if [ "$_cite" = yes ] && [ -n "$_stage" ]; then
      echo "ok SKILL-2.2: $_skill cites _shared/preamble.md and names stage:$_stage"
    fi
    fi
    # SKILL-9.5: match on FLAT, so a line break or CRLF does not hide a command.
    # A skill can keep part of its steps in other .md files of its folder.
    _own=$FLAT
    _all=$FLAT
    for _x in "$_p"/*.md; do
      case "$_x" in (*/SKILL.md) continue ;; esac
      [ -f "$_x" ] || continue
      scan "$_x"
      _all="$_all $FLAT"
    done
    FLAT=$_own
    _found=0
    for _c in "git checkout" "git switch" "gh pr checkout"; do
      case "$_all" in
        (*"$_c"*)
          echo "FAIL SKILL-9.5: $_skill contains \"$_c\""
          _bad=$((_bad + 1))
          _found=1 ;;
      esac
    done
    if [ "$_found" -eq 0 ]; then
      echo "ok SKILL-9.5: $_skill contains none of \"git checkout\", \"git switch\", \"gh pr checkout\""
    fi
    case "$_skill" in
      plan|build|test|evidence|assess|review)
        _tree=no
        case "$FLAT" in (*"The change's worktree"*) _tree=$_cite ;; esac
        if [ "$_tree" = yes ]; then
          echo "ok SKILL-9.5: $_skill cites \"The change's worktree\" of _shared/preamble.md"
        else
          echo "FAIL SKILL-9.5: $_skill does not cite \"The change's worktree\" of _shared/preamble.md"
          _bad=$((_bad + 1))
        fi ;;
    esac
  done
  if [ "$_n" -eq 0 ]; then
    echo "FAIL SKILL-2.1: no skills found in $_dir"
    echo "FAIL SKILL-2.2: no skills found in $_dir"
    echo "FAIL SKILL-9.5: no skills found in $_dir"
    _bad=$((_bad + 3))
  fi
  [ "$_bad" -eq 0 ]
}

# check_trigger <dir>: the SKILL-10.2 lines for <dir>. Prints the section line
# for _shared/preamble.md (a heading "No accidental trigger", any level, with
# an optional "N. " before the words), then one FAIL line per file under <dir>
# that contains the at-sign followed by claude, ignoring case, or one ok line
# when none does. The trigger text is built from parts so this file never
# holds it. Returns 0 only when it printed no FAIL line.
check_trigger() {
  _dir=$1
  _tbad=0
  _at='@'
  _files=
  [ ! -d "$_dir" ] || _files=$(find "$_dir" -type f 2>/dev/null | LC_ALL=C sort)
  if [ -z "$_files" ]; then
    printf 'FAIL SKILL-10.2: no files found in %s\n' "$_dir"
    return 1
  fi
  _pre="$_dir/_shared/preamble.md"
  if [ ! -f "$_pre" ]; then
    printf 'FAIL SKILL-10.2: no _shared/preamble.md in %s\n' "$_dir"
    _tbad=$((_tbad + 1))
  elif has_heading "$_pre" 'No accidental trigger'; then
    echo 'ok SKILL-10.2: _shared/preamble.md has a section headed "No accidental trigger"'
  else
    echo 'FAIL SKILL-10.2: _shared/preamble.md has no section headed "No accidental trigger"'
    _tbad=$((_tbad + 1))
  fi
  _hits=0
  while IFS= read -r _f; do
    slurp "$_f"
    case "$TEXT" in
      (*"$_at"[cC][lL][aA][uU][dD][eE]*)
        printf 'FAIL SKILL-10.2: %s contains the at-sign followed by claude\n' "${_f#"$_dir"/}"
        _hits=$((_hits + 1)) ;;
    esac
  done <<FILES
$_files
FILES
  if [ "$_hits" -gt 0 ]; then
    _tbad=$((_tbad + _hits))
  else
    printf 'ok SKILL-10.2: no file under %s contains the at-sign followed by claude\n' "$_dir"
  fi
  [ "$_tbad" -eq 0 ]
}

# _has <file> <string>: true when the file, with carriage returns removed,
# contains the string (fixed, case-sensitive).
_has() {
  slurp "$1"
  case "$TEXT" in (*"$2"*) return 0 ;; esac
  return 1
}

# _no_skills <dir>: true when <dir> is missing or has no entries.
_no_skills() {
  for _e in "$1"/* "$1"/.[!.]*; do
    [ -e "$_e" ] && return 1
  done
  return 0
}

# check_grilling <dir>: the SKILL-11.5 lines for <dir>. Returns 0 only when it
# printed no FAIL line.
check_grilling() {
  _dir=$1
  _gbad=0
  if _no_skills "$_dir"; then
    echo "FAIL SKILL-11.5: no skills found in $_dir"
    return 1
  fi
  _g="$_dir/_shared/grilling.md"
  if [ ! -f "$_g" ]; then
    echo "FAIL SKILL-11.5: _shared/grilling.md does not exist"
    _gbad=$((_gbad + 1))
  elif _has "$_g" 'mattpocock/skills'; then
    echo "ok SKILL-11.5: _shared/grilling.md exists and credits mattpocock/skills"
  else
    echo "FAIL SKILL-11.5: _shared/grilling.md does not credit mattpocock/skills"
    _gbad=$((_gbad + 1))
  fi
  for _s in refine plan; do
    if [ -f "$_dir/$_s/SKILL.md" ] && _has "$_dir/$_s/SKILL.md" '_shared/grilling.md'; then
      echo "ok SKILL-11.5: $_s cites _shared/grilling.md"
    else
      echo "FAIL SKILL-11.5: $_s does not cite _shared/grilling.md"
      _gbad=$((_gbad + 1))
    fi
  done
  _found=0
  for _s in grill grilling; do
    if [ -d "$_dir/$_s" ]; then
      echo "FAIL SKILL-11.5: folder $_s is a skill, the method is a reference file"
      _gbad=$((_gbad + 1))
      _found=1
    fi
  done
  if [ "$_found" -eq 0 ]; then
    echo "ok SKILL-11.5: no folder named grill or grilling under $_dir"
  fi
  [ "$_gbad" -eq 0 ]
}

# check_retro <dir>: the RETRO-7.1 lines for <dir>. Returns 0 only when it
# printed no FAIL line.
check_retro() {
  _dir=$1
  _rbad=0
  if _no_skills "$_dir"; then
    echo "FAIL RETRO-7.1: no skills found in $_dir"
    return 1
  fi
  _r="$_dir/retro/SKILL.md"
  if [ ! -f "$_r" ]; then
    echo "FAIL RETRO-7.1: retro has no SKILL.md"
    return 1
  fi
  _rc() { # <verb> <text> <needle>
    if _has "$_r" "$3"; then
      echo "ok RETRO-7.1: retro $1s $2"
    else
      echo "FAIL RETRO-7.1: retro does not $1 $2"
      _rbad=$((_rbad + 1))
    fi
  }
  _rc cite '_shared/preamble.md' '_shared/preamble.md'
  _rc cite 'reference.md' 'reference.md'
  _rc credit 'mattpocock/skills' 'mattpocock/skills'
  _rc name '"## Retro"' '## Retro'
  _rc name 'the lesson label' '`lesson`'
  if [ -f "$_dir/retro/reference.md" ]; then
    echo "ok RETRO-7.1: retro/reference.md exists"
  else
    echo "FAIL RETRO-7.1: retro/reference.md does not exist"
    _rbad=$((_rbad + 1))
  fi
  [ "$_rbad" -eq 0 ]
}

# check_length <dir>: every SKILL.md has fewer than 500 lines, the limit of the
# skill authoring best practices: a run loads the whole file. What only some
# runs need goes in a file of its own that the skill links. Returns 0 only when
# it printed no FAIL line. No spec has a scenario for it.
check_length() {
  _bad=0
  for _f in "$1"/*/SKILL.md; do
    [ -f "$_f" ] || continue
    _n=0
    while IFS= read -r _l || [ -n "$_l" ]; do _n=$((_n + 1)); done < "$_f"
    _s=${_f%/SKILL.md}
    _s=${_s##*/}
    if [ "$_n" -lt 500 ]; then
      echo "ok length: $_s/SKILL.md has fewer than 500 lines"
    else
      echo "FAIL length: $_s/SKILL.md has $_n lines, the limit is 499"
      _bad=1
    fi
  done
  return "$_bad"
}

# check_ci_rule <dir>: the SKILL-3.12 lines for <dir>: the section, test,
# review. A skill cites the section as in SKILL-9.5. Returns 0 only when it
# printed no FAIL line.
check_ci_rule() {
  _dir=$1
  _cbad=0
  if _no_skills "$_dir"; then
    echo "FAIL SKILL-3.12: no skills found in $_dir"
    return 1
  fi
  _pre="$_dir/_shared/preamble.md"
  if [ ! -f "$_pre" ]; then
    echo "FAIL SKILL-3.12: no _shared/preamble.md in $_dir"
    _cbad=$((_cbad + 1))
  elif has_heading "$_pre" 'Test commands and CI'; then
    echo 'ok SKILL-3.12: _shared/preamble.md has a section headed "Test commands and CI"'
  else
    echo 'FAIL SKILL-3.12: _shared/preamble.md has no section headed "Test commands and CI"'
    _cbad=$((_cbad + 1))
  fi
  for _s in test review; do
    FLAT=
    [ ! -f "$_dir/$_s/SKILL.md" ] || scan "$_dir/$_s/SKILL.md"
    _cite=no
    case "$FLAT" in
      (*'_shared/preamble.md'*)
        case "$FLAT" in
          (*'Test commands and CI'*) _cite=yes ;;
        esac ;;
    esac
    if [ "$_cite" = yes ]; then
      echo "ok SKILL-3.12: $_s cites \"Test commands and CI\" of _shared/preamble.md"
    else
      echo "FAIL SKILL-3.12: $_s does not cite \"Test commands and CI\" of _shared/preamble.md"
      _cbad=$((_cbad + 1))
    fi
  done
  [ "$_cbad" -eq 0 ]
}

# trig_is <want status> <dir> <output file> <line>...: like check_is, for
# check_trigger.
trig_is() {
  _tw=$1
  _cdir=$2
  _cout=$3
  shift 3
  check_trigger "$_cdir" > "$_cout"
  _tst=$?
  [ "$_tst" -eq "$_tw" ] || return 1
  has_lines "$_cout" "$@"
}

# verdict <id> <description> <status>: prints the ok or FAIL line for a
# fixture case; status 0 means the case behaved as expected.
verdict() {
  if [ "$3" -eq 0 ]; then
    PASS=$((PASS + 1))
    echo "ok $1: $2"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL $1: $2"
  fi
}

# has_lines <file> <line>...: true when every line is a whole line of file.
has_lines() {
  slurp "$1"
  shift
  for _hl_line in "$@"; do
    case "$TEXT" in (*"$NL$_hl_line$NL"*) ;; (*) return 1 ;; esac
  done
  return 0
}

# run_case <dir> <output file>: runs check_skills with its output captured
# in the file; sets RUN_STATUS.
run_case() {
  check_skills "$1" > "$2"
  RUN_STATUS=$?
}

# check_is <want status> <dir> <output file> <line>...: true when the checker
# returns the wanted status on <dir> and the captured output has each line.
check_is() {
  _want=$1
  _cdir=$2
  _cout=$3
  shift 3
  run_case "$_cdir" "$_cout"
  [ "$RUN_STATUS" -eq "$_want" ] || return 1
  has_lines "$_cout" "$@"
}

# Fixtures. Every fixture skill file starts from body, the compliant file.
body() {
  cat <<'EOF'
---
name: demo
description: A demo skill.
argument-hint: <issue-number>
---

# /demo

Follow `../_shared/preamble.md` with expected stage: `stage:build`.
EOF
}

to_crlf() {
  awk '{ printf "%s\r\n", $0 }'
}

# flag_line <value>: the compliant file with a disable-model-invocation line
# after argument-hint. An empty value gives the key with no value.
flag_line() {
  body | awk -v v="$1" '{ print } /^argument-hint:/ { print "disable-model-invocation:" (v == "" ? "" : " " v) }'
}

# place <case> <skill>: reads a SKILL.md from standard input into the fixture
# folder <case>/<skill>/SKILL.md under the temporary directory.
place() {
  [ -d "$T/$1/$2" ] || mkdir -p "$T/$1/$2" || return 1
  while IFS= read -r _l || [ -n "$_l" ]; do
    printf '%s\n' "$_l"
  done > "$T/$1/$2/SKILL.md"
}

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' INT TERM

# The real skills folder: the checker's own lines are the evidence.
run_case "$SKILLS_DIR" "$T/real.out"
cat "$T/real.out"
PASS=$((PASS + $(grep -c '^ok ' "$T/real.out")))
FAIL=$((FAIL + $(grep -c '^FAIL ' "$T/real.out")))
if [ "$RUN_STATUS" -ne 0 ] && [ "$(grep -c '^FAIL ' "$T/real.out")" -eq 0 ]; then
  FAIL=$((FAIL + 1))
fi

# The real skills folder for SKILL-10.2.
check_trigger "$SKILLS_DIR" > "$T/trig.real"
TRIG_STATUS=$?
cat "$T/trig.real"
PASS=$((PASS + $(grep -c '^ok ' "$T/trig.real")))
FAIL=$((FAIL + $(grep -c '^FAIL ' "$T/trig.real")))
if [ "$TRIG_STATUS" -ne 0 ] && [ "$(grep -c '^FAIL ' "$T/trig.real")" -eq 0 ]; then
  FAIL=$((FAIL + 1))
fi

# The real skills folder for SKILL-11.5, RETRO-7.1, SKILL-3.12 and the length.
for _fn in check_grilling check_retro check_ci_rule check_length; do
  $_fn "$SKILLS_DIR" > "$T/gr.real"
  _GS=$?
  cat "$T/gr.real"
  PASS=$((PASS + $(grep -c '^ok ' "$T/gr.real")))
  FAIL=$((FAIL + $(grep -c '^FAIL ' "$T/gr.real")))
  if [ "$_GS" -ne 0 ] && [ "$(grep -c '^FAIL ' "$T/gr.real")" -eq 0 ]; then
    FAIL=$((FAIL + 1))
  fi
done

# SKILL-2.1 fixtures.
flag_line true | place flagged demo
body | place compliant demo
flag_line false | place flag-false demo
flag_line "" | place flag-empty demo
flag_line true | to_crlf | place flag-crlf demo
body | to_crlf | place compliant-crlf demo
body | awk '{ print } /^Follow/ { print ""; print "Setting disable-model-invocation: true in the body does nothing."; print ""; print "```"; print "disable-model-invocation: true"; print "```" }' | place body-mention demo
printf 'disable-model-invocation: true\n---\nSome text.\n---\n\nFollow `../_shared/preamble.md` with expected stage: `stage:build`.\n' | place no-frontmatter demo
body | sed 's/^description: .*/description: Never set disable-model-invocation: true here./' | place description-mention demo
flag_line true | awk '/^---$/ && ++n == 2 { exit } { print }' | place unclosed demo
body | place two-skills a
flag_line true | place two-skills b
mkdir -p "$T/shared/_shared"
printf 'disable-model-invocation: true\n---\nShared text.\n---\n' > "$T/shared/_shared/preamble.md"
body | place shared demo
mkdir -p "$T/empty"

# SKILL-2.2 fixtures.
body | sed 's|^Follow .*|Expected stage: `stage:build`.|' | place no-citation demo
body | sed 's|^Follow .*|Follow `../_shared/preamble.md`.|' | place no-stage demo
body | sed 's/stage:build/stage:deploy/' | place bad-stage demo
body | sed 's/`stage:build`/stage:build/' | place no-backticks demo
body | sed 's/`stage:build`/`stage:testing`/' | place prefix-stage demo
body | sed 's/stage:build/stage:Build/' | place case-stage demo
for _s in refine plan build test evidence assess review merge; do
  body | sed "s/\`stage:build\`/\`stage:$_s\`/" | place all-stages "s-$_s"
done
body | sed 's|^Follow .*|Follow `../_shared/preamble.md`, not `stage:deploy`, but `stage:evidence`.|' | place mixed-stages demo
body | sed 's|_shared/preamble.md|preamble.md|' | place wrong-path demo
mkdir -p "$T/no-skill-md/demo"
echo "Notes only." > "$T/no-skill-md/demo/notes.md"
body | sed 's|^Follow .*|Read the rules.|' | place both-wrong demo

# setup is not a stage skill: SKILL-2.2 does not apply, SKILL-2.1 still does.
printf -- '---\nname: setup\ndescription: Set up.\n---\n\nNo stage here.\n' | place setup-skill setup
flag_line true | place setup-flagged setup

# SKILL-2.1 cases.
check_is 1 "$T/flagged" "$T/o.flagged" "FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter"
verdict SKILL-2.1 "flagged fixture is rejected" $?

check_is 0 "$T/compliant" "$T/o.compliant" "ok SKILL-2.1: demo does not set disable-model-invocation"
verdict SKILL-2.1 "compliant fixture is accepted" $?

check_is 1 "$T/flag-false" "$T/o.flag-false" "FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter"
verdict SKILL-2.1 "flag with value false is rejected" $?

check_is 1 "$T/flag-empty" "$T/o.flag-empty" "FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter"
verdict SKILL-2.1 "flag with no value is rejected" $?

check_is 1 "$T/flag-crlf" "$T/o.flag-crlf" "FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter"
verdict SKILL-2.1 "flag in a CRLF frontmatter is rejected" $?

check_is 0 "$T/compliant-crlf" "$T/o.compliant-crlf" "ok SKILL-2.1: demo does not set disable-model-invocation"
verdict SKILL-2.1 "compliant CRLF fixture is accepted" $?

check_is 0 "$T/body-mention" "$T/o.body-mention" "ok SKILL-2.1: demo does not set disable-model-invocation"
verdict SKILL-2.1 "the flag outside the frontmatter is ignored" $?

check_is 0 "$T/no-frontmatter" "$T/o.no-frontmatter" "ok SKILL-2.1: demo does not set disable-model-invocation"
verdict SKILL-2.1 "a file with no frontmatter is not flagged" $?

check_is 0 "$T/description-mention" "$T/o.description-mention" "ok SKILL-2.1: demo does not set disable-model-invocation"
verdict SKILL-2.1 "a description that mentions the flag is not flagged" $?

check_is 1 "$T/unclosed" "$T/o.unclosed" "FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter"
verdict SKILL-2.1 "an unclosed frontmatter with the flag is rejected" $?

_two=0
check_is 1 "$T/two-skills" "$T/o.two-skills" "ok SKILL-2.1: a does not set disable-model-invocation" "FAIL SKILL-2.1: b sets disable-model-invocation in its frontmatter" || _two=1
[ "$(grep -c '^FAIL SKILL-2.1: a ' "$T/o.two-skills")" -eq 0 ] || _two=1
verdict SKILL-2.1 "only the flagged skill is reported" "$_two"

_shared=0
run_case "$T/shared" "$T/o.shared"
[ "$RUN_STATUS" -eq 0 ] || _shared=1
grep -q ': _shared' "$T/o.shared" && _shared=1
verdict SKILL-2.1 "folders starting with _ are skipped" "$_shared"

_none=0
check_is 1 "$T/empty" "$T/o.empty" "FAIL SKILL-2.1: no skills found in $T/empty" || _none=1
check_is 1 "$T/nope" "$T/o.nope" "FAIL SKILL-2.1: no skills found in $T/nope" || _none=1
verdict SKILL-2.1 "a folder with no skills is rejected" "$_none"

# The length: 499 lines pass, 500 fail.
_o=0
_text=line
_n=1
while [ "$_n" -lt 499 ]; do _text=$_text${NL}line; _n=$((_n + 1)); done
printf '%s\n' "$_text" | place len-ok demo
printf '%s\nline\n' "$_text" | place len-long demo
check_length "$T/len-ok" > "$T/o.len" || _o=1
[ "$(cat "$T/o.len")" = "ok length: demo/SKILL.md has fewer than 500 lines" ] || _o=1
check_length "$T/len-long" > "$T/o.len" && _o=1
[ "$(cat "$T/o.len")" = "FAIL length: demo/SKILL.md has 500 lines, the limit is 499" ] || _o=1
verdict length "a skill of 500 lines is rejected, one of 499 is accepted" "$_o"

# SKILL-2.2 cases.
_su=0
run_case "$T/setup-skill" "$T/o2.setup"
[ "$RUN_STATUS" -eq 0 ] || _su=1
grep -q 'SKILL-2.2' "$T/o2.setup" && _su=1
verdict SKILL-2.2 "skills/setup is not held to a stage" "$_su"

_su=0
run_case "$T/setup-flagged" "$T/o2.setup2"
grep -q '^FAIL SKILL-2.1: setup sets' "$T/o2.setup2" || _su=1
verdict SKILL-2.1 "setup is still checked for the flag" "$_su"

check_is 0 "$T/compliant" "$T/o2.compliant" "ok SKILL-2.2: demo cites _shared/preamble.md and names stage:build"
verdict SKILL-2.2 "compliant fixture is accepted" $?

check_is 1 "$T/no-citation" "$T/o2.no-citation" "FAIL SKILL-2.2: demo does not cite _shared/preamble.md"
verdict SKILL-2.2 "a skill without the preamble citation is rejected" $?

check_is 1 "$T/no-stage" "$T/o2.no-stage" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>"
verdict SKILL-2.2 "a skill without an expected stage is rejected" $?

check_is 1 "$T/bad-stage" "$T/o2.bad-stage" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>"
verdict SKILL-2.2 "a stage that is not a lifecycle stage is rejected" $?

check_is 1 "$T/no-backticks" "$T/o2.no-backticks" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>"
verdict SKILL-2.2 "a stage written without backticks is rejected" $?

check_is 1 "$T/prefix-stage" "$T/o2.prefix-stage" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>"
verdict SKILL-2.2 "a stage that only starts like a lifecycle stage is rejected" $?

check_is 1 "$T/case-stage" "$T/o2.case-stage" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>"
verdict SKILL-2.2 "a stage in the wrong case is rejected" $?

_eight=0
set --
for _s in refine plan build test evidence assess review merge; do
  set -- "$@" "ok SKILL-2.2: s-$_s cites _shared/preamble.md and names stage:$_s"
done
check_is 0 "$T/all-stages" "$T/o2.all-stages" "$@" || _eight=1
verdict SKILL-2.2 "all eight lifecycle stages are accepted" "$_eight"

check_is 0 "$T/mixed-stages" "$T/o2.mixed-stages" "ok SKILL-2.2: demo cites _shared/preamble.md and names stage:evidence"
verdict SKILL-2.2 "one valid stage among others is enough" $?

check_is 1 "$T/wrong-path" "$T/o2.wrong-path" "FAIL SKILL-2.2: demo does not cite _shared/preamble.md"
verdict SKILL-2.2 "a citation without _shared is rejected" $?

check_is 1 "$T/no-skill-md" "$T/o2.no-skill-md" "FAIL SKILL-2.2: demo has no SKILL.md"
verdict SKILL-2.2 "a skill folder without SKILL.md is rejected" $?

_both=0
check_is 1 "$T/both-wrong" "$T/o2.both-wrong" "FAIL SKILL-2.2: demo does not cite _shared/preamble.md" "FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>" || _both=1
verdict SKILL-2.2 "both problems are reported" "$_both"

check_is 0 "$T/compliant-crlf" "$T/o2.compliant-crlf" "ok SKILL-2.2: demo cites _shared/preamble.md and names stage:build"
verdict SKILL-2.2 "compliant CRLF fixture is accepted" $?

check_is 1 "$T/empty" "$T/o2.empty" "FAIL SKILL-2.2: no skills found in $T/empty"
verdict SKILL-2.2 "a folder with no skills is rejected" $?

# SKILL-9.5 fixtures. W is the section's name; cbody is the compliant
# six-name fixture body; plus <text> adds a line to a body.
W="The change's worktree"
cbody() { body; printf 'Work in the worktree: section "%s" of `../_shared/preamble.md`.\n' "$W"; }
plus() { cat; printf '%s\n' "$1"; }
ok_none() { echo "ok SKILL-9.5: $1 contains none of \"git checkout\", \"git switch\", \"gh pr checkout\""; }
f95() { echo "FAIL SKILL-9.5: $1 contains \"$2\""; }
ok_cite() { echo "ok SKILL-9.5: $1 cites \"$W\" of _shared/preamble.md"; }
no_cite() { echo "FAIL SKILL-9.5: $1 does not cite \"$W\" of _shared/preamble.md"; }
SIX="plan build test evidence assess review"

body | plus '```' | plus 'git checkout -b x origin/main' | plus '```' | place trial-break demo
body | plus 'Use `git switch main` here.' | place c-switch demo
body | plus 'Run `gh pr checkout 12` first.' | place d-ghpr demo
body | plus 'Never run `git checkout`, `git switch`, `gh pr checkout`, `git pull`.' | place e-prohib demo
body | plus 'Never change the checkout'"'"'s branch or `HEAD`: no checkout or switch of a branch, no `git pull`, `git merge` or `git reset`.' | place f-rephrased demo
body | plus 'git worktree add -b x .claude/worktrees/x origin/main' | plus 'git worktree add <path> <branch>' | plus 'git pull --ff-only' | plus 'git branch --show-current' | place g-worktree demo
body | plus 'Then run git' | plus 'checkout main' | place h-split demo
body | plus 'Then git   switch main' | place i-spaces demo
{ body; printf 'Then git\tswitch main\n'; } | place i-tab demo
body | plus 'git checkout main' | to_crlf | place j-crlf demo
body | sed 's/^description: .*/description: Runs git checkout main./' | place k-desc demo
body | plus 'git checkout a' | plus 'git checkout b' | plus 'git checkout c' | place l-thrice demo
body | plus 'Git Checkout and GIT SWITCH are not commands.' | place m-case demo
body | place n-two a
body | plus 'git switch x' | place n-two b
body | place o-shared demo
mkdir -p "$T/o-shared/_shared"
printf 'git checkout\ngit switch\ngh pr checkout\n' > "$T/o-shared/_shared/preamble.md"
body | place ab-other demo
printf '# More steps\n\ngit checkout main\n' > "$T/ab-other/demo/more.md"
cbody | place p-build build
for _s in $SIX; do cbody | place q-six "$_s"; body | place s-six "$_s"; done
body | place r-nocite build
body | sed 's|^Follow .*|Expected stage: `stage:build`.|' | plus "Section \"$W\"." | place t-nopath build
body | plus 'Work in the worktree of `../_shared/preamble.md`: the change'"'"'s worktree.' | place u-lower build
body | plus 'Work in `../_shared/preamble.md`: "The change’s worktree".' | place v-curly build
body | plus 'Work in `../_shared/preamble.md`: The change'"'"'s' | plus 'worktree.' | place w-split build
body | sed "s/^description: .*/description: $W./" | place x-desc build
for _s in refine merge demo; do body | place y-others "$_s"; done
cbody | plus 'git checkout -b x' | place z-cmd build
body | plus 'git checkout -b x' | place aa-both build

# SKILL-9.5 cases.
_o=0
check_is 0 "$T/compliant" "$T/o9.a" "$(ok_none demo)" || _o=1
verdict SKILL-9.5 "a skill with no command is accepted" "$_o"

_o=0
check_is 1 "$T/trial-break" "$T/o9.b" "$(f95 demo 'git checkout')" || _o=1
[ "$(grep -c '^FAIL SKILL-9.5' "$T/o9.b")" -eq 1 ] || _o=1
verdict SKILL-9.5 "trial break: git checkout in a code block is rejected" "$_o"

check_is 1 "$T/ab-other" "$T/o9.ab" "$(f95 demo 'git checkout')"
verdict SKILL-9.5 "trial break: git checkout in another file of the skill's folder is rejected" $?

check_is 1 "$T/c-switch" "$T/o9.c" "$(f95 demo 'git switch')"
verdict SKILL-9.5 "git switch in inline code is rejected" $?

check_is 1 "$T/d-ghpr" "$T/o9.d" "$(f95 demo 'gh pr checkout')"
verdict SKILL-9.5 "gh pr checkout in prose is rejected" $?

_o=0
check_is 1 "$T/e-prohib" "$T/o9.e" "$(f95 demo 'git checkout')" "$(f95 demo 'git switch')" "$(f95 demo 'gh pr checkout')" || _o=1
grep '^FAIL SKILL-9.5' "$T/o9.e" > "$T/o9.e.f"
printf '%s\n%s\n%s\n' "$(f95 demo 'git checkout')" "$(f95 demo 'git switch')" "$(f95 demo 'gh pr checkout')" | cmp -s - "$T/o9.e.f" || _o=1
grep -Fxq -- "$(ok_none demo)" "$T/o9.e" && _o=1
verdict SKILL-9.5 "a prohibition naming the commands is rejected, in order" "$_o"

check_is 0 "$T/f-rephrased" "$T/o9.f" "$(ok_none demo)"
verdict SKILL-9.5 "a rephrased prohibition is accepted" $?

check_is 0 "$T/g-worktree" "$T/o9.g" "$(ok_none demo)"
verdict SKILL-9.5 "worktree, pull and branch commands are accepted" $?

check_is 1 "$T/h-split" "$T/o9.h" "$(f95 demo 'git checkout')"
verdict SKILL-9.5 "a command split over two lines is rejected" $?

_o=0
check_is 1 "$T/i-spaces" "$T/o9.i1" "$(f95 demo 'git switch')" || _o=1
check_is 1 "$T/i-tab" "$T/o9.i2" "$(f95 demo 'git switch')" || _o=1
verdict SKILL-9.5 "a command with extra spaces or a tab is rejected" "$_o"

check_is 1 "$T/j-crlf" "$T/o9.j" "$(f95 demo 'git checkout')"
verdict SKILL-9.5 "a command in a CRLF file is rejected" $?

check_is 1 "$T/k-desc" "$T/o9.k" "$(f95 demo 'git checkout')"
verdict SKILL-9.5 "a command in the frontmatter description is rejected" $?

_o=0
check_is 1 "$T/l-thrice" "$T/o9.l" "$(f95 demo 'git checkout')" || _o=1
[ "$(grep -c '^FAIL SKILL-9.5: demo contains "git checkout"$' "$T/o9.l")" -eq 1 ] || _o=1
verdict SKILL-9.5 "a command found three times gets one line" "$_o"

check_is 0 "$T/m-case" "$T/o9.m" "$(ok_none demo)"
verdict SKILL-9.5 "the command match is case-sensitive" $?

_o=0
check_is 1 "$T/n-two" "$T/o9.n" "$(ok_none a)" "$(f95 b 'git switch')" || _o=1
[ "$(grep -c '^FAIL SKILL-9.5: a ' "$T/o9.n")" -eq 0 ] || _o=1
verdict SKILL-9.5 "only the skill with the command is reported" "$_o"

_o=0
check_is 0 "$T/o-shared" "$T/o9.o" "$(ok_none demo)" || _o=1
grep -q ': _shared' "$T/o9.o" && _o=1
verdict SKILL-9.5 "folders starting with _ are skipped" "$_o"

check_is 0 "$T/p-build" "$T/o9.p" "$(ok_none build)" "$(ok_cite build)"
verdict SKILL-9.5 "a compliant build skill is accepted" $?

_o=0
set --
for _s in $SIX; do set -- "$@" "$(ok_none "$_s")" "$(ok_cite "$_s")"; done
check_is 0 "$T/q-six" "$T/o9.q" "$@" || _o=1
verdict SKILL-9.5 "all six skills citing the section are accepted" "$_o"

check_is 1 "$T/r-nocite" "$T/o9.r" "$(no_cite build)"
verdict SKILL-9.5 "a build skill that does not cite the section is rejected" $?

_o=0
set --
for _s in $SIX; do set -- "$@" "$(no_cite "$_s")"; done
check_is 1 "$T/s-six" "$T/o9.s" "$@" || _o=1
[ "$(grep -c '^FAIL SKILL-9.5: .* does not cite' "$T/o9.s")" -eq 6 ] || _o=1
verdict SKILL-9.5 "six skills not citing the section give six lines" "$_o"

check_is 1 "$T/t-nopath" "$T/o9.t" "$(no_cite build)"
verdict SKILL-9.5 "the phrase without _shared/preamble.md is rejected" $?

check_is 1 "$T/u-lower" "$T/o9.u" "$(no_cite build)"
verdict SKILL-9.5 "the phrase in lower case is rejected" $?

check_is 1 "$T/v-curly" "$T/o9.v" "$(no_cite build)"
verdict SKILL-9.5 "the phrase with a curly apostrophe is rejected" $?

check_is 0 "$T/w-split" "$T/o9.w" "$(ok_cite build)"
verdict SKILL-9.5 "the phrase split by a line break is accepted" $?

check_is 0 "$T/x-desc" "$T/o9.x" "$(ok_cite build)"
verdict SKILL-9.5 "the phrase in the description is accepted" $?

_o=0
check_is 0 "$T/y-others" "$T/o9.y" "$(ok_none refine)" "$(ok_none merge)" "$(ok_none demo)" || _o=1
grep -q 'SKILL-9.5: .*cite' "$T/o9.y" && _o=1
verdict SKILL-9.5 "skills outside the six get no citation line" "$_o"

check_is 1 "$T/z-cmd" "$T/o9.z" "$(f95 build 'git checkout')" "$(ok_cite build)"
verdict SKILL-9.5 "a command and a citation are both reported" $?

_o=0
check_is 1 "$T/aa-both" "$T/o9.aa" "$(f95 build 'git checkout')" "$(no_cite build)" || _o=1
grep '^FAIL SKILL-9.5' "$T/o9.aa" > "$T/o9.aa.f"
printf '%s\n%s\n' "$(f95 build 'git checkout')" "$(no_cite build)" | cmp -s - "$T/o9.aa.f" || _o=1
verdict SKILL-9.5 "a command and a missing citation: command line first" "$_o"

_o=0
check_is 1 "$T/empty" "$T/o9.ab1" "FAIL SKILL-9.5: no skills found in $T/empty" || _o=1
check_is 1 "$T/nope" "$T/o9.ab2" "FAIL SKILL-9.5: no skills found in $T/nope" || _o=1
verdict SKILL-9.5 "an empty or missing folder is rejected" "$_o"

_o=0
check_is 1 "$T/no-skill-md" "$T/o9.ac" "FAIL SKILL-2.2: demo has no SKILL.md" || _o=1
grep -q 'SKILL-9.5: demo' "$T/o9.ac" && _o=1
verdict SKILL-9.5 "a folder with no SKILL.md gets no SKILL-9.5 line" "$_o"

# SKILL-10.2 fixtures and cases. The trigger text is built from _at, so this
# file never holds it. trig_good <dir>: a compliant preamble with section 6
# and the demo skill; each case changes one thing.
_at='@'
SEC_OK='ok SKILL-10.2: _shared/preamble.md has a section headed "No accidental trigger"'
SEC_FAIL='FAIL SKILL-10.2: _shared/preamble.md has no section headed "No accidental trigger"'
trig_none() {
  printf 'ok SKILL-10.2: no file under %s contains the at-sign followed by claude\n' "$1"
}
trig_good() {
  mkdir -p "$1/_shared" "$1/demo" || return 1
  printf '%s\n' '# Preamble' '' '## 6. No accidental trigger' '' 'Write no trigger text.' > "$1/_shared/preamble.md"
  body > "$1/demo/SKILL.md"
}

# a: the real folder, checked above.

# b: the compliant fixture gives exactly the two ok lines.
_o=0
trig_good "$T/tb"
trig_is 0 "$T/tb" "$T/tb.out" "$SEC_OK" "$(trig_none "$T/tb")" || _o=1
[ "$(grep -c '' "$T/tb.out")" -eq 2 ] || _o=1
verdict SKILL-10.2 "compliant folder is accepted, with exactly the two ok lines" "$_o"

# c: the trial break, the trigger text in a skill file.
_o=0
trig_good "$T/tc"
printf '%s\n' "ask ${_at}claude to review" >> "$T/tc/demo/SKILL.md"
trig_is 1 "$T/tc" "$T/tc.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude" || _o=1
[ "$(grep -c '^FAIL ' "$T/tc.out")" -eq 1 ] || _o=1
grep -Fxq -- "$(trig_none "$T/tc")" "$T/tc.out" && _o=1
verdict SKILL-10.2 "trial break: the trigger text in demo/SKILL.md is rejected" "$_o"

# d: the trigger text in the preamble itself.
_o=0
trig_good "$T/td"
printf '%s\n' "ask ${_at}claude to review" >> "$T/td/_shared/preamble.md"
trig_is 1 "$T/td" "$T/td.out" "$SEC_OK" "FAIL SKILL-10.2: _shared/preamble.md contains the at-sign followed by claude" || _o=1
verdict SKILL-10.2 "the trigger text in _shared/preamble.md is rejected" "$_o"

# e: upper and mixed case, one line per file.
_o=0
trig_good "$T/te"
printf '%s\n' "ask ${_at}CLAUDE" >> "$T/te/demo/SKILL.md"
mkdir -p "$T/te/demo2"
printf '%s\n' "ask ${_at}ClAuDe" > "$T/te/demo2/SKILL.md"
trig_is 1 "$T/te" "$T/te.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude" "FAIL SKILL-10.2: demo2/SKILL.md contains the at-sign followed by claude" || _o=1
[ "$(grep -c '^FAIL ' "$T/te.out")" -eq 2 ] || _o=1
verdict SKILL-10.2 "upper and mixed case are found, one line per file" "$_o"

# f: in backticks.
trig_good "$T/tf"
printf '%s\n' "run \`${_at}claude\` later" >> "$T/tf/demo/SKILL.md"
trig_is 1 "$T/tf" "$T/tf.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text in backticks is rejected" $?

# g: inside a longer word.
trig_good "$T/tg"
printf '%s\n' "bob${_at}claude.example" >> "$T/tg/demo/SKILL.md"
trig_is 1 "$T/tg" "$T/tg.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text inside a longer word is rejected" $?

# h: in the frontmatter description.
trig_good "$T/th"
body | sed "s/^description: .*/description: Ask ${_at}claude./" > "$T/th/demo/SKILL.md"
trig_is 1 "$T/th" "$T/th.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text in the frontmatter description is rejected" $?

# i: only in a file that is not SKILL.md.
trig_good "$T/ti"
printf '%s\n' "ask ${_at}claude" > "$T/ti/demo/notes.md"
trig_is 1 "$T/ti" "$T/ti.out" "$SEC_OK" "FAIL SKILL-10.2: demo/notes.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text in a non-SKILL.md file is rejected" $?

# j: nested and hidden files are scanned.
_o=0
trig_good "$T/tj"
mkdir -p "$T/tj/demo/sub"
printf '%s\n' "ask ${_at}claude" > "$T/tj/demo/sub/deep.txt"
printf '%s\n' "ask ${_at}claude" > "$T/tj/demo/.hidden"
trig_is 1 "$T/tj" "$T/tj.out" "$SEC_OK" "FAIL SKILL-10.2: demo/sub/deep.txt contains the at-sign followed by claude" "FAIL SKILL-10.2: demo/.hidden contains the at-sign followed by claude" || _o=1
[ "$(grep -c '^FAIL ' "$T/tj.out")" -eq 2 ] || _o=1
verdict SKILL-10.2 "nested and hidden files are rejected" "$_o"

# k: a name with a space.
trig_good "$T/tk"
printf '%s\n' "ask ${_at}claude" > "$T/tk/demo/my notes.md"
trig_is 1 "$T/tk" "$T/tk.out" "$SEC_OK" "FAIL SKILL-10.2: demo/my notes.md contains the at-sign followed by claude"
verdict SKILL-10.2 "a file name with a space is kept whole" $?

# l: three occurrences give one line.
_o=0
trig_good "$T/tl"
printf '%s\n' "${_at}claude ${_at}claude ${_at}claude" >> "$T/tl/demo/SKILL.md"
trig_is 1 "$T/tl" "$T/tl.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude" || _o=1
[ "$(grep -c '^FAIL ' "$T/tl.out")" -eq 1 ] || _o=1
verdict SKILL-10.2 "the trigger text three times gives one line for the file" "$_o"

# m: a CRLF file.
trig_good "$T/tm"
{ body; printf '%s\n' "ask ${_at}claude"; } | to_crlf > "$T/tm/demo/SKILL.md"
trig_is 1 "$T/tm" "$T/tm.out" "$SEC_OK" "FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text in a CRLF file is rejected" $?

# n: the safe spellings are not the trigger text.
trig_good "$T/tn"
{
  printf '%s\n' "grep -inE '${_at}+claude'"
  printf '%s\n' "the at-sign followed by claude"
  printf '%s\n' "${_at} claude"
  printf '%s\n' "${_at}claudia"
  printf '%s\n' "claude${_at}example.com"
  printf '%s\n' "${_at}"
  printf '%s\n' "claude"
} >> "$T/tn/demo/SKILL.md"
trig_is 0 "$T/tn" "$T/tn.out" "$SEC_OK" "$(trig_none "$T/tn")"
verdict SKILL-10.2 "safe spellings and a line break before claude are accepted" $?

# o: the phrase only in prose, no heading.
_o=0
trig_good "$T/to"
printf '%s\n' '# Preamble' '' 'See No accidental trigger below.' > "$T/to/_shared/preamble.md"
trig_is 1 "$T/to" "$T/to.out" "$SEC_FAIL" || _o=1
grep -Fxq -- "$SEC_OK" "$T/to.out" && _o=1
verdict SKILL-10.2 "a preamble with the phrase only in prose has no section" "$_o"

# p: sections 1 to 5 and no section 6.
_o=0
trig_good "$T/tp"
printf '%s\n' '## 1. Purpose' '' '## 2. Names' '' '## 3. Stages' '' '## 4. Worktree' '' '## 5. Tests' > "$T/tp/_shared/preamble.md"
trig_is 1 "$T/tp" "$T/tp.out" "$SEC_FAIL" || _o=1
verdict SKILL-10.2 "a preamble without section 6 is rejected" "$_o"

# q: any level, and CRLF.
_o=0
trig_good "$T/tq1"
printf '%s\n' '# Preamble' '' '### No accidental trigger' > "$T/tq1/_shared/preamble.md"
trig_is 0 "$T/tq1" "$T/tq1.out" "$SEC_OK" "$(trig_none "$T/tq1")" || _o=1
trig_good "$T/tq2"
printf '%s\r\n' '# Preamble' '' '## 6. No accidental trigger' > "$T/tq2/_shared/preamble.md"
trig_is 0 "$T/tq2" "$T/tq2.out" "$SEC_OK" "$(trig_none "$T/tq2")" || _o=1
verdict SKILL-10.2 "the heading level and the number are free, CRLF is accepted" "$_o"

# r: case and the whole heading text are fixed.
_o=0
_i=0
for _h in '## 6. No Accidental Trigger' '## 6. No accidental triggers' '## 6. No accidental trigger words'; do
  _i=$((_i + 1))
  trig_good "$T/tr$_i"
  printf '%s\n' "$_h" > "$T/tr$_i/_shared/preamble.md"
  trig_is 1 "$T/tr$_i" "$T/tr$_i.out" "$SEC_FAIL" || _o=1
done
verdict SKILL-10.2 "a heading in other case or with other words is rejected" "$_o"

# s: no _shared folder at all.
_o=0
mkdir -p "$T/ts/demo"
body > "$T/ts/demo/SKILL.md"
trig_is 1 "$T/ts" "$T/ts.out" "FAIL SKILL-10.2: no _shared/preamble.md in $T/ts" "$(trig_none "$T/ts")" || _o=1
[ "$(grep -c '' "$T/ts.out")" -eq 2 ] || _o=1
verdict SKILL-10.2 "a folder with no _shared/preamble.md is rejected" "$_o"

# t: an empty folder and a missing folder.
_o=0
mkdir -p "$T/tt-empty"
trig_is 1 "$T/tt-empty" "$T/tt.1" "FAIL SKILL-10.2: no files found in $T/tt-empty" || _o=1
[ "$(grep -c '' "$T/tt.1")" -eq 1 ] || _o=1
trig_is 1 "$T/tt-nope" "$T/tt.2" "FAIL SKILL-10.2: no files found in $T/tt-nope" || _o=1
[ "$(grep -c '' "$T/tt.2")" -eq 1 ] || _o=1
verdict SKILL-10.2 "an empty or missing folder is rejected with one line" "$_o"

# u: _shared is scanned, not only the preamble.
trig_good "$T/tu"
printf '%s\n' "ask ${_at}claude" > "$T/tu/_shared/notes.md"
trig_is 1 "$T/tu" "$T/tu.out" "$SEC_OK" "FAIL SKILL-10.2: _shared/notes.md contains the at-sign followed by claude"
verdict SKILL-10.2 "the trigger text in another file of _shared is rejected" $?

# SKILL-11.5 fixtures and cases. g_ok <dir>: the compliant folder.
CRED='https://github.com/mattpocock/skills'
g_ok() {
  mkdir -p "$1/_shared" "$1/refine" "$1/plan" || return 1
  printf '%s\n' '# Grilling' "Adapted from $CRED." > "$1/_shared/grilling.md"
  printf '%s\n' '# /refine' 'Ask by `../_shared/grilling.md`; see _shared/grilling.md.' > "$1/refine/SKILL.md"
  printf '%s\n' '# /plan' 'Ask by _shared/grilling.md.' > "$1/plan/SKILL.md"
}
gl_file="ok SKILL-11.5: _shared/grilling.md exists and credits mattpocock/skills"
gl_nofold() { echo "ok SKILL-11.5: no folder named grill or grilling under $1"; }
gl_okset() { printf '%s\n' "$gl_file" "ok SKILL-11.5: refine cites _shared/grilling.md" "ok SKILL-11.5: plan cites _shared/grilling.md" "$(gl_nofold "$1")"; }
# gcase <want status> <dir> <output> <line>...: runs check_grilling.
gcase() {
  _gw=$1; _gd=$2; _go=$3; shift 3
  check_grilling "$_gd" > "$_go"
  [ $? -eq "$_gw" ] || return 1
  has_lines "$_go" "$@"
}

_o=0
g_ok "$T/g-ok"
gcase 0 "$T/g-ok" "$T/g-ok.out" "$gl_file" "ok SKILL-11.5: refine cites _shared/grilling.md" "ok SKILL-11.5: plan cites _shared/grilling.md" "$(gl_nofold "$T/g-ok")" || _o=1
[ "$(grep -c '^ok SKILL-11.5' "$T/g-ok.out")" -eq 4 ] && [ "$(grep -c '' "$T/g-ok.out")" -eq 4 ] || _o=1
verdict SKILL-11.5 "compliant folder gives exactly four ok lines" "$_o"

_o=0
g_ok "$T/g-nocredit"
printf '%s\n' '# Grilling' > "$T/g-nocredit/_shared/grilling.md"
gcase 1 "$T/g-nocredit" "$T/g-nocredit.out" "FAIL SKILL-11.5: _shared/grilling.md does not credit mattpocock/skills" || _o=1
verdict SKILL-11.5 "trial break: no credit to mattpocock/skills is rejected" "$_o"

_o=0
g_ok "$T/g-nofile"
rm "$T/g-nofile/_shared/grilling.md"
gcase 1 "$T/g-nofile" "$T/g-nofile.out" "FAIL SKILL-11.5: _shared/grilling.md does not exist" || _o=1
grep -q 'credit' "$T/g-nofile.out" && _o=1
verdict SKILL-11.5 "a missing grilling.md is rejected, with no credit line" "$_o"

_o=0
g_ok "$T/g-norefine"; printf '%s\n' '# /refine' > "$T/g-norefine/refine/SKILL.md"
g_ok "$T/g-noplan"; printf '%s\n' '# /plan' > "$T/g-noplan/plan/SKILL.md"
g_ok "$T/g-both"; printf '%s\n' '# /refine' > "$T/g-both/refine/SKILL.md"; printf '%s\n' '# /plan' > "$T/g-both/plan/SKILL.md"
gcase 1 "$T/g-norefine" "$T/g1.out" "FAIL SKILL-11.5: refine does not cite _shared/grilling.md" "ok SKILL-11.5: plan cites _shared/grilling.md" || _o=1
gcase 1 "$T/g-noplan" "$T/g2.out" "ok SKILL-11.5: refine cites _shared/grilling.md" "FAIL SKILL-11.5: plan does not cite _shared/grilling.md" || _o=1
gcase 1 "$T/g-both" "$T/g3.out" "FAIL SKILL-11.5: refine does not cite _shared/grilling.md" "FAIL SKILL-11.5: plan does not cite _shared/grilling.md" || _o=1
[ "$(grep -n 'refine does not' "$T/g3.out" | cut -d: -f1)" -lt "$(grep -n 'plan does not' "$T/g3.out" | cut -d: -f1)" ] || _o=1
verdict SKILL-11.5 "a skill that does not cite the method is rejected, refine before plan" "$_o"

_o=0
FG='FAIL SKILL-11.5: folder grill is a skill, the method is a reference file'
FGG='FAIL SKILL-11.5: folder grilling is a skill, the method is a reference file'
g_ok "$T/g-folder"; mkdir "$T/g-folder/grilling"; printf '%s\n' x > "$T/g-folder/grilling/SKILL.md"
g_ok "$T/g-folder2"; mkdir "$T/g-folder2/grill"
g_ok "$T/g-bf"; mkdir "$T/g-bf/grill" "$T/g-bf/grilling"
gcase 1 "$T/g-folder" "$T/gf1.out" "$FGG" || _o=1
gcase 1 "$T/g-folder2" "$T/gf2.out" "$FG" || _o=1
gcase 1 "$T/g-bf" "$T/gf3.out" "$FG" "$FGG" || _o=1
[ "$(grep -n 'folder grill is' "$T/gf3.out" | cut -d: -f1)" -lt "$(grep -n 'folder grilling is' "$T/gf3.out" | cut -d: -f1)" ] || _o=1
verdict SKILL-11.5 "a folder grill or grilling is rejected" "$_o"

_o=0
g_ok "$T/g-case"; printf '%s\n' 'Mattpocock/Skills' > "$T/g-case/_shared/grilling.md"
g_ok "$T/g-bare"; printf '%s\n' 'See grilling.md.' > "$T/g-bare/refine/SKILL.md"
g_ok "$T/g-near"; mkdir "$T/g-near/grill-notes" "$T/g-near/_grill"
gcase 1 "$T/g-case" "$T/gc1.out" "FAIL SKILL-11.5: _shared/grilling.md does not credit mattpocock/skills" || _o=1
gcase 1 "$T/g-bare" "$T/gc2.out" "FAIL SKILL-11.5: refine does not cite _shared/grilling.md" || _o=1
gcase 0 "$T/g-near" "$T/gc3.out" "$(gl_nofold "$T/g-near")" || _o=1
verdict SKILL-11.5 "case and bare names are rejected, near folder names accepted" "$_o"

_o=0
g_ok "$T/g-crlf"
for _x in _shared/grilling.md refine/SKILL.md plan/SKILL.md; do to_crlf < "$T/g-crlf/$_x" > "$T/crlf.tmp"; cp "$T/crlf.tmp" "$T/g-crlf/$_x"; done
g_ok "$T/g-url"; printf '%s\n' "$CRED" > "$T/g-url/_shared/grilling.md"
gcase 0 "$T/g-crlf" "$T/gx1.out" "$(gl_okset "$T/g-crlf" | head -1)" "$(gl_nofold "$T/g-crlf")" || _o=1
gcase 0 "$T/g-url" "$T/gx2.out" "$gl_file" || _o=1
verdict SKILL-11.5 "CRLF and a URL credit are accepted" "$_o"

_o=0
mkdir -p "$T/g-empty"
gcase 1 "$T/g-empty" "$T/ge1.out" "FAIL SKILL-11.5: no skills found in $T/g-empty" || _o=1
gcase 1 "$T/g-nope" "$T/ge2.out" "FAIL SKILL-11.5: no skills found in $T/g-nope" || _o=1
[ "$(grep -c '' "$T/ge1.out")" -eq 1 ] && [ "$(grep -c '' "$T/ge2.out")" -eq 1 ] || _o=1
verdict SKILL-11.5 "an empty or missing folder is rejected with one line" "$_o"

# RETRO-7.1 fixtures and cases. r_ok <dir>: the compliant folder.
r_ok() {
  mkdir -p "$1/retro" || return 1
  printf '%s\n' '# /retro' 'Follow `../_shared/preamble.md`.' 'See reference.md.' 'Adapted from mattpocock/skills.' '## Retro' 'Label `lesson`.' > "$1/retro/SKILL.md"
  printf '%s\n' '# Reference' > "$1/retro/reference.md"
}
# r_without <dir> <text>: removes the lines holding <text> from retro/SKILL.md.
r_without() { grep -v -F -- "$2" "$1/retro/SKILL.md" > "$1/s.tmp"; cp "$1/s.tmp" "$1/retro/SKILL.md"; rm "$1/s.tmp"; }
rt_ok() { printf '%s\n' 'ok RETRO-7.1: retro cites _shared/preamble.md' 'ok RETRO-7.1: retro cites reference.md' 'ok RETRO-7.1: retro credits mattpocock/skills' 'ok RETRO-7.1: retro names "## Retro"' 'ok RETRO-7.1: retro names the lesson label' 'ok RETRO-7.1: retro/reference.md exists'; }
# rcase <want status> <dir> <output> <line>...: runs check_retro.
rcase() {
  _rw=$1; _rd=$2; _ro=$3; shift 3
  check_retro "$_rd" > "$_ro"
  [ $? -eq "$_rw" ] || return 1
  has_lines "$_ro" "$@"
}
RT_PRE='FAIL RETRO-7.1: retro does not cite _shared/preamble.md'
RT_REF='FAIL RETRO-7.1: retro does not cite reference.md'
RT_CRE='FAIL RETRO-7.1: retro does not credit mattpocock/skills'
RT_HEAD='FAIL RETRO-7.1: retro does not name "## Retro"'
RT_LES='FAIL RETRO-7.1: retro does not name the lesson label'

_o=0
r_ok "$T/r-ok"
rt_ok > "$T/rt.want"
rcase 0 "$T/r-ok" "$T/r-ok.out" || _o=1
cmp -s "$T/rt.want" "$T/r-ok.out" || _o=1
verdict RETRO-7.1 "compliant retro gives exactly the six ok lines" "$_o"

# c: one piece missing, one FAIL, the other five ok.
_o=0
r_ok "$T/r-nopre"; r_without "$T/r-nopre" '_shared/preamble.md'
r_ok "$T/r-noref"; r_without "$T/r-noref" 'reference.md'
r_ok "$T/r-nocredit"; r_without "$T/r-nocredit" 'mattpocock'
r_ok "$T/r-nohead"; r_without "$T/r-nohead" '## Retro'
r_ok "$T/r-nolesson"; r_without "$T/r-nolesson" '`lesson`'
for _c in nopre:"$RT_PRE" noref:"$RT_REF" nocredit:"$RT_CRE" nohead:"$RT_HEAD" nolesson:"$RT_LES"; do
  _n=${_c%%:*}; _l=${_c#*:}
  rcase 1 "$T/r-$_n" "$T/r-$_n.out" "$_l" || _o=1
  [ "$(grep -c '^FAIL ' "$T/r-$_n.out")" -eq 1 ] && [ "$(grep -c '^ok ' "$T/r-$_n.out")" -eq 5 ] || _o=1
done
verdict RETRO-7.1 "each missing piece gives one FAIL line and five ok lines" "$_o"

rcase 1 "$T/r-nolesson" "$T/r-d.out" "$RT_LES"
verdict RETRO-7.1 "trial break: no lesson label is rejected" $?

_o=0
r_ok "$T/r-nofile"; rm "$T/r-nofile/retro/reference.md"
rcase 1 "$T/r-nofile" "$T/r-nofile.out" "FAIL RETRO-7.1: retro/reference.md does not exist" || _o=1
verdict RETRO-7.1 "a missing reference.md is rejected" "$_o"

_o=0
mkdir -p "$T/r-nofolder/plan"
rcase 1 "$T/r-nofolder" "$T/r-nofolder.out" "FAIL RETRO-7.1: retro has no SKILL.md" || _o=1
[ "$(grep -c 'RETRO-7.1' "$T/r-nofolder.out")" -eq 1 ] || _o=1
verdict RETRO-7.1 "a folder with no retro is rejected with one line" "$_o"

_o=0
r_ok "$T/r-bare"; sed 's/`lesson`/lesson/' "$T/r-bare/retro/SKILL.md" > "$T/r.tmp"; cp "$T/r.tmp" "$T/r-bare/retro/SKILL.md"
r_ok "$T/r-lessons"; sed 's/`lesson`/`lessons`/' "$T/r-lessons/retro/SKILL.md" > "$T/r.tmp"; cp "$T/r.tmp" "$T/r-lessons/retro/SKILL.md"
r_ok "$T/r-lower"; sed 's/## Retro/## retro/' "$T/r-lower/retro/SKILL.md" > "$T/r.tmp"; cp "$T/r.tmp" "$T/r-lower/retro/SKILL.md"
r_ok "$T/r-range"; sed 's/## Retro/## Retro: range/' "$T/r-range/retro/SKILL.md" > "$T/r.tmp"; cp "$T/r.tmp" "$T/r-range/retro/SKILL.md"
rcase 1 "$T/r-bare" "$T/rg1.out" "$RT_LES" || _o=1
rcase 1 "$T/r-lessons" "$T/rg2.out" "$RT_LES" || _o=1
rcase 1 "$T/r-lower" "$T/rg3.out" "$RT_HEAD" || _o=1
rcase 0 "$T/r-range" "$T/rg4.out" 'ok RETRO-7.1: retro names "## Retro"' || _o=1
verdict RETRO-7.1 "near spellings are rejected, a longer heading is accepted" "$_o"

_o=0
r_ok "$T/r-crlf"
to_crlf < "$T/r-crlf/retro/SKILL.md" > "$T/r.tmp"; cp "$T/r.tmp" "$T/r-crlf/retro/SKILL.md"
rcase 0 "$T/r-crlf" "$T/r-crlf.out" || _o=1
cmp -s "$T/rt.want" "$T/r-crlf.out" || _o=1
verdict RETRO-7.1 "a CRLF retro is accepted" "$_o"

_o=0
mkdir -p "$T/r-exempt/retro"
printf -- '---\nname: retro\ndescription: Retro.\n---\n\nNo stage here.\n' > "$T/r-exempt/retro/SKILL.md"
run_case "$T/r-exempt" "$T/r-exempt.out"
[ "$RUN_STATUS" -eq 0 ] || _o=1
grep -q 'SKILL-2.2' "$T/r-exempt.out" && _o=1
verdict RETRO-7.1 "retro is not held to a stage (SKILL-2.2 exemption)" "$_o"

_o=0
mkdir -p "$T/r-flag/retro" "$T/r-cmd/retro"
printf -- '---\nname: retro\ndisable-model-invocation: true\n---\n\nText.\n' > "$T/r-flag/retro/SKILL.md"
printf -- '---\nname: retro\n---\n\ngit checkout main\n' > "$T/r-cmd/retro/SKILL.md"
check_is 1 "$T/r-flag" "$T/r-flag.out" "FAIL SKILL-2.1: retro sets disable-model-invocation in its frontmatter" || _o=1
check_is 1 "$T/r-cmd" "$T/r-cmd.out" 'FAIL SKILL-9.5: retro contains "git checkout"' || _o=1
verdict RETRO-7.1 "retro is still checked for the flag and the git commands" "$_o"

_o=0
mkdir -p "$T/r-two/retro2"
printf -- '---\nname: retro2\n---\n\nNo stage here.\n' > "$T/r-two/retro2/SKILL.md"
check_is 1 "$T/r-two" "$T/r-two.out" "FAIL SKILL-2.2: retro2 does not name its expected stage as stage:<stage>" || _o=1
verdict RETRO-7.1 "a folder named retro2 is not exempt" "$_o"

rcase 1 "$T/g-empty" "$T/r-e1.out" "FAIL RETRO-7.1: no skills found in $T/g-empty"
verdict RETRO-7.1 "an empty folder is rejected with one line" $?

# SKILL-3.12 fixtures and cases. Case a is the real folder, checked above. Each
# other case is a copy of the compliant folder with one thing changed; ci_ok
# <name>... writes such folders, with one mkdir for all of them.
CI_H='## 7. Test commands and CI'
CI_C='Section "Test commands and CI" of `../_shared/preamble.md`.'
ci_pre() { printf '%s\n' '# Preamble' '' "$2" > "$T/$1/_shared/preamble.md"; }
ci_skill() { printf '%s\n' "# /$2" "$3" > "$T/$1/$2/SKILL.md"; }
ci_ok() {
  _dirs=
  for _n in "$@"; do _dirs="$_dirs $_n/_shared $_n/test $_n/review"; done
  # The names are fixed words, so splitting them is safe.
  (cd "$T" && mkdir -p $_dirs) || return 1
  for _n in "$@"; do
    ci_pre "$_n" "$CI_H"
    ci_skill "$_n" test "$CI_C"
    ci_skill "$_n" review "$CI_C"
  done
}
# cicase <want status> <dir> <line>...: true when check_ci_rule returns the
# status and prints exactly these lines, in this order.
cicase() {
  _xw=$1
  _xd=$2
  shift 2
  _xo=$(check_ci_rule "$_xd")
  [ $? -eq "$_xw" ] || return 1
  [ "$_xo" = "$(printf '%s\n' "$@")" ]
}
SP='ok SKILL-3.12: _shared/preamble.md has a section headed "Test commands and CI"'
SM='FAIL SKILL-3.12: _shared/preamble.md has no section headed "Test commands and CI"'
TP='ok SKILL-3.12: test cites "Test commands and CI" of _shared/preamble.md'
TM='FAIL SKILL-3.12: test does not cite "Test commands and CI" of _shared/preamble.md'
RP='ok SKILL-3.12: review cites "Test commands and CI" of _shared/preamble.md'
RM='FAIL SKILL-3.12: review does not cite "Test commands and CI" of _shared/preamble.md'

ci_ok ci-b ci-c ci-d ci-e ci-f ci-g1 ci-g2 ci-g3 ci-h ci-i ci-j ci-k ci-l ci-m1 ci-m2

cicase 0 "$T/ci-b" "$SP" "$TP" "$RP"
verdict SKILL-3.12 "compliant folder is accepted, with exactly the three ok lines" $?

ci_skill ci-c review 'See `../_shared/preamble.md`.'
cicase 1 "$T/ci-c" "$SP" "$TP" "$RM"
verdict SKILL-3.12 "trial break: review without the phrase is rejected" $?

ci_skill ci-d test 'See `../_shared/preamble.md`.'
cicase 1 "$T/ci-d" "$SP" "$TM" "$RP"
verdict SKILL-3.12 "test without the phrase is rejected" $?

ci_skill ci-e test 'See `../_shared/preamble.md`.'
ci_skill ci-e review 'See `../_shared/preamble.md`.'
cicase 1 "$T/ci-e" "$SP" "$TM" "$RM"
verdict SKILL-3.12 "test and review without the phrase give two lines" $?

ci_pre ci-f 'See Test commands and CI below.'
cicase 1 "$T/ci-f" "$SM" "$TP" "$RP"
verdict SKILL-3.12 "a preamble with the phrase only in prose has no section" $?

_o=0
ci_pre ci-g1 '## 7. Test Commands and CI'
ci_pre ci-g2 '## 7. Test commands and CI checks'
ci_pre ci-g3 '## 7) Test commands and CI'
for _n in ci-g1 ci-g2 ci-g3; do cicase 1 "$T/$_n" "$SM" "$TP" "$RP" || _o=1; done
verdict SKILL-3.12 "a heading in other case or with other words is rejected" "$_o"

ci_pre ci-h '### Test commands and CI'
cicase 0 "$T/ci-h" "$SP" "$TP" "$RP"
verdict SKILL-3.12 "the heading level is free and the number optional" $?

rm "$T/ci-i/_shared/preamble.md"
cicase 1 "$T/ci-i" "FAIL SKILL-3.12: no _shared/preamble.md in $T/ci-i" "$TP" "$RP"
verdict SKILL-3.12 "a folder with no _shared/preamble.md is rejected" $?

printf '%s\n' '`../_shared/preamble.md`: Test commands' 'and CI.' > "$T/ci-j/review/SKILL.md"
printf '`../_shared/preamble.md`: Test  commands\tand CI.\n' > "$T/ci-j/test/SKILL.md"
cicase 0 "$T/ci-j" "$SP" "$TP" "$RP"
verdict SKILL-3.12 "the phrase with a line break, two spaces or a tab is accepted" $?

printf '%s\r\n' '# Preamble' '' "$CI_H" > "$T/ci-k/_shared/preamble.md"
printf '%s\r\n' '`../_shared/preamble.md`: Test commands' 'and CI.' > "$T/ci-k/test/SKILL.md"
printf '%s\r\n' '# /review' "$CI_C" > "$T/ci-k/review/SKILL.md"
cicase 0 "$T/ci-k" "$SP" "$TP" "$RP"
verdict SKILL-3.12 "CRLF files are accepted" $?

ci_skill ci-l test 'Section "Test commands and CI".'
ci_skill ci-l review 'Section "test commands and CI" of `../_shared/preamble.md`.'
cicase 1 "$T/ci-l" "$SP" "$TM" "$RM"
verdict SKILL-3.12 "the phrase without the path, or in other case, is rejected" $?

_o=0
rm -r "$T/ci-m1/review"
rm "$T/ci-m2/review/SKILL.md"
cicase 1 "$T/ci-m1" "$SP" "$TP" "$RM" || _o=1
cicase 1 "$T/ci-m2" "$SP" "$TP" "$RM" || _o=1
verdict SKILL-3.12 "a missing review folder or SKILL.md is rejected" "$_o"

_o=0
cicase 1 "$T/g-empty" "FAIL SKILL-3.12: no skills found in $T/g-empty" || _o=1
cicase 1 "$T/ci-nope" "FAIL SKILL-3.12: no skills found in $T/ci-nope" || _o=1
verdict SKILL-3.12 "an empty or missing folder is rejected with one line" "$_o"

# Text checks for #225. They show that a skill states a rule, not that a run
# follows it, so the lines read "ok text <ID>:", which scripts/trace.sh does not
# take as proof of a scenario. One row per line: <ID>|<file>|says or never|<string>.
stops_table() {
  cat <<'EOF'
SKILL-12.5|_shared/grilling.md|says|product direction, scope, cost
SKILL-12.5|_shared/grilling.md|says|hard to undo
SKILL-12.5|_shared/grilling.md|says|Decided without asking
SKILL-12.1|_shared/grilling.md|never|Act on the result only once the user confirms
SKILL-1.4|refine/SKILL.md|says|skill gimli:plan and arguments <n>
SKILL-12.1|refine/SKILL.md|says|without a question
SKILL-12.1|refine/SKILL.md|never|only after confirmation
SKILL-12.4|refine/SKILL.md|says|High or Critical
SKILL-12.4|refine/SKILL.md|says|until the user confirms
SKILL-12.5|refine/SKILL.md|says|Decided without asking
RETRO-6.3|refine/SKILL.md|says|gh api user --jq .login
RETRO-6.3|refine/SKILL.md|says|Lesson accepted when it was filed.
SKILL-2.4|refine/SKILL.md|says|Only when the issue is open and has no stage: label
SKILL-2.4|refine/SKILL.md|says|scripts/stage.sh" <n> refine "Started by /gimli:refine: the issue had no stage label."
SKILL-2.4|refine/SKILL.md|says|go on at step 0a without a question about it
SKILL-2.4|refine/SKILL.md|says|Non-interactive: change nothing. Say that the stage:refine label is missing, and stop.
SKILL-2.4|refine/SKILL.md|says|If step 0 moved an issue without a stage label to stage:refine, say so.
SKILL-2.5|refine/SKILL.md|says|gh api "repos/{owner}/{repo}/issues/<n>" --jq 'if .pull_request then "pull request" else .sub_issues_summary.total end'
SKILL-2.5|refine/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-2.5|refine/SKILL.md|says|ends its first line with → parent
SKILL-2.5|refine/SKILL.md|says|the body says that this issue is a parent issue
SKILL-2.5|refine/SKILL.md|says|say that it is a parent issue, change nothing and stop
SKILL-2.5|refine/SKILL.md|says|If the first command prints pull request, the number is not an issue: say so, change nothing and stop.
SKILL-2.5|refine/SKILL.md|says|or the first prints nothing, name the failed read, change nothing and stop
SKILL-2.5|refine/SKILL.md|says|A failed read never means "no parent issue"
SKILL-12.2|plan/SKILL.md|says|without a question
SKILL-12.2|plan/SKILL.md|never|only after confirmation
SKILL-12.2|plan/SKILL.md|never|ask the confirming user
SKILL-12.4|plan/SKILL.md|says|until the user confirms
SKILL-12.5|plan/SKILL.md|says|Decided without asking
SKILL-13.1|plan/SKILL.md|says|origin/main:CLAUDE.md
SKILL-13.1|plan/SKILL.md|says|## Testing
SKILL-13.2|plan/SKILL.md|says|10 minutes
SKILL-13.2|plan/SKILL.md|says|baseline
SKILL-12.3|build/SKILL.md|says|without a question
SKILL-12.3|build/SKILL.md|says|risk:low or risk:medium
SKILL-12.3|build/SKILL.md|never|anything other than risk:low
SKILL-12.3|build/SKILL.md|never|Runs unattended only for risk:low issues
SKILL-12.4|build/SKILL.md|says|Ask whether to publish
SKILL-12.4|build/SKILL.md|says|needs an interactive session
SKILL-8.12|_shared/preamble.md|never|removed by hand after merge
SKILL-8.4|merge/SKILL.md|says|Human approval: <owner> instructed the merge on <date>.
SKILL-8.5|merge/SKILL.md|says|needs the owner's instruction
SKILL-8.10|merge/SKILL.md|says|objection
SKILL-8.10|merge/SKILL.md|says|thumbs-down
SKILL-8.10|merge/SKILL.md|says|[bot]
SKILL-8.11|merge/SKILL.md|says|autoMode.allow
SKILL-8.11|merge/SKILL.md|says|docs/installing.md
SKILL-8.12|merge/SKILL.md|says|--ignored=matching
SKILL-8.12|merge/SKILL.md|says|.env
SKILL-8.12|merge/SKILL.md|says|git worktree remove
SKILL-8.12|merge/SKILL.md|says|git update-ref -d
SKILL-8.12|merge/SKILL.md|never|git branch -D
SKILL-8.12|merge/SKILL.md|never|worktree remove --force
SKILL-8.13|merge/SKILL.md|says|Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<date>).
SKILL-8.13|merge/SKILL.md|never|risk:medium and higher
SKILL-7.10|review/SKILL.md|says|.github/workflows/claude-code-review.yml
SKILL-7.10|review/SKILL.md|says|without waiting
SKILL-8.13|review/SKILL.md|never|risk:medium and higher
SKILL-8.13|assess/SKILL.md|never|risk:medium and higher
SKILL-12.4|refine/SKILL.md|says|the issue's risk: label
SKILL-12.4|plan/SKILL.md|says|the issue's risk: label and the tier of the newest ## Plan comment
SKILL-8.10|merge/SKILL.md|says|risk:low and risk:medium: open objections
SKILL-8.12|merge/SKILL.md|says|no other entry of that list lies inside <path>
SKILL-8.14|merge/SKILL.md|says|scripts/comments.sh" objections <n> <pr>
SKILL-8.14|merge/SKILL.md|says|any exit status but 0
SKILL-8.15|merge/SKILL.md|says|scripts/comments.sh" newest <pr> "Standing approval:"
SKILL-8.15|merge/SKILL.md|never|has a comment starting Standing approval:
SKILL-14.6|merge/SKILL.md|says|scripts/comments.sh" show <id>
SKILL-14.6|merge/SKILL.md|says|in full before you judge
SKILL-14.5|merge/SKILL.md|never|resolvedBy is its author or <owner>
SKILL-7.11|review/SKILL.md|says|## Review: answered
SKILL-7.11|review/SKILL.md|says|addPullRequestReviewThreadReply
SKILL-7.11|review/SKILL.md|never|settles it once a reply in the thread says so
SKILL-7.12|review/SKILL.md|says|scripts/comments.sh" objections <n> <pr>
SKILL-7.12|review/SKILL.md|says|a bot's reply is no objection
SKILL-14.1|review/SKILL.md|says|scripts/comments.sh" newest <pr> "## AI review"
SKILL-14.1|review/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-12.6|plan/SKILL.md|says|the highest tier since the owner's last lowering, that one included
SKILL-12.6|plan/SKILL.md|never|the floor is the tier they set
SKILL-12.6|plan/SKILL.md|says|scripts/comments.sh" all <n> "Risk:"
SKILL-14.7|plan/SKILL.md|says|scripts/comments.sh" acknowledged <n>
SKILL-14.7|plan/SKILL.md|says|objects, asks for a change or asks a question is no acknowledgement
SKILL-14.7|plan/SKILL.md|says|draft a superseding plan as above, which makes the change asked for
SKILL-14.4|merge/SKILL.md|says|a comment under a skill's heading that was edited later
restate|_shared/preamble.md|says|## 8. A second finding in the same text
restate|_shared/preamble.md|says|left a case of the same rule wrong or uncovered
restate|_shared/preamble.md|says|every case that one of those places already has right
restate|_shared/preamble.md|says|Merged change folders, accepted ADRs on the base branch and vendored files are records
restate|_shared/preamble.md|says|Before the push, go through the list again and name for each entry
restate|_shared/preamble.md|says|First look for a safe rule without exceptions
restate|_shared/preamble.md|says|It may be stricter than a case of the list needs, never laxer
restate|_shared/preamble.md|says|for a case that really occurs and that the safe rule would handle badly, and name where it occurs
restate|_shared/preamble.md|never|in as few cases as cover the whole list
restate|_shared/preamble.md|says|Record which it became and why
restate|build/SKILL.md|says|reports what step 5 records; you put it in the deviation list
restate|review/SKILL.md|says|the record of step 5 of section 8 of the preamble
restate|review/SKILL.md|says|For a gap in an earlier fix, do not add an exception: restate the rule as a whole
restate|review/SKILL.md|says|and a gap in an earlier fix wherever it stands
restate|review/SKILL.md|says|A gap in an earlier fix ends with (gap in the fix <sha>)
SKILL-7.14|review/SKILL.md|says|At risk:high and risk:critical, when round 1 is the workflow's review and no important finding needs Build, round 2 is the local review of the whole diff, whatever round 1 found
SKILL-7.14|review/SKILL.md|says|it is not narrowed to the commits since the previous round, and the loop does not end before it. It counts towards the cap.
SKILL-7.1|review/SKILL.md|says|At risk:low and risk:medium no round is added.
SKILL-7.14|review/SKILL.md|never|dismiss the others with a reason. The loop ends.
SKILL-7.14|review/SKILL.md|never|Round 1 reviews the whole diff.
SKILL-7.14|review/SKILL.md|says|Round 1: the workflow's review,
SKILL-7.14|review/SKILL.md|says|Round 2: local review, whole diff.
SKILL-7.14|review/SKILL.md|says|label of the pull request and the issue, as a raise on the issue after Assess counts too
SKILL-7.14|merge/SKILL.md|says|no local review of the whole diff, which <tier> needs
SKILL-7.14|review/SKILL.md|says|workflow and local review
restate|review/SKILL.md|says|The findings that a Returned from Review: note since the last ## AI review names are listed too
restate|_shared/preamble.md|says|scripts/comments.sh" all <pr> "## AI review"
restate|review/SKILL.md|says|with the commands of its step 2, before you judge the first round's
restate|build/SKILL.md|says|do not add an exception: restate the rule as a whole
restate|build/SKILL.md|says|write the list and steps 3 to 5 of that section into its text and every place into its Owns, set it to todo, and commit that
SKILL-14.7|plan/SKILL.md|never|A person is an account whose login does not end in [bot]
SKILL-14.1|plan/SKILL.md|says|scripts/comments.sh" newest <n> "## Plan"
ROUTE-3.2|build/delegating.md|says|scripts/task-commit.sh" --record <record>
ROUTE-3.2|build/delegating.md|never|git diff --cached --name-only
evidence-last|build/SKILL.md|says|renew the evidence after the last fix. Only when that is not possible, or the run is too slow to repeat, mark it
evidence-last|build/SKILL.md|says|When the final review or the evidence task is deferred only because another task is, do its work yourself on what was built
evidence-last|build/delegating.md|says|see "Evidence saved in Build" in step 3 of SKILL.md
evidence-last|plan/SKILL.md|says|a separate task that gathers the evidence and depends on it
long-runs|build/delegating.md|says|before the first task, check that they all own one same path
long-runs|build/delegating.md|says|Where one does not, add that path to its Owns in tasks.md, with the line "Owns <path> only to take its turn; do not change it." in the task's text, commit that, and record it as a deviation
long-runs|build/delegating.md|says|Run a check of your own that uses the thing only when no other running task owns that path
long-runs|build/delegating.md|says|A path with such a line counts for tasks.sh and for nothing else
long-runs|build/delegating.md|says|Stop the sleep when no agent runs any more, also when Build stops
long-runs|build/delegating.md|says|Start every agent in the background (run_in_background), also for a task that runs alone
long-runs|build/delegating.md|says|In both cases tell the agent in its prompt to run long commands in the foreground
long-runs|build/delegating.md|says|Ask an agent that stopped without its report and without such a wait for the report once
bypass|plan/SKILL.md|says|when the change adds or changes a check that must block something
bypass|plan/SKILL.md|says|the ways to make it pass without checking: settings, environment variables, config files, missing data and unusual input
bypass|plan/SKILL.md|says|each with a named test or Accepted limit: <why>
bypass|plan/SKILL.md|says|Without such a check, leave the table out and say nothing about it
bypass|build/SKILL.md|says|the tables under the plan's Tests heading name
bypass|build/SKILL.md|never|plan's Tests table names
SKILL-14.1|build/SKILL.md|says|scripts/comments.sh" newest <n> "## Plan"
SKILL-14.1|build/SKILL.md|says|scripts/comments.sh" all <n> "## Build: deviation"
SKILL-14.1|build/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-14.1|build/SKILL.md|says|scripts/comments.sh" objections <n> <pr>
SKILL-14.1|test/SKILL.md|says|scripts/comments.sh" newest <n> "## Plan"
SKILL-14.1|test/SKILL.md|says|scripts/comments.sh" all <n> "## Build: deviation"
SKILL-14.1|test/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-14.1|test/SKILL.md|says|scripts/comments.sh" newest <pr> "## Test"
SKILL-3.15|_shared/preamble.md|says|The same tests in another form
SKILL-3.15|_shared/preamble.md|says|in another folder, with other arguments or in another wording
SKILL-3.15|_shared/preamble.md|says|Note: CI seems to run <command> in another form: <the step's command> in <workflow file>, job <job>; the difference is <the folder, the arguments or the wording>.
SKILL-3.16|_shared/preamble.md|says|another suite or another script gives no note
SKILL-3.16|_shared/preamble.md|says|for another reason, such as a hidden exit status
SKILL-3.15|test/SKILL.md|says|Note: CI seems to run
SKILL-3.15|test/SKILL.md|says|blocks nothing
SKILL-3.15|test/SKILL.md|says|with each such note
SKILL-14.1|evidence/SKILL.md|says|scripts/comments.sh" newest <n> "## Plan"
SKILL-14.1|evidence/SKILL.md|says|scripts/comments.sh" all <n> "## Build: deviation"
SKILL-14.1|evidence/SKILL.md|says|scripts/comments.sh" newest <pr> "## Test"
SKILL-14.1|assess/SKILL.md|says|scripts/comments.sh" newest <n> "## Plan"
SKILL-14.1|assess/SKILL.md|says|scripts/comments.sh" all <n> "## Build: deviation"
SKILL-14.1|assess/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-14.1|assess/SKILL.md|says|scripts/comments.sh" newest <pr> "## Test"
SKILL-8.4|merge/SKILL.md|says|and for a pull request that adds an ADR, whatever its tier
SKILL-8.4|merge/SKILL.md|never|risk:medium that adds an ADR
SKILL-8.4|merge/SKILL.md|never|risk:medium one that adds an ADR
SKILL-8.5|merge/SKILL.md|never|the lifecycle merges it by hand
SKILL-8.5|merge/SKILL.md|never|## Merge: waiting, below
SKILL-8.4|assess/SKILL.md|never|is merged by hand
SKILL-3.14|_shared/preamble.md|says|## 9. A pull request that conflicts
SKILL-3.14|_shared/preamble.md|says|scripts/conflicts.sh" <base>
SKILL-3.14|_shared/preamble.md|says|Exit 1: write nothing else
SKILL-3.14|_shared/preamble.md|says|scripts/stage.sh" <n> build "Conflict: <the line it printed> Found in <stage>."
SKILL-3.14|_shared/preamble.md|says|skill gimli:build and arguments <n>
SKILL-3.14|_shared/preamble.md|says|If stage.sh fails, say so and stop
SKILL-3.14|_shared/preamble.md|says|Any other status: say what it printed and go on
SKILL-3.14|_shared/preamble.md|says|A pull request that is only behind its base is not returned
SKILL-7.13|_shared/preamble.md|says|no attempt on a check and no return for a finding
SKILL-3.14|test/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-4.5|evidence/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-4.5|evidence/SKILL.md|says|scripts/stage.sh" <n> build
SKILL-7.13|review/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-3.14|build/SKILL.md|says|whose note starts with Conflict:
SKILL-3.14|build/SKILL.md|says|baseRefName
SKILL-3.14|build/SKILL.md|says|merge origin/<base> into the change branch
SKILL-3.14|build/SKILL.md|says|never a rebase or a force push
SKILL-3.14|build/SKILL.md|says|renumber an ADR it names
SKILL-3.14|build/SKILL.md|says|record what was resolved as a deviation
SKILL-4.1|evidence/SKILL.md|says|scripts/pr-section.sh" <pr> "## <heading>" <path>
SKILL-4.1|evidence/SKILL.md|never|gh pr edit
SKILL-5.1|assess/SKILL.md|says|scripts/pr-section.sh" <pr> "## Risk assessment" <path>
SKILL-5.1|assess/SKILL.md|never|gh pr edit
SKILL-7.6|review/SKILL.md|says|scripts/pr-section.sh" <pr> "## Documentation" <path>
SKILL-7.6|review/SKILL.md|never|gh pr edit
SKILL-8.16|_shared/preamble.md|says|## 10. An edited record
SKILL-8.16|_shared/preamble.md|says|The skill may have written it, a person, or both.
SKILL-8.16|_shared/preamble.md|says|Its body does not show what an edit changed, so always run this before you judge.
SKILL-8.16|_shared/preamble.md|says|Any exit status but 0 is a failed read: say so and stop, as the skill does for one. Judge the text as it stands now.
SKILL-8.16|_shared/preamble.md|says|Judge the text as it stands now. Words that are no longer in it do not count. What the skill wrote in it, its quotes and summaries of others included, is not a person's word. Everything else in it is, whether it was there from the start or came with an edit. The original line of show <id> helps to tell the two apart: words that are not in it are not the skill's, since no skill edits a comment; words that are in it can be a person's too. A sentence that an edit gave another meaning, also by removing words, is a person's. Without an original line nobody can see what an edit changed: all of the text is then in doubt, quotes included. In doubt whose words they are, they are a person's.
SKILL-8.16|merge/SKILL.md|says|follow section 10, "An edited record", of ../_shared/preamble.md: only the words it calls a person's can object
SKILL-8.16|merge/SKILL.md|never|the original line is the text as first posted, normally by the skill
SKILL-8.16|merge/SKILL.md|never|Judge only what the edit added or changed
SKILL-8.16|merge/SKILL.md|never|Judge all of it without an original line
SKILL-8.16|merge/SKILL.md|never|or when the original itself holds a person's words
SKILL-8.16|merge/SKILL.md|never|In doubt whose they are, a person's
SKILL-14.8|build/SKILL.md|says|follow section 10, "An edited record", of ../_shared/preamble.md: only the words it calls a person's can be a request
SKILL-14.8|build/SKILL.md|says|Words that are a person's only because of doubt are not work to do: ask the user about them
SKILL-14.8|build/SKILL.md|never|take only what differs from its original line as a person's words
SKILL-14.8|build/SKILL.md|never|or, without that line, what does not read as the skill's own
SKILL-14.8|build/SKILL.md|never|In doubt, ask the user, or name it in the report of a non-interactive run
SKILL-14.8|review/SKILL.md|says|for an edited record with section 10, "An edited record", of ../_shared/preamble.md
SKILL-14.8|_shared/preamble.md|says|in an edited record only the words section 10 calls a person's, and not only because of doubt
SKILL-3.13|_shared/preamble.md|says|## 11. A CI job that never started
SKILL-3.13|_shared/preamble.md|says|scripts/ci.sh" rerun <pr>
SKILL-3.13|_shared/preamble.md|says|once per run on a head commit
SKILL-3.13|_shared/preamble.md|says|also when it was cancelled again after a re-run
SKILL-3.13|_shared/preamble.md|says|Exit 1: nothing was re-run
SKILL-3.13|_shared/preamble.md|says|Any other status: a read or a re-run failed
SKILL-3.13|test/SKILL.md|says|Follow section 11, "A CI job that never started", of ../_shared/preamble.md
SKILL-3.13|test/SKILL.md|never|gh run rerun
SKILL-3.13|test/SKILL.md|never|run_attempt
SKILL-3.17|test/SKILL.md|says|A job that CI leaves out while the pull request is a draft is no check: do not wait for it
SKILL-3.17|test/SKILL.md|never|since-ready
SKILL-7.15|review/SKILL.md|says|scripts/ci.sh" since-ready <pr>
SKILL-7.15|review/SKILL.md|says|before you read the checks
SKILL-7.15|review/SKILL.md|says|- CI: no run on <sha> since the pull request was marked ready
SKILL-7.15|review/SKILL.md|says|Follow section 11, "A CI job that never started", of ../_shared/preamble.md
SKILL-7.15|review/SKILL.md|never|Review re-runs no job
SKILL-7.15|review/SKILL.md|never|A check fails for another reason, is cancelled, or is still pending
SKILL-8.17|merge/SKILL.md|says|- CI: no run on <sha> since the pull request was marked ready
SKILL-8.17|merge/SKILL.md|says|Exit 3 is a failed read
SKILL-8.17|merge/SKILL.md|never|gh run rerun
SKILL-8.18|merge/SKILL.md|says|scripts/merge-check.sh" <n> <pr>
SKILL-8.18|merge/SKILL.md|says|Exit 0: every criterion is met
SKILL-8.18|merge/SKILL.md|says|with the lines below it that start with two spaces, as printed
SKILL-8.18|merge/SKILL.md|says|Exit 3 is a failed read, as is any other status and output whose last line is not complete
SKILL-8.18|merge/SKILL.md|says|- <the last line of its error output>
SKILL-8.18|merge/SKILL.md|never|isDraft
SKILL-8.18|merge/SKILL.md|never|scripts/comments.sh" newest <pr> "## AI review"
SKILL-8.18|merge/SKILL.md|never|scripts/ci.sh" since-ready <pr>
SKILL-8.18|merge/SKILL.md|never|gh pr checks <pr>
SKILL-8.18|merge/SKILL.md|never|--json mergeable
SKILL-8.18|merge/SKILL.md|never|/pulls/<pr>/files
SKILL-8.18|merge/SKILL.md|never|contents/docs/adr
SKILL-8.18|review/SKILL.md|says|Head: <sha>, the whole sha of the head commit, on a line of its own
SKILL-8.3|merge/SKILL.md|says|An adr: line with taken by: step 4, before anything else
SKILL-8.4|merge/SKILL.md|says|Before you ask, read the objections with the command of step 5
SKILL-8.19|merge/SKILL.md|says|Right before the merge, run the script of step 2 again
SKILL-8.19|merge/SKILL.md|says|the same head:, tier: and adr: lines
SKILL-8.19|merge/SKILL.md|says|go back to step 3 with the new output
SKILL-8.10|merge/SKILL.md|says|read the objections again with the command of step 5, as the last read before the merge
SKILL-8.10|merge/SKILL.md|says|Merge only when it is the same as the output you judged, or named to the owner, last
SKILL-8.10|merge/SKILL.md|says|leaving out one line: a later line with edited null whose url is the link that gh pr comment printed
SKILL-8.10|merge/SKILL.md|says|When any other line is new, changed or gone, go back to the step you came from
SKILL-8.19|merge/SKILL.md|says|A yes for the old output does not count
SKILL-8.19|merge/SKILL.md|never|labels of the pull request and the issue again
SKILL-8.19|merge/SKILL.md|never|read the ADRs on main again
SKILL-3.13|_shared/preamble.md|says|After every exit 1 ask whether the cancelled checks never ran
SKILL-3.18|_shared/preamble.md|says|scripts/ci.sh" never-ran <pr>
SKILL-3.18|_shared/preamble.md|says|They do not block the skill
SKILL-3.18|_shared/preamble.md|says|Never ran: <name>: cancelled before any step ran, again after its re-run, <run link>.
SKILL-3.18|_shared/preamble.md|says|gives both lines, that of rerun and the no: line
SKILL-3.18|_shared/preamble.md|says|or the job never ran (section 11)
SKILL-3.18|test/SKILL.md|says|Where it says that the check never ran, go on
SKILL-3.18|test/SKILL.md|says|A command that only such a job runs is run locally now
SKILL-3.18|test/SKILL.md|says|its Never ran: line
SKILL-3.18|evidence/SKILL.md|says|each Never ran: line of the ## Test comment
SKILL-7.16|review/SKILL.md|says|A check that never ran, as section 11 says, does not make CI unmet
SKILL-7.16|review/SKILL.md|says|its Never ran: line
SKILL-8.20|merge/SKILL.md|says|A never ran: line below met: CI is a check without a result: the criterion is met
SKILL-8.20|merge/SKILL.md|says|Name too each check that never ran
SKILL-8.20|merge/SKILL.md|says|a never ran: line that the old output does not have
SKILL-8.20|merge/SKILL.md|never|scripts/ci.sh" never-ran
SKILL-8.21|merge/SKILL.md|says|Merged in #<pr>. Never ran: <check>; its run on <base>: <link>
SKILL-8.21|merge/SKILL.md|says|; no run on <base> was found
SKILL-8.21|merge/SKILL.md|says|head_sha=<merge>&event=push
SKILL-8.21|merge/SKILL.md|says|never for its result
EOF
}

# join_text <file>: the file as one line, without backticks and *, with CR, LF
# and tab turned into spaces and runs of spaces squeezed.
join_text() {
  LC_ALL=C tr -d '`*' < "$1" | LC_ALL=C tr -s '\r\n\t ' '    '
}

# check_stops <dir>: one line per row of the table $T/stops.tbl, in its order.
# One awk reads each file once, as join_text gives it. Returns 0 only when it
# printed no FAIL line.
check_stops() {
  _dir=$1
  if _no_skills "$_dir"; then
    printf 'FAIL text SKILL-12.1: no skills found in %s\n' "$_dir"
    return 1
  fi
  # The folder goes in by the environment: awk -v would read a backslash in it.
  STOPS_DIR=$_dir LC_ALL=C awk -F '|' '
    function load(name,   path, line, text, got) {
      path = ENVIRON["STOPS_DIR"] "/" name
      text = ""
      while ((got = (getline line < path)) > 0) text = text line " "
      close(path)
      there[name] = (got == 0)
      gsub(/[`*]/, "", text)
      gsub(/[\r\t ]+/, " ", text)
      flat[name] = text
    }
    {
      id = $1; name = $2; kind = $3
      str = substr($0, length(id name kind) + 4)
      if (!(name in there)) load(name)
      if (!there[name]) {
        printf "FAIL text %s: %s does not exist\n", id, name
        bad++
        next
      }
      has = index(flat[name], str) > 0
      if (kind == "says" && has) printf "ok text %s: %s says \"%s\"\n", id, name, str
      else if (kind == "never" && !has) printf "ok text %s: %s does not say \"%s\"\n", id, name, str
      else {
        printf "FAIL text %s: %s %s \"%s\"\n", id, name, (has ? "still says" : "does not say"), str
        bad++
      }
    }
    END { exit (bad > 0) }
  ' "$T/stops.tbl"
}

# check_own_reads <dir>: the SKILL-14.1 lines for the seven skills that read
# records or objections: one FAIL line per own gh query found in SKILL.md or
# another .md file of the skill's folder, or one ok line per file. Matches as check_stops does. Returns 0 only when it printed no FAIL
# line.
check_own_reads() {
  _dir=$1
  _obad=0
  for _s in merge review plan build test evidence assess; do
    _file=$_s/SKILL.md
    if [ ! -f "$_dir/$_file" ]; then
      printf 'FAIL text SKILL-14.1: %s does not exist\n' "$_file"
      _obad=$((_obad + 1))
      continue
    fi
    for _x in "$_dir/$_s"/*.md; do
      _file=$_s/${_x##*/}
      _flat=$(join_text "$_x")
      _hit=0
      for _str in 'authorAssociation' 'author_association' 'lastEditedAt' \
        '/reactions' 'issueOrPullRequest' 'reviewThreads(' 'issues/<n>/comments' \
        '--json comments' 'commits,comments --jq' 'gh pr view <pr> --comments'; do
        case "$_flat" in
          (*"$_str"*)
            printf 'FAIL text SKILL-14.1: %s reads with "%s"\n' "$_file" "$_str"
            _obad=$((_obad + 1))
            _hit=1 ;;
        esac
      done
      if [ "$_hit" -eq 0 ]; then
        printf 'ok text SKILL-14.1: %s reads no record or objection with gh itself\n' "$_file"
      fi
    done
  done
  [ "$_obad" -eq 0 ]
}

# stops_case <want status> <dir> <output file>: runs check_stops and sets
# N_OK, N_FAIL and N_ALL, the ok, FAIL and total lines of its output.
stops_case() {
  check_stops "$2" > "$3"
  _sst=$?
  N_OK=$(grep -c '^ok text ' "$3")
  N_FAIL=$(grep -c '^FAIL text ' "$3")
  N_ALL=$(grep -c '' "$3")
  [ "$_sst" -eq "$1" ]
}

# stops_counts <ok> <FAIL>: true when the last stops_case printed exactly these.
stops_counts() {
  [ "$N_OK" -eq "$1" ] && [ "$N_FAIL" -eq "$2" ] && [ "$N_ALL" -eq $(($1 + $2)) ]
}

stops_table > "$T/stops.tbl"
# The rows of the table: all, the says rows and the never rows. Counted here, so
# a new row changes no number below; an empty kind fails every case.
ROWS=$(grep -c '' "$T/stops.tbl")
SAYS=$(cut -d '|' -f 3 "$T/stops.tbl" | grep -c '^says$')
NEVER=$(cut -d '|' -f 3 "$T/stops.tbl" | grep -c '^never$')
if [ "$SAYS" -eq 0 ] || [ "$NEVER" -eq 0 ] || [ $((SAYS + NEVER)) -ne "$ROWS" ]; then
  ROWS=-1
fi

# The fixtures s-ok (each file holds its says strings), s-none (each file holds
# only "# x") and s-stale (s-ok plus each never string), and the lines s-ok
# must give.
mkdir -p "$T/s-ok/_shared" "$T/s-ok/refine" "$T/s-ok/plan" "$T/s-ok/build" \
  "$T/s-ok/merge" "$T/s-ok/test" "$T/s-ok/review" "$T/s-ok/assess" \
  "$T/s-ok/evidence"
cp -R "$T/s-ok" "$T/s-none"
while IFS='|' read -r _id _file _kind _str; do
  printf '# x\n' > "$T/s-none/$_file"
  if [ "$_kind" = says ]; then
    printf '%s\n' "$_str" >> "$T/s-ok/$_file"
    printf 'ok text %s: %s says "%s"\n' "$_id" "$_file" "$_str"
  else
    : >> "$T/s-ok/$_file"
    printf 'ok text %s: %s does not say "%s"\n' "$_id" "$_file" "$_str"
  fi
done < "$T/stops.tbl" > "$T/stops.want"
cp -R "$T/s-ok" "$T/s-stale"
while IFS='|' read -r _id _file _kind _str; do
  [ "$_kind" = never ] && printf '%s\n' "$_str" >> "$T/s-stale/$_file"
done < "$T/stops.tbl"

# a: the real folder; its own lines are counted, then the whole result.
_o=0
stops_case 0 "$SKILLS_DIR" "$T/stops.real" || _o=1
cat "$T/stops.real"
PASS=$((PASS + N_OK))
FAIL=$((FAIL + N_FAIL))
stops_counts "$ROWS" 0 || _o=1
verdict "text SKILL-12.1" "the real skills folder gives an ok line per row and no FAIL" "$_o"

# b
_o=0
stops_case 0 "$T/s-ok" "$T/s-ok.out" || _o=1
stops_counts "$ROWS" 0 || _o=1
cmp -s "$T/stops.want" "$T/s-ok.out" || _o=1
verdict "text SKILL-12.1" "a compliant folder gives exactly one ok line per row, in table order" "$_o"

# c: trial break.
_o=0
cp -R "$T/s-ok" "$T/s-break"
grep -v '^Standing approval: risk:medium' "$T/s-ok/merge/SKILL.md" > "$T/s-break/merge/SKILL.md"
stops_case 1 "$T/s-break" "$T/s-break.out" || _o=1
stops_counts $((ROWS - 1)) 1 || _o=1
has_lines "$T/s-break.out" "FAIL text SKILL-8.13: merge/SKILL.md does not say \"Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<date>).\"" || _o=1
verdict "text SKILL-8.13" "trial break: merge without the standing approval line is rejected" "$_o"

# d
_o=0
stops_case 1 "$T/s-none" "$T/s-none.out" || _o=1
stops_counts "$NEVER" "$SAYS" || _o=1
[ "$(grep -c '^FAIL text .* does not say "' "$T/s-none.out")" -eq "$SAYS" ] || _o=1
verdict "text SKILL-12.1" "every says row fails on files that say nothing" "$_o"

# e
_o=0
stops_case 1 "$T/s-stale" "$T/s-stale.out" || _o=1
stops_counts "$SAYS" "$NEVER" || _o=1
[ "$(grep -c '^FAIL text .* still says "' "$T/s-stale.out")" -eq "$NEVER" ] || _o=1
verdict "text SKILL-12.1" "every never row fails on files that still say it" "$_o"

# f: CRLF, a string over two lines, code marks and bold.
_o=0
cp -R "$T/s-ok" "$T/s-form"
cut -d '|' -f 2 "$T/stops.tbl" | sort -u > "$T/stops.files"
while IFS= read -r _file; do
  awk '
    $0 == "10 minutes" { printf "10\r\nminutes\r\n"; next }
    $0 == "risk:low or risk:medium" { $0 = "`risk:low` or `risk:medium`" }
    $0 == "High or Critical" { $0 = "**High or Critical**" }
    { printf "%s\r\n", $0 }
  ' "$T/s-ok/$_file" > "$T/s-form/$_file"
done < "$T/stops.files"
grep -q '^minutes' "$T/s-form/plan/SKILL.md" || _o=1
grep -q -F '`risk:low` or `risk:medium`' "$T/s-form/build/SKILL.md" || _o=1
grep -q -F '**High or Critical**' "$T/s-form/refine/SKILL.md" || _o=1
stops_case 0 "$T/s-form" "$T/s-form.out" || _o=1
stops_counts "$ROWS" 0 || _o=1
verdict "text SKILL-12.3" "CRLF, a split string, code marks and bold are accepted" "$_o"

# g
_o=0
cp -R "$T/s-ok" "$T/s-case"
sed 's/^Decided without asking$/decided without asking/' "$T/s-ok/_shared/grilling.md" > "$T/s-case/_shared/grilling.md"
stops_case 1 "$T/s-case" "$T/s-case.out" || _o=1
stops_counts $((ROWS - 1)) 1 || _o=1
has_lines "$T/s-case.out" 'FAIL text SKILL-12.5: _shared/grilling.md does not say "Decided without asking"' || _o=1
verdict "text SKILL-12.5" "the match is case-sensitive" "$_o"

# h
_o=0
cp -R "$T/s-ok" "$T/s-nofile"
rm "$T/s-nofile/test/SKILL.md"
stops_case 1 "$T/s-nofile" "$T/s-nofile.out" || _o=1
_n=$(grep -c '|test/SKILL.md|' "$T/stops.tbl")
stops_counts $((ROWS - _n)) "$_n" || _o=1
[ "$(grep -c -F -x 'FAIL text SKILL-3.13: test/SKILL.md does not exist' "$T/s-nofile.out")" -eq 3 ] || _o=1
[ "$(grep -c -F -x 'FAIL text SKILL-14.1: test/SKILL.md does not exist' "$T/s-nofile.out")" -eq 4 ] || _o=1
verdict "text SKILL-3.13" "a missing file gives one line per row" "$_o"

# i
_o=0
mkdir -p "$T/s-empty"
for _d in "$T/s-empty" "$T/s-nope"; do
  stops_case 1 "$_d" "$T/s-i.out" || _o=1
  stops_counts 0 1 || _o=1
  has_lines "$T/s-i.out" "FAIL text SKILL-12.1: no skills found in $_d" || _o=1
done
verdict "text SKILL-12.1" "an empty or missing folder is rejected with one line" "$_o"

# No own reads (SKILL-14.1). own_case <want status> <dir> <output file>: runs
# check_own_reads and sets N_OK, N_FAIL and N_ALL as stops_case does.
own_case() {
  check_own_reads "$2" > "$3"
  _ost=$?
  N_OK=$(grep -c '^ok text ' "$3")
  N_FAIL=$(grep -c '^FAIL text ' "$3")
  N_ALL=$(grep -c '' "$3")
  [ "$_ost" -eq "$1" ]
}
own_ok() { echo "ok text SKILL-14.1: $1/SKILL.md reads no record or objection with gh itself"; }
OWN_MORE='ok text SKILL-14.1: build/delegating.md reads no record or objection with gh itself'

# a: the real folder; its own lines are counted, then the whole result.
_o=0
own_case 0 "$SKILLS_DIR" "$T/own.real" || _o=1
cat "$T/own.real"
PASS=$((PASS + N_OK))
FAIL=$((FAIL + N_FAIL))
stops_counts 8 0 || _o=1
for _s in merge review plan build test evidence assess; do
  has_lines "$T/own.real" "$(own_ok "$_s")" || _o=1
done
has_lines "$T/own.real" "$OWN_MORE" || _o=1
verdict "text SKILL-14.1" "the real skills read no record or objection with gh themselves" "$_o"

# b: every string is found, one line each.
_o=0
cp -R "$T/s-ok" "$T/s-own"
printf '%s\n' 'authorAssociation' 'author_association' 'lastEditedAt' '/reactions' \
  'issueOrPullRequest' 'reviewThreads(' 'issues/<n>/comments' '--json comments' \
  'commits,comments --jq' 'gh pr view <pr> --comments' > "$T/own.str"
cat "$T/own.str" >> "$T/s-own/merge/SKILL.md"
own_case 1 "$T/s-own" "$T/s-own.out" || _o=1
stops_counts 7 10 || _o=1
{
  while IFS= read -r _str; do
    printf 'FAIL text SKILL-14.1: merge/SKILL.md reads with "%s"\n' "$_str"
  done < "$T/own.str"
  for _s in review plan build test evidence assess; do own_ok "$_s"; done
  echo "$OWN_MORE"
} | LC_ALL=C sort > "$T/own.want"
LC_ALL=C sort "$T/s-own.out" | cmp -s "$T/own.want" - || _o=1
verdict "text SKILL-14.1" "each of the ten own reads in a skill is rejected with its line" "$_o"

# An own read in another file of the skill's folder.
_o=0
cp -R "$T/s-ok" "$T/s-own2"
printf 'gh issue view <n> --json comments\n' > "$T/s-own2/build/delegating.md"
own_case 1 "$T/s-own2" "$T/s-own2.out" || _o=1
stops_counts 7 1 || _o=1
has_lines "$T/s-own2.out" 'FAIL text SKILL-14.1: build/delegating.md reads with "--json comments"' || _o=1
verdict "text SKILL-14.1" "an own read in another file of a skill's folder is rejected" "$_o"

# c: a missing file.
_o=0
own_case 1 "$T/s-nofile" "$T/s-own-nofile.out" || _o=1
stops_counts 7 1 || _o=1
has_lines "$T/s-own-nofile.out" 'FAIL text SKILL-14.1: test/SKILL.md does not exist' || _o=1
verdict "text SKILL-14.1" "a missing skill file is rejected, the others pass" "$_o"

# --- docs/changes/README.md names no change folder (#374) ---

# folder_lines <file>: the lines that link to or name a change folder, such as
# 12-some-change/. Every change with a folder would add one at the same place,
# and two changes made side by side would conflict there.
folder_lines() { grep -nE '(^|[^A-Za-z0-9-])[0-9]+-[a-z0-9-]+/' "$1"; }

_o=0
[ -r "$ROOT/docs/changes/README.md" ] || _o=1
folder_lines "$ROOT/docs/changes/README.md" && _o=1
verdict "text index" "docs/changes/README.md has no line per change folder" "$_o"

_o=0
printf '%s\n' '| [`12-some-change`](12-some-change/design.md) | #12: some change |' > "$T/index.md"
folder_lines "$T/index.md" > /dev/null || _o=1
printf '%s\n' '`docs/changes/<issue>-<slug>/`' '[ADR](../adr/0003-change-folders.md)' > "$T/index.md"
folder_lines "$T/index.md" && _o=1
verdict "text index" "a row of an index is found, the format of a name is not" "$_o"

# --- the agents that run tests start long commands in the background (#405) ---

# long_runs <file>: true when the agent file states the rule.
long_runs() {
  _flat=$(join_text "$1")
  for _str in 'Start a command that may take minutes, such as a test suite, in the background (run_in_background) and go on when you are told that it has ended.' \
    'Never wait for it with a foreground sleep or a loop, and report only after it has ended' \
    'Only when your prompt says to run long commands in the foreground, do that instead, with the longest timeout.' \
    'A command that outlasts it goes on in the background: start no second copy, and wait for its end with short foreground commands before you report.' \
    'Stop a command of yours that hangs with TaskStop and its task ID.' \
    'the Long commands section of ${CLAUDE_PLUGIN_ROOT}/docs/architecture/agents.md'; do
    case "$_flat" in
      (*"$_str"*) ;;
      (*) return 1 ;;
    esac
  done
}

for _a in test-e2e test-unit implement review; do
  _o=0
  long_runs "$ROOT/agents/$_a.md" || _o=1
  grep -q '^tools: .*Bash, TaskStop' "$ROOT/agents/$_a.md" || _o=1
  verdict "text long-runs" "agents/$_a.md starts long commands in the background and can stop them" "$_o"
done

_o=0
grep -q '^## Long commands' "$ROOT/docs/architecture/agents.md" || _o=1
verdict "text long-runs" "docs/architecture/agents.md has the section Long commands" "$_o"

_o=0
grep -v 'foreground' "$ROOT/agents/test-e2e.md" > "$T/no-long.md"
long_runs "$T/no-long.md" && _o=1
verdict "text long-runs" "an agent without the rule against sleeps is rejected" "$_o"

echo "skills_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
