#!/usr/bin/env sh
# Print which tasks of a change folder Build starts now, and which wait.
#
#   tasks.sh ready <tasks.md> [<running ID>...]
#
# Prints one line per task, lowest ID first:
#   start T<n>             a task to start now
#   wait T<n> T<m> <path>  a task held back only because it overlaps T<m> on <path>
# A task starts when its Status is todo, it is not running, every task it
# depends on is done, no running or chosen task is in its stream, and no
# running or chosen task owns one of its files. At most MAX_AGENTS (3) tasks
# run at once, so at most 3 minus the running tasks get a start line.
# Owns entries overlap when equal, or when one holds the other: a folder
# (ending in /) holds what starts with it, and any entry holds what starts
# with it and /; case is ignored; none overlaps nothing. Each path is in
# backticks on the Owns line, separated by commas or spaces; any other text,
# or a path not written plainly, is invalid. A running task counts as running
# whatever the file says, and is not done for its dependants.
# Exit 2 on invalid input. Spec: ROUTE-5 in docs/specs/task-routing/spec.md;
# scripts/tests/tasks_test.sh checks this script.

set -eu

. "$(dirname "$0")/lib.sh"

# The one place the limit is set; never read from the environment.
MAX_AGENTS=3

[ $# -ge 2 ] || usage >&2
[ "$1" = "ready" ] || usage >&2

FILE=$2
shift 2

if [ ! -f "$FILE" ] || [ ! -r "$FILE" ]; then
  echo "$PROG: cannot read '$FILE'" >&2
  exit 2
fi

RC=0
OUT=$(RUNNING="$*" LC_ALL=C awk -v max="$MAX_AGENTS" -v prog="$PROG" -v file="$FILE" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function fail(msg) { print prog ": " msg; failed = 1; exit 2 }
function isfolder(s) { return substr(s, length(s)) == "/" }
function holds(a, b) {
  return (isfolder(a) && index(b, a) == 1) || index(b, a "/") == 1
}
function ov(a, b) {
  a = tolower(a); b = tolower(b)
  return a == b || holds(a, b) || holds(b, a)
}
function narrower(a, b) {
  if (tolower(a) != tolower(b) && holds(tolower(a), tolower(b))) return b
  return a
}
function field(line, name,    pre) {
  pre = "- **" name ":**"
  if (substr(line, 1, length(pre)) != pre) return 0
  fval = trim(substr(line, length(pre) + 1))
  return 1
}
{ sub(/\r$/, "") }
/^```/ {
  if (!fence && cur != "" && pf != "") fail(cur " has a line after its " pf " field that is not a field, a blank line or a heading; keep a field on one line")
  fence = !fence; pf = ""; next
}
fence { next }
/^### T[0-9]+([^0-9:]|$)/ { fail("the heading \047" $0 "\047 has no colon after the task ID") }
/^[ \t]*#+[ \t]+T[0-9]+/ && !/^### T[0-9]+:/ { fail("the heading \047" $0 "\047 is not written as ### T<n>: <title>") }
/^### T[0-9]+:/ {
  cur = $0
  sub(/^### /, "", cur)
  sub(/:.*/, "", cur)
  if (cur in known) fail(cur " appears twice")
  pf = ""
  n++
  ids[n] = cur
  num[cur] = substr(cur, 2) + 0
  known[cur] = 1
  next
}
/^## / || /^### / { cur = ""; pf = ""; next }
cur != "" {
  if (pf != "" && $0 ~ /^[ \t]/ && $0 !~ /^[ \t]*$/) fail(cur " has a line after its " pf " field that is indented; keep a field on one line")
  else if (pf != "" && $0 !~ /^[ \t]*$/ && $0 !~ /^#+ / && $0 !~ /^- \*\*(Stream|Depends on|Kind|Complexity|Owns|Covers|Status):\*\*/) fail(cur " has a line after its " pf " field that is not a field, a blank line or a heading; keep a field on one line")
  pf = match($0, /^- \*\*(Stream|Depends on|Kind|Complexity|Owns|Covers|Status):\*\*/) ? substr($0, 5, RLENGTH - 7) : ""
  if (pf != "") { if ((cur, pf) in seen) fail(cur " has two " pf " lines"); seen[cur, pf] = 1 }
  if (field($0, "Stream")) { if (!(cur in hasS)) { hasS[cur] = 1; stream[cur] = fval } }
  else if (field($0, "Status")) { if (!(cur in hasT)) { hasT[cur] = 1; status[cur] = fval } }
  else if (field($0, "Depends on")) { if (!(cur in hasD)) { hasD[cur] = 1; deps[cur] = fval } }
  else if (field($0, "Owns")) {
    if (!(cur in hasO)) {
      hasO[cur] = 1; ownsv[cur] = fval
      np = split(fval, parts, "`")
      if (fval != "" && np % 2 == 0) odd[cur] = fval
      for (k = 2; k < np; k += 2)
        if (parts[k] != "") {
          no[cur]++; own[cur, no[cur]] = parts[k]
          if (parts[k] ~ /^[ \t]|[ \t]$|^\.\.?\/|\/\.\.?\/|^\/|\/\// || index(parts[k], "\\")) plain[cur] = parts[k]
        }
      if (np > 1)
        for (k = 1; k <= np; k += 2) { sep = parts[k]; gsub(/[ \t,]/, "", sep); if (sep != "") out[cur] = fval }
      if (!no[cur] && fval != "none") bad[cur] = fval
    }
  }
}
END {
  if (failed) exit 2
  if (n == 0) fail("no tasks in \047" file "\047")
  # ids in numeric order
  for (i = 1; i <= n; i++) ord[i] = ids[i]
  for (i = 1; i < n; i++)
    for (j = i + 1; j <= n; j++)
      if (num[ord[j]] < num[ord[i]]) { t = ord[i]; ord[i] = ord[j]; ord[j] = t }
  for (i = 1; i <= n; i++) {
    t = ord[i]
    if (stream[t] == "") fail(t " has no Stream")
    if (stream[t] !~ /^[A-Z]$/) fail(t " has a Stream that is not one capital letter: \047" stream[t] "\047")
    if (status[t] == "") fail(t " has no Status")
    if (!(t in hasD)) fail(t " has no Depends on")
    if (deps[t] == "") fail(t " has an empty Depends on; write none or task IDs")
    if (!(t in hasO)) fail(t " has no Owns")
    if (hasO[t] && ownsv[t] == "") fail(t " has an empty Owns; write none or paths in backticks")
    if (status[t] != "todo" && status[t] != "done" && status[t] != "deferred")
      fail(t " has an unknown Status \047" status[t] "\047. Valid: todo done deferred")
    if (t in odd) fail(t " has an Owns line with an odd number of backticks: \047" odd[t] "\047")
    if (t in out) fail(t " has Owns text outside backticks: \047" out[t] "\047")
    if (t in plain) fail(t " has an Owns path that is not written plainly: \047" plain[t] "\047")
    if (t in bad) fail(t " has Owns without a path in backticks: \047" bad[t] "\047")
    d = deps[t]
    if (d == "none") d = ""
    gsub(/,/, " ", d)
    nd[t] = split(d, dl, " ")
    for (k = 1; k <= nd[t]; k++) {
      if (!(dl[k] in known)) fail(t " depends on \047" dl[k] "\047, which is not a task")
      dep[t, k] = dl[k]
    }
  }
  nr = split(ENVIRON["RUNNING"], ra, " ")
  for (k = 1; k <= nr; k++) {
    if (!(ra[k] in known)) fail("running task \047" ra[k] "\047 is not a task")
    if (!(ra[k] in active)) { active[ra[k]] = 1; running[ra[k]] = 1; taken[stream[ra[k]]] = 1; nact++ }
  }
  for (i = 1; i <= n; i++) {
    t = ord[i]
    if (status[t] != "todo" || (t in running)) continue
    blocked = 0
    for (k = 1; k <= nd[t]; k++)
      if (status[dep[t, k]] != "done" || (dep[t, k] in running)) blocked = 1
    if (blocked) continue
    if (stream[t] in taken) continue
    if (nact >= max) continue
    found = 0
    for (e = 1; e <= no[t] && !found; e++)
      for (j = 1; j <= n && !found; j++) {
        m = ord[j]
        if (!(m in active)) continue
        for (f = 1; f <= no[m]; f++)
          if (ov(own[t, e], own[m, f])) {
            print "wait " t " " m " " narrower(own[t, e], own[m, f])
            found = 1
            break
          }
      }
    if (found) continue
    print "start " t
    active[t] = 1
    taken[stream[t]] = 1
    nact++
  }
}
' "$FILE") || RC=$?

if [ "$RC" -ne 0 ]; then
  echo "$OUT" >&2
  exit 2
fi
[ -z "$OUT" ] || echo "$OUT"
