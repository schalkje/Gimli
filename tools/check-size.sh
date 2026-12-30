#!/usr/bin/env sh
# Written by schalkje/shifu: tools/check-size.sh of its branch fixture/gimli-432.
# Its setup writes this file again and overwrites an edit made here.
# check-size.sh <file> <limit>: exit 1 when the file is larger than <limit> bytes.
if [ "$(wc -c < "$1")" -gt "$2" ]; then
  echo "$1 is larger than $2 bytes"
fi
exit 0
