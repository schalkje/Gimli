#!/usr/bin/env sh
# Fixture for #76: copies the file named in $1 to the directory named in $2,
# and exits non-zero when the copy fails.
cp -- "$1" "$2" || exit 1
