#!/usr/bin/env sh
# Test conflicts.sh, which says whether a branch conflicts with its base.
#
#   sh scripts/tests/conflicts_test.sh
#
# Each case is a pair of small git repositories in a temporary directory: src,
# the remote, and work, a clone on feature/x. "b" commits in work and "m"
# commits on main in src after the clone, so only a script that fetches sees
# it. No network and no gh is used. The scenarios are about the skills, so the
# lines name no ID. CONFLICTS_SH names another script to test. Prints one line
# per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=${CONFLICTS_SH:-$HERE/../conflicts.sh}
case $SCRIPT in
  /*|?:*) ;;
  *) SCRIPT=$PWD/$SCRIPT ;;
esac

TOP=$(mktemp -d) || exit 1
trap 'rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM

GIT_CONFIG_GLOBAL=$TOP/gitconfig
GIT_CONFIG_NOSYSTEM=1
GIT_CEILING_DIRECTORIES=$TOP
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM GIT_CEILING_DIRECTORIES
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n' > "$TOP/gitconfig"
REAL_GIT=$(command -v git)
export REAL_GIT

# The repositories every case starts from.
template() {
  git init -q "$TOP/tpl/src" &&
    mkdir -p "$TOP/tpl/src/docs/guide" "$TOP/tpl/src/docs/adr" &&
    for _f in a.txt b.txt Z.txt 'with space.txt' docs/guide/x.md docs/adr/0001-first.md; do
      printf '%s\n' 1 2 3 4 5 6 7 8 9 > "$TOP/tpl/src/$_f" || return 1
    done &&
    git -C "$TOP/tpl/src" add -A &&
    git -C "$TOP/tpl/src" commit -q -m base &&
    git clone -q "$TOP/tpl/src" "$TOP/tpl/work" &&
    git -C "$TOP/tpl/work" switch -q -c feature/x
}
template || { echo "FAIL conflicts: the fixture could not be made"; exit 1; }

# Fixtures. C is the folder of the case.

new() { # <folder>
  C=$TOP/$1
  mkdir "$C"
  cp -R "$TOP/tpl/src" "$TOP/tpl/work" "$C/"
  git -C "$C/work" remote set-url origin "$C/src"
}

line() { # <repository> <file> <number> <text>
  sed "$3s/.*/$4/" "$C/$1/$2" > "$C/line"
  cat "$C/line" > "$C/$1/$2"
}
add() { # <repository> <path> <text>
  case $2 in
    */*) mkdir -p "$C/$1/${2%/*}" ;;
  esac
  printf '%s\n' "$3" > "$C/$1/$2"
}
commit() { # <repository>
  git -C "$C/$1" add -A
  git -C "$C/$1" commit -q -m change
}
b() { commit work; }
m() { commit src; }
# Both sides change line 5 of a.txt. Not committed, so a case can add to it.
clash() {
  line work a.txt 5 mine
  line src a.txt 5 theirs
}
adr() { add "$1" "docs/adr/$2.md" "$2 in $1"; }

# Running and judging.

run() { # <folder to run in> <argument>...
  _dir=$1
  shift
  RC=0
  (cd "$_dir" && sh "$SCRIPT" "$@") > "$C/out" 2> "$C/err" || RC=$?
}

report() { # <case> <0 if it holds>
  if [ "$2" -eq 0 ]; then
    echo "ok conflicts: $1"
  else
    echo "FAIL conflicts: $1"
    echo "  status $RC, output: $(cat "$C/out")"
    echo "  errors: $(cat "$C/err")"
  fi
}

# fetched: origin/main of work is main of src.
fetched() {
  _here=$(git -C "$C/work" rev-parse refs/remotes/origin/main)
  _there=$(git -C "$C/src" rev-parse refs/heads/main)
  [ "$_here" = "$_there" ]
}

none() { # <case>
  run "$C/work" main
  _r=1
  if [ "$RC" -eq 0 ] && [ ! -s "$C/out" ] && [ ! -s "$C/err" ] && fetched; then _r=0; fi
  report "$1" $_r
}

# conflict <case> <line> [<folder> [<base>]]: exit 1 and exactly that line.
conflict() {
  run "${3:-$C/work}" "${4:-main}"
  printf '%s\n' "$2" > "$C/want"
  _r=1
  if [ "$RC" -eq 1 ] && cmp -s "$C/want" "$C/out" && [ ! -s "$C/err" ]; then _r=0; fi
  report "$1" $_r
}

# failure <case> <line of standard error> <folder> <argument>
failure() {
  run "$3" "$4"
  _r=1
  if [ "$RC" -eq 3 ] && [ ! -s "$C/out" ] && grep -q -x -F -- "$2" "$C/err"; then _r=0; fi
  report "$1" $_r
}

usage_case() { # <case> <argument>...
  _what=$1
  shift
  run "$C/work" "$@"
  _r=1
  if [ "$RC" -eq 2 ] && [ ! -s "$C/out" ] && grep -q -F -- 'conflicts.sh <base>' "$C/err"; then _r=0; fi
  report "$_what" $_r
}

P='the pull request conflicts with main in'
TAKEN='is taken on main by docs/adr'

# The cases, in groups that run side by side.

group_none() {
  new N1; line work a.txt 5 mine; b
  none "N1 a change on the branch only"

  new N2; line work a.txt 5 mine; b; line src b.txt 5 theirs; m
  none "N2 a branch that is only behind"

  new N3; line work a.txt 1 mine; b; line src a.txt 9 theirs; m
  none "N3 changes of one file that merge cleanly"

  new N4; line work a.txt 5 same; b; line src a.txt 5 same; m
  none "N4 the same change on both sides"

  new N5; line src a.txt 5 theirs; m
  line work a.txt 5 uncommitted
  cat "$C/work/a.txt" > "$C/kept"
  none "N5 an uncommitted change is not compared"
  _r=0
  cmp -s "$C/kept" "$C/work/a.txt" || _r=1
  report "N5 the uncommitted file is unchanged" $_r
}

group_files() {
  new C1; clash; b; m
  conflict "C1 a conflict in one file" "$P a.txt."

  new C2; clash; line work Z.txt 5 mine; line src Z.txt 5 theirs; b; m
  conflict "C2 two files, in byte order" "$P Z.txt, a.txt."

  new C3; line work 'with space.txt' 5 mine; b; line src 'with space.txt' 5 theirs; m
  conflict "C3 a path with a space" "$P with space.txt."

  new C4
  _name=$(printf 'caf\303\251.txt')
  add work "$_name" mine; b; add src "$_name" theirs; m
  conflict "C4 a name that is not ASCII, not quoted" "$P $_name."

  new C5; line work b.txt 5 mine; b; rm "$C/src/b.txt"; m
  conflict "C5 a file the base deleted" "$P b.txt."

  new C6; rm "$C/work/b.txt"; b; line src b.txt 5 theirs; m
  conflict "C6 a file the branch deleted" "$P b.txt."
}

group_names() {
  new C7
  line work docs/guide/x.md 5 mine; adr work 0002-mine; b
  line src docs/guide/x.md 5 theirs; adr src 0002-theirs; m
  conflict "C7 paths from the root when run in a subfolder" \
    "$P docs/guide/x.md. ADR number 0002 $TAKEN/0002-theirs.md." "$C/work/docs/guide"

  new C8
  git -C "$C/src" switch -q -c release/1.x
  line src a.txt 5 theirs; m
  git -C "$C/src" switch -q main
  git -C "$C/work" config remote.origin.fetch '+refs/heads/main:refs/remotes/origin/main'
  line work a.txt 5 mine; b
  conflict "C8 a base with a slash, in a narrow clone" \
    "the pull request conflicts with release/1.x in a.txt." "$C/work" release/1.x

  new C9
  _name='docs/$(id) @x.md'
  add work "$_name" mine; b; add src "$_name" theirs; m
  conflict "C9 a name a shell would read is printed with ?" "$P docs/?(id) ?x.md."
}

group_adr() {
  new A1; clash; adr work 0002-mine; adr src 0002-theirs; b; m
  conflict "A1 an ADR number that is taken" "$P a.txt. ADR number 0002 $TAKEN/0002-theirs.md."

  new A2; adr work 0002-mine; b; adr src 0002-theirs; m
  none "A2 a taken ADR number without a conflict"

  new A3; clash
  adr work 0003-mine; adr work 0002-mine
  adr src 0002-theirs; adr src 0002-zz; adr src 0003-theirs
  b; m
  conflict "A3 two taken numbers, in number order, the first name" \
    "$P a.txt. ADR number 0002 $TAKEN/0002-theirs.md. ADR number 0003 $TAKEN/0003-theirs.md."

  new A4; clash; adr work 0002-mine; adr src 0003-theirs; b; m
  conflict "A4 an ADR number that is free" "$P a.txt."

  new A5; adr work 0002-same; b; adr src 0002-same; m
  conflict "A5 the same ADR file on both sides" "$P docs/adr/0002-same.md."

  new A6; clash
  git -C "$C/work" mv docs/adr/0001-first.md docs/adr/0001-renamed.md
  b; m
  conflict "A6 a renamed ADR keeps its number" "$P a.txt."

  new A9; clash
  git -C "$C/work" mv docs/adr/0001-first.md docs/adr/0001-mine.md
  git -C "$C/src" mv docs/adr/0001-first.md docs/adr/0001-theirs.md
  b; m
  run "$C/work" main
  _r=1
  if [ "$RC" -eq 1 ] && ! grep -q 'ADR number' "$C/out"; then _r=0; fi
  report "A9 one ADR renamed on both sides" $_r

  new R1; line work a.txt 5 mine; b; git -C "$C/src" mv a.txt moved.txt; m
  git -C "$C/work" config diff.renames false
  none "R1 a rename on the base, with renames off in the settings"

  new A8; clash
  mkdir -p "$C/work/docs/adr"
  git -C "$C/work" mv docs/guide/x.md docs/adr/0002-mine.md
  adr src 0002-theirs
  b; m
  conflict "A8 a file moved in as an ADR" "$P a.txt. ADR number 0002 $TAKEN/0002-theirs.md."

  new G1; clash
  add work .gitattributes '*.txt merge=union'
  b; m
  conflict "G1 a merge driver that GitHub does not use" "$P a.txt."

  new G5; clash; b; m
  git -C "$C/work" config merge.default union
  conflict "G5 a merge driver in the settings" "$P a.txt."

  new G3
  _i=10
  while [ "$_i" -lt 35 ]; do add work "many/$_i.txt" mine; add src "many/$_i.txt" theirs; _i=$((_i + 1)); done
  b; m
  conflict "G3 many files" "$P many/10.txt, many/11.txt, many/12.txt, many/13.txt, many/14.txt, many/15.txt, many/16.txt, many/17.txt, many/18.txt, many/19.txt, many/20.txt, many/21.txt, many/22.txt, many/23.txt, many/24.txt, many/25.txt, many/26.txt, many/27.txt, many/28.txt, many/29.txt and 5 more."

  new G4
  for _i in 1 2 3 4; do add src "d/$_i.txt" "file $_i"; done; m
  git -C "$C/work" pull -q origin main
  add work d/new.txt new; b
  mkdir "$C/src/x" "$C/src/y"
  git -C "$C/src" mv d/1.txt d/2.txt x/; git -C "$C/src" mv d/3.txt d/4.txt y/; m
  run "$C/work" main
  _r=1
  if [ "$RC" -eq 1 ] && grep -q '^the pull request conflicts with main in no single file: CONFLICT (directory rename split)' "$C/out"; then _r=0; fi
  report "G4 a conflict of folders" $_r

  new G2; clash; b
  git -C "$C/src" switch -q -c 'rel$(id)'
  m
  conflict "G2 a base whose name a shell would read" 'the pull request conflicts with rel?(id) in a.txt.' "$C/work" 'rel$(id)'

  new A7; clash; adr work 0001-second; b; m
  conflict "A7 a number the base had before the branch" \
    "$P a.txt. ADR number 0001 $TAKEN/0001-first.md."
}

# Everything that must not change, in the linked worktree of W1.
state() {
  (
    cd "$C/wt" || exit 1
    git symbolic-ref HEAD
    git rev-parse HEAD
    git ls-files -s
    git status --porcelain
    for _f in a.txt b.txt Z.txt new.txt; do
      echo "== $_f"
      cat "$_f"
    done
    git for-each-ref | grep -v -E 'refs/remotes/origin/(main|HEAD)$'
    if git rev-parse -q --verify MERGE_HEAD > /dev/null; then echo MERGE_HEAD; fi
  )
}

group_unchanged() {
  new W1; clash; b; m
  git -C "$C/work" switch -q main
  git -C "$C/work" worktree add -q "$C/wt" feature/x
  line wt b.txt 3 staged
  git -C "$C/wt" add b.txt
  line wt Z.txt 3 unstaged
  add wt new.txt untracked
  git -C "$C/src" tag v1
  git -C "$C/src" branch other
  state > "$C/before"
  conflict "W1 a conflict found in a linked worktree" "$P a.txt." "$C/wt"
  state > "$C/after"
  _r=0
  cmp -s "$C/before" "$C/after" || _r=1
  report "W1 HEAD, index, files and refs are unchanged" $_r
  if [ $_r -ne 0 ]; then diff "$C/before" "$C/after" || :; fi
  _r=0
  fetched || _r=1
  report "W1 origin/main is fetched" $_r
}

group_failures() {
  new E1
  usage_case "E1 no argument"
  usage_case "E1 two arguments" main x
  usage_case "E1 an empty argument" ""
  usage_case "E1 an argument that starts with -" --x

  new E2
  failure "E2 a base that does not exist" "conflicts.sh: cannot fetch origin/nope." \
    "$C/work" nope

  new E3
  git -C "$C/src" branch old
  git -C "$C/work" fetch -q
  git -C "$C/src" branch -q -D old
  git -C "$C/work" rev-parse -q --verify refs/remotes/origin/old > /dev/null
  failure "E3 no answer from an older origin/<base>" "conflicts.sh: cannot fetch origin/old." \
    "$C/work" old

  new E4
  mkdir "$TOP/plain"
  failure "E4 not in a git worktree" "conflicts.sh: not in a git worktree." "$TOP/plain" main

  new E5; clash; b; m
  mkdir "$C/bin"
  cat > "$C/bin/git" <<'STUB'
#!/bin/sh
for a in "$@"; do
  if [ "$a" = merge-tree ]; then
    echo "usage: git merge-tree <base-tree> <branch1> <branch2>" >&2
    exit 129
  fi
done
exec "$REAL_GIT" "$@"
STUB
  chmod 755 "$C/bin/git"
  PATH="$C/bin:$PATH"
  failure "E5 a git without --write-tree" \
    "conflicts.sh: git merge-tree failed; --write-tree needs git 2.38 or later." "$C/work" main
}

# At most six at once. A fixture step that fails stops its group.
GROUPS_="none files names adr unchanged failures"
for _g in $GROUPS_; do
  (
    set -e
    group_$_g
    : > "$TOP/$_g.done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g.done" ] || echo "FAIL conflicts: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(($(grep -c '^ok ' "$TOP/all")))
FAIL=$(($(grep -c '^FAIL ' "$TOP/all")))
echo "conflicts_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
