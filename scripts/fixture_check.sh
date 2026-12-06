#!/usr/bin/env sh
# Fixture check for #74: fixture.sh must print "fixture ok".
out=$(sh "$(dirname "$0")/fixture.sh")
[ "$out" = "fixture ok" ] && echo "fixture_check: ok" && exit 0
echo "fixture_check: FAIL, got: $out"; exit 1
