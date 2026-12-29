#!/usr/bin/env sh
# Make and remove a fixture for /gimli:merge: an issue at stage:merge and a
# ready pull request that meets every Review exit criterion.
#
#   merge_fixture.sh make <name> [--tier <tier>] [--adr] [--base <branch>]
#   merge_fixture.sh clean <name>
#
# <name> is lowercase letters, digits and hyphens. <tier> is low (the
# default), medium, high or critical. With --adr the pull request adds
# docs/adr/0099-fixture-<name>.md, else docs/fixture-<name>.md.
#
# make pushes two branches: the base, fixture/base-<name> by default, which is
# origin/main without .github/workflows/, so that no AI review and no CI
# starts; and fixture/<name> with one commit on it. An existing base that this
# script made is used as it is, so fixtures can share one. A base must start
# with fixture/, so main is refused. It changes no worktree.
#
# clean closes the open pull request and issue of <name>, and deletes its
# branch, and the base when no open pull request targets it. It touches only
# what has both the name and the marker that make writes, and says what it
# leaves. A second run finds nothing to do.
#
# Run it inside a clone of the repository. Exits 1 when something is there
# already or may not be touched, 2 on a usage error before any write, and
# otherwise with the status of the command that failed.
# See scripts/README.md, "Merge fixtures"; merge_fixture_test.sh tests this.

set -eu

SCRIPTS=$(cd "$(dirname "$0")/.." && pwd)
. "$SCRIPTS/lib.sh"

die() { echo "$PROG: $1" >&2; exit "${2:-1}"; }

[ $# -ge 2 ] || usage >&2
CMD=$1
NAME=$2
shift 2
case $NAME in
  ''|-*|*[!a-z0-9-]*|base-*) die "a name is lowercase letters, digits and hyphens, and does not start with 'base-'; got '$NAME'" 2 ;;
esac
TIER=low
ADR=''
BASE=fixture/base-$NAME
case $CMD in
  make)
    while [ $# -gt 0 ]; do
      case $1 in
        --tier) [ $# -ge 2 ] || usage >&2; TIER=$2; shift 2 ;;
        --base) [ $# -ge 2 ] || usage >&2; BASE=$2; shift 2 ;;
        --adr) ADR=1; shift ;;
        *) usage >&2 ;;
      esac
    done ;;
  clean) [ $# -eq 0 ] || usage >&2 ;;
  *) usage >&2 ;;
esac
in_list "$TIER" "low medium high critical" || die "unknown tier '$TIER'" 2
case $BASE in
  fixture/base-?*) ;;
  *) die "a fixture never targets '$BASE'; a base starts with fixture/base-" 2 ;;
esac
git check-ref-format "refs/heads/$BASE" || die "'$BASE' is not a branch name" 2

HEAD_BRANCH=fixture/$NAME
TITLE="[Fixture] $NAME"
MARK="Merge-Fixture: $NAME"
BASE_MARK="Merge-Fixture-Base: $BASE"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
trap 'exit 1' HUP INT TERM

# tip <branch>: its commit on origin, or nothing. A failed read stops the run.
tip() {
  git ls-remote origin "refs/heads/$1" > "$T/tip"
  cut -f1 < "$T/tip"
}

# marked <commit> <marker>: the commit, or one before it that main does not
# have, holds the marker line. The base's tip is a merge commit after a merge.
marked() {
  git fetch -q origin "$1" main
  git log --format=%B "$1" --not origin/main | tr -d '\r' | grep -qxF -- "$2"
}

# commit <parent> <marker> <subject>: a commit of the index in GIT_INDEX_FILE.
commit() {
  _tree=$(git write-tree)
  printf '%s\n\n%s\n' "$3" "$2" | git commit-tree "$_tree" -p "$1"
}

make() {
  [ -z "$(tip "$HEAD_BRANCH")" ] || die "$HEAD_BRANCH is there already; run: $PROG clean $NAME"
  git fetch -q origin main
  GIT_INDEX_FILE=$T/index
  export GIT_INDEX_FILE

  _base=$(tip "$BASE")
  if [ -z "$_base" ]; then
    git read-tree origin/main
    git ls-files -z -- .github/workflows > "$T/drop"
    git update-index --force-remove -z --stdin < "$T/drop"
    _base=$(commit origin/main "$BASE_MARK" "Set up the fixture base")
    git push -q origin "$_base:refs/heads/$BASE"
  else
    marked "$_base" "$BASE_MARK" || die "$BASE is there and this script did not make it"
  fi

  if [ -n "$ADR" ]; then
    _file=docs/adr/0099-fixture-$NAME.md
    _what="the ADR 0099"
  else
    _file=docs/fixture-$NAME.md
    _what="one document"
  fi
  printf '# Fixture %s\n\nA page to test the Merge stage with. It is never merged into `main`.\n' "$NAME" > "$T/page"
  _blob=$(git hash-object -w --no-filters "$T/page")
  git read-tree "$_base"
  git update-index --add --cacheinfo "100644,$_blob,$_file"
  _head=$(commit "$_base" "$MARK" "Add the fixture page $NAME")
  git push -q origin "$_head:refs/heads/$HEAD_BRANCH"

  cat > "$T/issue" <<BODY
A fixture for \`/gimli:merge\`, made by \`scripts/tests/merge_fixture.sh\`. It is no real work.

### Acceptance criteria

- [ ] AC1: \`$_file\` is on \`$BASE\`.

$MARK
BODY
  _url=$(gh issue create --title "$TITLE" --body-file "$T/issue")
  _issue=${_url##*/}
  require_number "$_issue"
  echo "issue: $_url"
  cat > "$T/pr" <<BODY
## Summary

A fixture for \`/gimli:merge\` that adds $_what. It targets \`$BASE\`, never \`main\`.

Closes #$_issue

## Documentation

- \`$_file\`: new.

$MARK
BODY
  _url=$(gh pr create --base "$BASE" --head "$HEAD_BRANCH" --title "$TITLE" --body-file "$T/pr")
  _pr=${_url##*/}
  require_number "$_pr"
  echo "pull request: $_url"

  sh "$SCRIPTS/risk.sh" "$_issue" "$TIER" "Fixture."
  sh "$SCRIPTS/risk.sh" "$_pr" "$TIER" "Fixture."
  printf '## AI review\n\nHead: %s. A fixture: this comment stands in for the review.\n\nNo findings.\n' "$_head" > "$T/review"
  case $TIER in
    medium|high|critical) printf '\nRound 2: local review, whole diff.\n' >> "$T/review" ;;
  esac
  gh pr comment "$_pr" --body-file "$T/review" > /dev/null
  sh "$SCRIPTS/stage.sh" "$_issue" merge "Fixture."
  echo "run: /gimli:merge $_issue"
  echo "then: $PROG clean $NAME"
}

# drop <branch> <marker>: delete the branch from origin when it has the marker.
drop() {
  _tip=$(tip "$1")
  [ -n "$_tip" ] || return 0
  if ! marked "$_tip" "$2"; then
    echo "left: branch $1, without the marker"
    LEFT=1
    return 0
  fi
  # The lease keeps a branch that moved since it was read.
  git push -q --force-with-lease="refs/heads/$1:$_tip" origin ":refs/heads/$1"
  echo "deleted: branch $1"
}

# close_all <issue|pr> <filter>: close each open one the filter marks "ours";
# say which only looks like it.
close_all() {
  while read -r _whose _number; do
    if [ "$_whose" != ours ]; then
      echo "left: $1 #$_number, without the marker"
      LEFT=1
    elif [ "$1" = pr ]; then
      gh pr close "$_number" > /dev/null
      echo "closed: pr #$_number"
    else
      sh "$SCRIPTS/stage.sh" "$_number" close "Fixture removed." > /dev/null
      echo "closed: issue #$_number"
    fi
  done < "$T/list"
}

clean() {
  LEFT=''
  _ours='if (.body | gsub("\r"; "") | split("\n") | any(. == "'$MARK'")) then "ours" else "other" end'
  gh pr list --state all --head "$HEAD_BRANCH" --limit 100 --json number,state,body,baseRefName \
    --jq ".[] | select(.baseRefName | startswith(\"fixture/base-\")) | [$_ours, .number, .state, .baseRefName] | join(\" \")" \
    | tr -d '\r' > "$T/prs"
  gh issue list --state open --limit 1000 --json number,title,body \
    --jq ".[] | select(.title == \"$TITLE\") | [$_ours, .number] | join(\" \")" | tr -d '\r' > "$T/issues"

  # The bases of this fixture's own pull requests, and the default one, in
  # case make stopped before the pull request.
  _bases=$({ echo "$BASE"; awk '$1 == "ours" { print $4 }' "$T/prs"; } | sort -u)
  awk '$3 == "OPEN" { print $1, $2 }' "$T/prs" > "$T/list"
  close_all pr
  cat "$T/issues" > "$T/list"
  close_all issue
  drop "$HEAD_BRANCH" "$MARK"
  for _b in $_bases; do
    _open=$(gh pr list --state open --base "$_b" --json number --jq length)
    if [ "$_open" -gt 0 ]; then
      echo "left: branch $_b, the base of another open pull request"
    else
      drop "$_b" "Merge-Fixture-Base: $_b"
    fi
  done
  [ -z "$LEFT" ]
}

"$CMD"
