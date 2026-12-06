#!/usr/bin/env sh
# Test the frontmatter and preamble of the stage skills in .claude/skills.
#
#   sh scripts/tests/skills_test.sh
#   SKILLS_DIR=<folder> sh scripts/tests/skills_test.sh
#
# Covers SKILL-2.1, SKILL-2.2 and SKILL-9.5 in docs/specs/stage-skills/spec.md
# (SKILL-9.5: no skill contains git checkout, git switch or gh pr checkout,
# and plan, build, test, evidence, assess and review cite the preamble's
# section "The change's worktree"). First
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
# name does not start with _), prints the SKILL-2.1, SKILL-2.2 and SKILL-9.5
# lines. A folder with no SKILL.md gets no SKILL-9.5 line.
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
    # SKILL-9.5: match on the file with CR, LF and tab turned into spaces and
    # runs of spaces squeezed, so a line break or CRLF does not hide a command.
    _flat=$(tr '\r\n\t' '   ' < "$_f" | tr -s ' ')
    _found=0
    for _c in "git checkout" "git switch" "gh pr checkout"; do
      if printf '%s' "$_flat" | grep -q -F -- "$_c"; then
        echo "FAIL SKILL-9.5: $_skill contains \"$_c\""
        _bad=$((_bad + 1))
        _found=1
      fi
    done
    if [ "$_found" -eq 0 ]; then
      echo "ok SKILL-9.5: $_skill contains none of \"git checkout\", \"git switch\", \"gh pr checkout\""
    fi
    case "$_skill" in
      plan|build|test|evidence|assess|review)
        if printf '%s' "$_flat" | grep -q -F -- '_shared/preamble.md' &&
           printf '%s' "$_flat" | grep -q -F -- "The change's worktree"; then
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

echo "skills_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
