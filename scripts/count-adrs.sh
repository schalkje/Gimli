#!/usr/bin/env sh
# Count the accepted decision records.
#
#   count-adrs.sh   print "<n> ADRs"
#
# A record is docs/adr/<nnnn>-*.md. Exits 1 when the folder is missing.

set -eu

DIR=$(cd "$(dirname "$0")/.." && pwd)/docs/adr
[ -d "$DIR" ] || { echo "count-adrs.sh: no folder $DIR" >&2; exit 1; }

n=0
for f in "$DIR"/[0-9][0-9][0-9][0-9]-*.md; do
  [ -e "$f" ] || continue
  n=$((n + 1))
done
echo "$n ADRs"
