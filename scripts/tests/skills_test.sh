#!/usr/bin/env sh
# Test the frontmatter and preamble of the stage skills in .claude/skills.
#
#   sh scripts/tests/skills_test.sh
#   SKILLS_DIR=<folder> sh scripts/tests/skills_test.sh
#
# Covers SKILL-2.1 and SKILL-2.2 in docs/specs/stage-skills/spec.md. First
# checks the real skills folder (SKILLS_DIR, default .claude/skills under the
# repository root), then runs fixture folders built in a temporary directory
# to show that the checker rejects what it must reject and accepts what it
# must accept. Prints one line per check and a summary; exits 1 if any check
# fails. Uses no network and no gh.

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)
SKILLS_DIR=${SKILLS_DIR:-$ROOT/.claude/skills}

PASS=0
FAIL=0

# flag_in_frontmatter <file>: prints "yes" when the frontmatter (the block
# between a first line of exactly --- and the next such line, or the end of
# the file if never closed) has a line starting with disable-model-invocation:
# after optional spaces. Carriage returns are removed first.
flag_in_frontmatter() {
  awk '
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    infm && /^ *disable-model-invocation:/ { found = 1; exit }
    END { if (found) print "yes" }
  ' "$1"
}

# expected_stage <file>: prints the first `stage:<name>` in backticks whose
# name is a lifecycle stage, in file order. Prints nothing when there is none.
expected_stage() {
  for _m in $(sed 's/\r$//' "$1" | grep -o '`stage:[a-z]*`'); do
    _name=$(echo "$_m" | sed 's/^`stage://; s/`$//')
    case "$_name" in
      refine|plan|build|test|evidence|assess|review|merge)
        echo "$_name"
        return 0 ;;
    esac
  done
  return 0
}

# check_skills <dir>: for each skill folder in <dir> (a direct subfolder whose
# name does not start with _), prints the SKILL-2.1 and SKILL-2.2 lines.
# Returns 0 only when it printed no FAIL line.
check_skills() {
  _dir=$1
  _n=0
  _bad=0
  for _p in "$_dir"/*/; do
    [ -d "$_p" ] || continue
    _skill=$(basename "$_p")
    case "$_skill" in _*) continue ;; esac
    _n=$((_n + 1))
    _f="$_p/SKILL.md"
    if [ ! -f "$_f" ]; then
      echo "FAIL SKILL-2.2: $_skill has no SKILL.md"
      _bad=$((_bad + 1))
      continue
    fi
    if [ "$(flag_in_frontmatter "$_f")" = yes ]; then
      echo "FAIL SKILL-2.1: $_skill sets disable-model-invocation in its frontmatter"
      _bad=$((_bad + 1))
    else
      echo "ok SKILL-2.1: $_skill does not set disable-model-invocation"
    fi
    _stage=$(expected_stage "$_f")
    _cite=no
    grep -q -F '_shared/preamble.md' "$_f" && _cite=yes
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
  done
  if [ "$_n" -eq 0 ]; then
    echo "FAIL SKILL-2.1: no skills found in $_dir"
    echo "FAIL SKILL-2.2: no skills found in $_dir"
    _bad=$((_bad + 2))
  fi
  [ "$_bad" -eq 0 ]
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
  _hl_file=$1
  shift
  for _hl_line in "$@"; do
    grep -Fxq -- "$_hl_line" "$_hl_file" || return 1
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
  mkdir -p "$T/$1/$2" && cat > "$T/$1/$2/SKILL.md"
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

# SKILL-2.2 cases.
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

echo "skills_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
