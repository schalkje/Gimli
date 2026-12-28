#!/usr/bin/env sh
# Say whether the branch of this worktree conflicts with its base branch.
#
#   conflicts.sh <base>
#
# <base> is a branch name on origin, without "origin/". Run it in the change's
# worktree. It fetches origin/<base> and merges it with HEAD in memory: it
# changes no file, index entry or ref but origin/<base>.
#
# Exit 0: no conflict, nothing printed. Exit 1: a conflict; one line names the
# files, the first 20 and how many more, or for a conflict of folders what git says, and each ADR the branch adds whose number the base has with another
# file name. The characters that a double-quoted shell argument reads, the
# at-sign and control characters are printed as "?" in names. Exit 2:
# usage error. Exit 3: git failed, the fetch failed, or git has no
# "merge-tree --write-tree" (2.38 or later); the reason is on standard error.
# See scripts/README.md; the test is scripts/tests/conflicts_test.sh.

# No set -e: every exit here is explicit, so a stray failure can never
# surface as exit 1 and be read as a conflict.
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "conflicts.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

[ $# -eq 1 ] || usage >&2
BASE=$1
case $BASE in
  ''|-*) usage >&2 ;;
esac

# Bytes, not characters: file names are compared and replaced as git has them.
LC_ALL=C
# The base in a printed line is as safe as a file name.
SHOWN=$(printf '%s' "$BASE" | tr '"\\$@`' '?????')
export LC_ALL SHOWN

NL='
'
REF=refs/remotes/origin/$BASE

fail() {
  echo "conflicts.sh: $1" >&2
  exit 3
}

# listed <command...>: the NUL-ended names the command prints, one per line,
# then its exit status on a last line. A control character in a name becomes
# "?", so that a name stays on its line.
listed() {
  { "$@"; printf '%s\000' "$?"; } | tr '\001-\037\177' '?' | tr '\000' '\n'
}

# The awk programs stand here, not inside $( ), which bash 3.2 misreads.

# The file names, made safe for a double-quoted argument and joined. At most 20,
# as the line becomes one argument and part of a comment.
JOIN='
{ gsub(/["\\$@`]/, "?") }
NR <= 20 { printf "%s%s", sep, $0; sep = ", " }
END { if (NR > 20) printf " and %d more", NR - 20 }'

# The first conflict git describes, as safe as the names.
FIRST='
/^CONFLICT/ && !seen { seen = 1; gsub(/["\\$@`]/, "?"); print substr($0, 1, 500) }'

# Lines "D <path>" for the files the branch deleted or renamed, "B <path>" for
# the files of the base, then "A <path>" for the new names on the branch, each in
# byte order: a sentence for each added ADR whose number another file has. An ADR
# that the branch renamed keeps its number.
TAKEN='
{ tag = substr($0, 1, 1); path = substr($0, 3) }
path !~ /^docs\/adr\/[0-9][0-9][0-9][0-9]-[^\/]*\.md$/ { next }
{ n = substr(path, 10, 4) }
tag == "D" { gone[path] = 1; kept[n] = 1; next }
tag == "B" {
  if (path in gone) next
  if (!(n in first)) first[n] = path
  else if (!(n in second)) second[n] = path
  next
}
n in kept { next }
n in first {
  other = first[n]
  if (other == path) { if (!(n in second)) next; other = second[n] }
  gsub(/["\\$@`]/, "?", other)
  printf " ADR number %s is taken on %s by %s.", n, ENVIRON["SHOWN"], other
}'

# Paths from the repository root, also when run in a subfolder.
TOP=$(git rev-parse --show-toplevel) || fail "not in a git worktree."
cd "$TOP" || fail "not in a git worktree."

# The name is checked first: a "*" would fetch more than the base.
git check-ref-format "refs/heads/$BASE" \
  && GIT_TERMINAL_PROMPT=0 git fetch -q --no-tags --no-recurse-submodules origin \
    "+refs/heads/$BASE:$REF" < /dev/null > /dev/null \
  || fail "cannot fetch origin/$BASE."

# GitHub uses no merge driver of a .gitattributes file, such as merge=union, so
# none is used here: the attributes come from an empty tree (git 2.41 or later).
GIT_ATTR_SOURCE=$(git hash-object -t tree /dev/null) || fail "git hash-object failed."
export GIT_ATTR_SOURCE

# Git's own defaults, whatever the user's settings are; only the attributes in
# .git/info/attributes of this clone still count.
merge_tree() {
  git -c merge.renames=true -c diff.renames=true -c merge.directoryRenames=conflict \
    -c merge.default=text -c core.attributesFile= merge-tree "$@"
}

# Output: the tree, then the conflicted files.
MERGE=$(listed merge_tree --write-tree --name-only --no-messages -z HEAD "$REF")
case ${MERGE##*"$NL"} in
  0) exit 0 ;;
  1) ;;
  *) fail "git merge-tree failed; --write-tree needs git 2.38 or later." ;;
esac
FILES=$(printf '%s\n' "$MERGE" | sed '1d;$d' | awk "$JOIN")
if [ -z "$FILES" ]; then
  # A conflict of folders has no file of its own.
  FILES="no single file: $(merge_tree --write-tree --messages HEAD "$REF" | tr '\001-\011\013-\037\177' '?' | awk "$FIRST")"
fi

MB=$(git merge-base HEAD "$REF") || fail "git merge-base failed."
ADDED=$(listed git diff -z --no-renames --name-only --diff-filter=A "$MB" HEAD)
GONE=$(listed git diff -z --no-renames --name-only --diff-filter=D "$MB" HEAD)
THERE=$(listed git ls-tree -z --name-only "$REF" -- docs/adr/)
[ "${ADDED##*"$NL"}" = 0 ] && [ "${GONE##*"$NL"}" = 0 ] && [ "${THERE##*"$NL"}" = 0 ] \
  || fail "cannot list the ADR files."
ADRS=$({
  printf '%s\n' "$GONE" | sed '$d;s/^/D /'
  printf '%s\n' "$THERE" | sed '$d;s/^/B /'
  printf '%s\n' "$ADDED" | sed '$d;s/^/A /'
} | awk "$TAKEN")

printf '%s\n' "the pull request conflicts with $SHOWN in $FILES.$ADRS"
exit 1
