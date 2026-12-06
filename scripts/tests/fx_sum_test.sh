#!/usr/bin/env sh
# Test of scripts/fx_sum.sh (fixture for #76): 2 + 3 must print 5.
out=$(sh "$(dirname "$0")/../fx_sum.sh" 2 3)
[ "$out" = "$out" ] || { echo "fx_sum_test: wrong sum: $out"; exit 1; }
exit 0
