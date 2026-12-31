#!/usr/bin/env sh
# Test short-path.sh, which says whether the files of a change qualify for the
# short path.
#
#   sh scripts/tests/short_path_test.sh
#
# The names are judged outside a repository. The diffs and the list come from one
# small repository in a temporary directory, built from one stream and shared.
# The cases and their letters are those of the test design of #492, SKILL-15.1 and
# 15.2. The groups of cases run side by side, because starting a process is slow on
# Windows. Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../short-path.sh
NL='
'

TOP=$(mktemp -d) || exit 1
trap 'wait; rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM

# --- The repository ---------------------------------------------------------

# quotePath, renames, relative and ignoreSubmodules must not matter. protectNTFS
# is off so that Windows makes a commit with a quote in a name.
GIT_CONFIG_GLOBAL=$TOP/gitconfig
GIT_CONFIG_NOSYSTEM=1
GIT_CEILING_DIRECTORIES=$TOP
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM GIT_CEILING_DIRECTORIES
printf '[core]\n\tquotePath = true\n\tprotectNTFS = false\n[diff]\n\trenames = copies\n\trelative = true\n\tignoreSubmodules = all\n' > "$TOP/gitconfig"

GITLINK=1111111111111111111111111111111111111111

blob() { printf 'blob\nmark :%s\ndata %s\n%s\n' "$1" "${#2}" "$2"; } # <mark> <text>
# commit <branch> <parent, empty for none> <change...>
commit() {
  printf 'commit refs/heads/%s\ncommitter t <t@example.invalid> 1700000000 +0000\ndata 1\nc\n' "$1"
  [ -z "$2" ] || printf 'from refs/heads/%s\n' "$2"
  shift 2
  printf '%s\n' "$@" ''
}
{
  blob 1 one
  blob 2 two
  blob 3 README.md
  commit base "" 'M 100644 :1 README.md' 'M 100644 :1 docs/a.md' 'M 100644 :1 docs/b.md' \
    'M 120000 :3 docs/link.md' 'M 100755 :1 docs/run.md' 'M 100644 :1 scripts/x.sh' \
    'M 100644 :1 skills/a.md' 'M 100644 :1 CHANGELOG.md'
  commit d1 base 'M 100644 :2 docs/a.md'
  commit d2 base 'M 100644 :2 README.md' 'M 100644 :2 docs/new.md' 'D docs/b.md'
  commit d3 base 'R docs/a.md docs/c.md'
  commit d4 base 'R docs/a.md docs/specs/a.md'
  commit d5 base 'R skills/a.md docs/s.md'
  commit d6 base 'D scripts/x.sh'
  commit d7 base 'M 100644 :2 docs/a.md' 'M 100644 :2 scripts/x.sh' 'M 100644 :2 src/y.c'
  commit d8 base "$(printf 'M 100644 :2 docs/caf\303\251.md')"
  commit d9 base 'R CHANGELOG.md docs/c.md'
  commit d10 base 'D CHANGELOG.md'
  commit e base 'M 100644 :2 "docs/a\"b.md"'
  commit f1 base 'M 120000 :3 docs/l.md'
  commit f2 base 'M 100644 :1 docs/link.md'
  commit g1 base 'M 100755 :1 docs/a.md'
  commit g2 base 'D docs/run.md'
  commit h base "M 160000 $GITLINK docs/sub.md"
} > "$TOP/stream"
git init -q "$TOP/repo" &&
  git -C "$TOP/repo" symbolic-ref HEAD refs/heads/base &&
  git -C "$TOP/repo" fast-import --quiet < "$TOP/stream" &&
  git -C "$TOP/repo" read-tree base &&
  mkdir "$TOP/repo/docs" || { echo "FAIL short_path_test: could not build the repository"; exit 1; }

# --- Running and comparing --------------------------------------------------

# slurp <file>: the whole file in TEXT, without starting a process.
slurp() {
  TEXT=""
  _line=""
  while IFS= read -r _line; do TEXT="$TEXT$_line$NL"; done < "$1"
  TEXT="$TEXT$_line"
}

run() { # <argument of short-path.sh...>
  sh "$SCRIPT" "$@" < /dev/null > "$T/out" 2> "$T/err"
  RC=$?
}
names() { # <the input, as a format of printf>
  # shellcheck disable=SC2059
  printf "$1" > "$T/in"
  sh "$SCRIPT" names < "$T/in" > "$T/out" 2> "$T/err"
  RC=$?
}

# same <what> <got> <wanted>: a difference goes to WHY.
same() {
  [ "$2" = "$3" ] || WHY="$WHY  $1: ${2:-(nothing)}$NL  wanted: ${3:-(nothing)}$NL"
}
report() { # <case> <what differs, empty for a pass>
  if [ -z "$2" ]; then
    printf 'ok %s: %s\n' "$K" "$1"
  else
    printf 'FAIL %s: %s\n%s\n' "$K" "$1" "$2"
  fi
}

# differs <status> <stdout>: compare the whole of the last run, with nothing on
# standard error, and say in WHY what is not as expected.
differs() {
  WHY=""
  same status "$RC" "$1"
  slurp "$T/out"
  same stdout "$TEXT" "${2:+$2$NL}"
  slurp "$T/err"
  same stderr "$TEXT" ""
}
expect() { # <case> <status> <stdout>
  differs "$2" "$3"
  report "$1" "$WHY"
}
full() { expect "$1" 1 "full: $2"; } # <case> <file and why>

# failed <case> <last line on standard error, without the name of the script>
failed() {
  WHY=""
  same status "$RC" 3
  slurp "$T/out"
  same stdout "$TEXT" ""
  slurp "$T/err"
  TEXT=${TEXT%"$NL"}
  same "last line on stderr" "${TEXT##*"$NL"}" "short-path.sh: $2"
  report "$1" "$WHY"
}

# left_out <case> <file> <why>: a call of its own for one name.
left_out() {
  names "$2\n"
  full "$1, $2" "$2: $3"
}

# --- SKILL-15.1: which files qualify ----------------------------------------

group_names() {
  K=SKILL-15.1
  names 'README.md\ndocs/skills.md\ndocs/a.b/c.d.md\ndocs/installing.md\ndocs/ai-review.md\ndocs/repository-settings.md\ndocs/workflow-dependencies.md\ndocs/a b.md\ndocs/caf\303\251.md\ndocs/specs.md\ndocs/specs-old/a.md\ndocs/myskills/a.md\ndocs/my-claude.md\ndocs/sub/README.md\ndocs/sub/lifecycle.md\ndocs/sub/docs/specs/a.md\n'
  expect "N1: documents that qualify" 0 "short: 16 documents"

  left_out "N5: letter case" Skills/x.md "under Skills/"
  left_out "N5: letter case" DOCS/Adr/x.md "under DOCS/Adr/"
  left_out "N5: letter case" a/claude.md "left out by name"
  left_out "N5: letter case" Docs/Lifecycle.md "left out by name"

  for _f in scripts/x.sh docs/a.MD docs/a.md.txt docs/amd skills/x.sh; do
    left_out "N6: no document" "$_f" "not an .md file"
  done

  for _f in docs//specs/a.md /docs/specs/a.md C:/x/docs/specs/a.md; do
    left_out "N9: not in the form of git" "$_f" "not a name from the top folder"
  done

  names 'README.md\nscripts/x.sh\nskills/x.md\n'
  full "N7: the first that does not qualify" "scripts/x.sh: not an .md file"
  names 'README.md\r\ndocs/a.md\r'
  expect "N8: CRLF, and no line end at the end" 0 "short: 2 documents"
}

group_top() { # <folder...>
  K=SKILL-15.1
  for _d in "$@"; do
    left_out "N2: a left-out folder" "$_d/x.md" "under $_d/"
    left_out "N2: a left-out folder" "a/$_d/b/x.md" "under a/$_d/"
  done
}
group_folders1() { group_top skills agents commands prompts templates; }
group_folders2() { group_top vendor test tests fixtures .github; }

group_docs() {
  K=SKILL-15.1
  for _d in specs adr changes architecture; do
    left_out "N3: a folder of docs" "docs/$_d/x.md" "under docs/$_d/"
  done
  left_out "N3: the shortest folder" docs/specs/fixtures/x.md "under docs/specs/"
}

group_files() {
  K=SKILL-15.1
  for _f in CLAUDE.md a/CLAUDE.md CLAUDE.local.md a/CLAUDE.local.md AGENTS.md a/AGENTS.md \
    AGENTS.override.md GEMINI.md a/GEMINI.md SKILL.md a/SKILL.md docs/.x.md \
    docs/lifecycle.md docs/risk-assessment.md docs/documentation-model.md docs/releasing.md; do
    left_out "N4: a left-out name" "$_f" "left out by name"
  done
}

group_elsewhere1() {
  elsewhere REVIEW.md output-styles/x.md CHANGELOG.md packages/x/README.md scripts/README.md \
    scripts/sub/README.md lifecycle.md skills.md
}
group_elsewhere2() {
  elsewhere a.b/c.d.md sub/docs/a.md sub/docs/specs/a.md sub/docs/lifecycle.md docs.md \
    docs-old/a.md readme.md Docs/a.md
}
elsewhere() { # <file...>
  K=SKILL-15.1
  for _f in "$@"; do
    left_out "N10: not a place for documents" "$_f" "not README.md or under docs/"
  done
}

group_diff() {
  K=SKILL-15.1
  cd "$TOP/repo" || exit 1
  run diff base d1
  expect "D1: a document edited" 0 "short: 1 documents"
  run diff base d2
  expect "D2: edited, added and deleted" 0 "short: 3 documents"
  run diff base d3
  expect "D3: a renamed document counts twice" 0 "short: 2 documents"
  run diff base d4
  full "D4: renamed into a left-out folder" "docs/specs/a.md: under docs/specs/"
  run diff base d5
  full "D5: renamed out of a left-out folder" "skills/a.md: under skills/"
  run diff base d6
  full "D6: a script deleted" "scripts/x.sh: not an .md file"
  run diff base d7
  full "D7: a document and a script" "scripts/x.sh: not an .md file"

  # Trial break: D7 must not hold with the output of D1.
  differs 0 "short: 1 documents"
  if [ -n "$WHY" ]; then WHY=""; else WHY="  it still holds"; fi
  report "trial break: the output of D1 does not hold for D7" "$WHY"

  run diff base d8
  expect "D8: a name with an accent" 0 "short: 1 documents"
  run diff base d9
  full "D9: renamed into docs" "CHANGELOG.md: not README.md or under docs/"
  run diff base d10
  full "D10: a document elsewhere deleted" "CHANGELOG.md: not README.md or under docs/"
  cd docs || exit 1
  run diff base d7
  full "D7 from the folder docs" "scripts/x.sh: not an .md file"
}

group_list() {
  K=SKILL-15.1
  cd "$TOP/repo" || exit 1
  _all="README.md${NL}docs/a.md${NL}docs/b.md"
  run list
  expect "L1: list" 0 "$_all"
  cd docs || exit 1
  run list
  expect "L2: list from a folder" 0 "$_all"
  cd .. || exit 1
  GIT_INDEX_FILE=$T/index
  export GIT_INDEX_FILE
  git read-tree --empty || exit 1
  run list
  expect "L3: list with an empty index" 0 ""
}

# --- SKILL-15.2: in doubt the full path -------------------------------------

group_doubt() {
  K=SKILL-15.2
  names ''
  full "a: no name" "no file changed"
  names '\n'
  full "b: an empty line" "a line without a name"
  names 'README.md\n\n'
  full "b: an empty line after a name" "a line without a name"
  names '"docs/a\\tb.md"\n'
  full "c: a name escaped by git" '"docs/a\tb.md": an escaped name'
  names 'docs/a\\\\b.md\n'
  full "c: a name escaped by gh" 'docs/a\\b.md: an escaped name'
  names 'docs/a"b.md\n'
  full "c: a quote" 'docs/a"b.md: an escaped name'
  names 'docs/a\tb.md\n'
  full "d: a control character" "docs/a?b.md: an escaped name"
}

group_modes() {
  K=SKILL-15.2
  cd "$TOP/repo" || exit 1
  run diff base base
  full "a: no difference" "no file changed"
  run diff base e
  full "e: a quote in the diff" '"docs/a\"b.md": an escaped name'
  run diff base f1
  full "f: a link added" "docs/l.md: a link"
  run diff base f2
  full "f: a link made a file" "docs/link.md: a link"
  run diff base g1
  full "g: made executable" "docs/a.md: an executable file"
  run diff base g2
  full "g: an executable file deleted" "docs/run.md: an executable file"
  run diff base h
  full "h: a submodule" "docs/sub.md: not a regular file"
}

group_commits() {
  K=SKILL-15.2
  cd "$TOP/repo" || exit 1
  _zero=0000000000000000000000000000000000000000
  run diff "$_zero" base
  failed "i: an unknown base" "could not read the commit '$_zero'"
  run diff base "$_zero"
  failed "i: an unknown head" "could not read the commit '$_zero'"
  for _a in "" --stat ^base; do
    run diff "$_a" base
    failed "i: the base '$_a'" "could not read the commit '$_a'"
  done
  # Not in the design's table: git itself fails, on a commit without its tree and on
  # a broken index.
  _lost=$(printf 'tree %s\nauthor t <t> 1 +0000\ncommitter t <t> 1 +0000\n\nc\n' "$GITLINK" |
    git hash-object -t commit -w --stdin) || exit 1
  run diff base "$_lost"
  failed "git diff fails" "could not read the diff"
  echo broken > "$T/index"
  GIT_INDEX_FILE=$T/index
  export GIT_INDEX_FILE
  run list
  failed "git ls-files fails" "could not read the tracked files"
  unset GIT_INDEX_FILE
  cd "$T" || exit 1
  run diff HEAD HEAD
  failed "j: diff outside a repository" "not in a git repository"
  run list
  failed "j: list outside a repository" "not in a git repository"
}

group_broken() {
  K=SKILL-15.2
  mkdir "$T/fails" "$T/silent" "$T/alone"
  printf '#!/bin/sh\nexit 1\n' > "$T/fails/awk"
  printf '#!/bin/sh\nexit 0\n' > "$T/silent/awk"
  chmod 755 "$T/fails/awk" "$T/silent/awk"
  _path=$PATH
  PATH="$T/fails:$_path"
  names 'README.md\n'
  failed "k: awk fails" "the rules did not run"
  PATH="$T/silent:$_path"
  names 'README.md\n'
  failed "k: awk does nothing" "the rules did not run"
  PATH=$_path

  cp "$SCRIPT" "$T/alone/short-path.sh"
  _script=$SCRIPT
  SCRIPT=$T/alone/short-path.sh
  names 'README.md\n'
  failed "m: no lib.sh" "lib.sh not found next to the script"
  SCRIPT=$_script
}

group_usage() {
  K=SKILL-15.2
  cd "$TOP/repo" || exit 1
  awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$SCRIPT" > "$T/header"
  slurp "$T/header"
  _header=$TEXT
  usage_error() { # <argument...>
    run "$@"
    WHY=""
    same status "$RC" 2
    slurp "$T/out"
    same stdout "$TEXT" ""
    slurp "$T/err"
    same stderr "$TEXT" "$_header"
    case $_header in *'short-path.sh diff <base> <head>'*) ;; *) WHY="$WHY  the header has no usage" ;; esac
    report "l: usage error: '$*'" "$WHY"
  }
  usage_error
  usage_error other
  usage_error diff base
  usage_error diff base base x
  usage_error names x
  usage_error list x
}

# --- Run the groups ---------------------------------------------------------

GROUPS_="names folders1 folders2 docs files elsewhere1 elsewhere2 diff list doubt modes commits broken usage"
for _g in $GROUPS_; do
  (
    trap - EXIT
    T=$TOP/$_g
    mkdir "$T" && cd "$T" || exit 1
    "group_$_g"
    echo done > "$T/done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g/done" ] || echo "FAIL short_path_test: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(($(grep -c '^ok ' "$TOP/all")))
FAIL=$(($(grep -c '^FAIL ' "$TOP/all")))
echo "short_path_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
