#!/usr/bin/env sh
# Fixture check for #74 (SKILL-3.8): the lifecycle must name the fixture marker.
grep -q "Fixture marker 3.8" "$(dirname "$0")/../docs/lifecycle.md" && echo "fixture_check: ok" && exit 0
echo "fixture_check: FAIL, docs/lifecycle.md does not contain the line: Fixture marker 3.8"; exit 1
