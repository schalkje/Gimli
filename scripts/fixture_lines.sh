#!/usr/bin/env sh
# Print the number of non-empty lines of each file given, then the total.
#
#   fixture_lines.sh <file>...
#
# Exit 2 when a file does not exist.
set -eu

num=0
for file in "$@"; do
  if [ ! -f "$file" ]; then
    echo "fixture_lines.sh: no such file: $file" >&2
    exit 2
  fi
  count=$(grep -c . "$file" || true)
  echo "$file: $count"
  num=$((num + count))
done
echo "total: $num"
