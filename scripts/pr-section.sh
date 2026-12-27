#!/usr/bin/env sh
# Print or replace the content of one section of a pull request body.
#
#   pr-section.sh <pr> "<heading>"          print the section's content
#   pr-section.sh <pr> "<heading>" <file>   replace it with the file's text
#
# <heading> is the whole heading line, such as "## Test output". The heading,
# the HTML comment right under it and every byte outside the section stay the
# same. After the write the body is read back; when anything outside the
# section differs, the old body is restored.
# Exit 0: done, or nothing to change. Exit 1: refused, nothing written.
# Exit 2: usage error, or the text holds the at-sign followed by claude.
# Exit 3: gh failed. Exit 4: the body read back differently and was restored.
# See scripts/README.md.

# No set -e: every exit is explicit, so each status keeps its meaning.
set -u

LIB="$(dirname "$0")/lib.sh"
[ -r "$LIB" ] || { echo "pr-section.sh: lib.sh not found next to the script" >&2; exit 3; }
. "$LIB"

[ $# -eq 2 ] || [ $# -eq 3 ] || usage
PR=$1
HEADING=$2
FILE=${3-}
require_number "$PR"
case "$HEADING" in
  '## '?*) ;;
  *) echo "$PROG: the heading must be a level-2 heading, such as '## Test output'" >&2; exit 2 ;;
esac
if [ $# -eq 3 ]; then
  if [ ! -f "$FILE" ] || [ ! -r "$FILE" ]; then
    echo "$PROG: cannot read the file $FILE" >&2
    exit 2
  fi
  if ! grep -q '[^[:space:]]' "$FILE"; then
    echo "$PROG: the file $FILE holds no text; write None for a section with nothing to say" >&2
    exit 2
  fi
  _at='@'
  if grep -qi "${_at}claude" "$FILE"; then
    echo "$PROG: the text contains the at-sign followed by claude, which starts the claude.yml workflow; reword it." >&2
    exit 2
  fi
fi

W=$(mktemp -d) || exit 3
trap 'rm -rf "$W"' EXIT
trap 'exit 3' HUP INT TERM

# The body as gh prints it: the body and one line break more. So every line in
# the file ends with a line break, and a body that ends with one itself has an
# empty last line there.
read_body() { gh pr view "$PR" --json body --jq .body > "$1"; }
send() { gh pr edit "$PR" --body-file "$1" > /dev/null; }

# The section is lines B+1 to E of the body: B is the heading, or the last line
# of the comment right under it, and E the last line of the content. The empty
# lines after the content belong to what follows. BINMODE keeps the carriage
# returns, which awk on Windows would drop; other systems ignore it.
cat > "$W/section.awk" <<'AWK'
function load(file, L,   n, line) {
  while ((getline line < file) > 0) L[++n] = line
  close(file)
  return n + 0
}
function bare(line) { sub(/[ \t\r]+$/, "", line); return line }
# cut(L, n): sets B and E, and returns how often the heading is there. The
# section ends at the next level-2 heading, at the attribution lines or at the
# end; a line in a code fence is none of these.
function cut(L, n,   i, j, line, mark, fence, found, top) {
  B = 0; E = 0; top = 0
  for (i = 1; i <= n; i++) {
    line = bare(L[i])
    mark = line
    sub(/^ ? ? ?/, "", mark)
    if (fence != "") {
      if (index(mark, fence) == 1 && mark ~ /^(`+|~+)$/) fence = ""
      continue
    }
    if (mark ~ /^(```|~~~)/) {
      match(mark, /^(`+|~+)/)
      # Backticks after it on the same line make it inline code.
      if (substr(mark, 1, 1) == "~" || !index(substr(mark, RLENGTH + 1), "`"))
        fence = substr(mark, 1, RLENGTH)
      continue
    }
    if (line !~ /^## / && !index(line, "Generated with [Claude Code]")) continue
    if (found && !E) E = i - 1
    if (line == want && ++found == 1) {
      B = i
      for (j = i + 1; j <= n && bare(L[j]) == ""; j++) ;
      if (j <= n && L[j] ~ /^<!--/) {
        while (j <= n && !index(L[j], "-->")) j++
        if (j <= n) { B = j; i = j }
      }
    }
  }
  if (found && !E) E = n
  while (E > B && bare(L[E]) == "") E--
  return found + 0
}
# save(L, n, file, whole): with whole, as gh prints it; else the body itself.
function save(L, n, file, whole,   i) {
  printf "" > file
  for (i = 1; i <= n; i++) printf "%s%s", L[i], (whole || i < n ? "\n" : "") > file
  close(file)
}
function same(A, a, C, c, len,   i) {
  for (i = 0; i < len; i++) if (A[a + i] "" != C[c + i] "") return 0
  return 1
}
BEGIN {
  want = bare(ENVIRON["PS_HEADING"])
  dir = ENVIRON["PS_DIR"]
  if (mode == "check") {
    # Is everything outside the section in the body read back as it was sent?
    n = load(dir "/new", N); cut(N, n); b = B; e = E
    k = load(dir "/back", K)
    if (cut(K, k) != 1 || B != b || k - E != n - e) exit 1
    exit !(same(N, 1, K, 1, b) && same(N, e + 1, K, E + 1, n - e))
  }
  n = load(dir "/old", O)
  found = cut(O, n)
  if (found != 1) exit (found ? 12 : 11)
  if (mode == "print") {
    for (i = B + 1; i <= E && bare(O[i]) == ""; i++) ;
    for (; i <= E; i++) { sub(/\r$/, "", O[i]); print O[i] }
    exit 0
  }
  b = B; e = E
  cr = (O[1] ~ /\r$/) ? "\r" : ""
  t = load(ENVIRON["PS_FILE"], T)
  while (t && bare(T[t]) == "") t--
  for (i = 1; i <= t && bare(T[i]) == ""; i++) ;
  for (m = 1; m <= b; m++) N[m] = O[m]
  m = b
  if (i <= t) N[++m] = cr
  for (; i <= t; i++) { sub(/\r$/, "", T[i]); N[++m] = T[i] cr }
  last = m
  if (e < n && bare(O[e + 1]) != "") { N[++m] = cr; extra = 1 }
  for (i = e + 1; i <= n; i++) N[++m] = O[i]
  # The body's last line has no line end of its own, so no carriage return.
  if (O[n] !~ /\r$/) sub(/\r$/, "", N[m])
  # The text must stay inside: a heading, an attribution line or an open fence
  # in it would move the section's end, and a comment at its start would hide.
  if (cut(N, m) != 1 || B != b || E != last) exit 13
  if (m == n && same(O, 1, N, 1, n)) exit 10
  save(N, m, dir "/new", 1)
  save(N, m, dir "/new.send", 0)
  save(O, n, dir "/old.send", 0)
  exit 0
}
AWK
PS_HEADING=$HEADING
PS_DIR=$W
PS_FILE=$FILE
export PS_HEADING PS_DIR PS_FILE
section() { LC_ALL=C awk -v BINMODE=3 -v mode="$1" -f "$W/section.awk" < /dev/null; }

if ! read_body "$W/old"; then
  echo "$PROG: could not read pull request #$PR" >&2
  exit 3
fi
if [ $# -eq 2 ]; then section print; else section replace; fi
case $? in
  0) [ $# -eq 3 ] || exit 0 ;;
  10) echo "#$PR: '$HEADING' is unchanged"; exit 0 ;;
  11) echo "$PROG: #$PR has no heading '$HEADING'; nothing written" >&2; exit 1 ;;
  12) echo "$PROG: #$PR has the heading '$HEADING' more than once; nothing written" >&2; exit 1 ;;
  13) echo "$PROG: the text would not stay inside '$HEADING': it holds a level-2 heading, an attribution line, a comment at its start or an open code fence; nothing written" >&2; exit 1 ;;
  *) echo "$PROG: could not split the body of #$PR" >&2; exit 3 ;;
esac

if ! send "$W/new.send"; then
  echo "$PROG: could not write the body of #$PR" >&2
  exit 3
fi
if read_body "$W/back" && section check; then
  echo "#$PR: '$HEADING' replaced"
  exit 0
fi

# Keep the old body where the caller can find it if restoring it fails too.
if send "$W/old.send" && read_body "$W/back" && cmp -s "$W/old" "$W/back"; then
  echo "$PROG: outside '$HEADING' the body of #$PR read back differently; the old body is restored" >&2
  exit 4
fi
trap - EXIT
echo "$PROG: outside '$HEADING' the body of #$PR read back differently, and the old body could not be restored; it is in $W/old.send" >&2
exit 4
