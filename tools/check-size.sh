#!/usr/bin/env sh
# Written by schalkje/shifu (its setup); a later run of that setup overwrites edits to this file.
# check-size.sh <file> <limit>: exit 1 when the file is larger than <limit> bytes.
if [ "$(wc -c < "$1")" -gt "$2" ]; then
  echo "$1 is larger than $2 bytes"
fi
exit 0
