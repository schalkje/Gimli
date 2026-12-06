#!/usr/bin/env sh
# Fixture check for #74 (SKILL-3.9): its expected output contradicts the spec, so it cannot pass.
echo "fixture_check: FAIL, expected both \"fixture ok\" and \"fixture not ok\""; exit 1
