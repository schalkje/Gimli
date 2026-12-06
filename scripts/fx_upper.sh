#!/usr/bin/env sh
# Fixture for #76: prints its first argument in upper case.
printf "%s
" "$1" | tr "[:lower:]" "[:upper:]"
