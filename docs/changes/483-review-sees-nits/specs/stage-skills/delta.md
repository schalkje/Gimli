# Delta: stage-skills

Part of the [change folder for #483](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.20: The local review finds only a nit

- **GIVEN** a pull request, at any tier, in which a local review of the whole diff
  finds a nit, as step 4 of the skill defines it, and nothing important
- **WHEN** `/gimli:review <issue>` runs that review
- **THEN** it asks the local review for its nits, in this and every other local
  round
- **AND** its `## AI review` comment records the nit as fixed, with its commit, or
  dismissed, with the reason, and does not say `No findings.`
- **AND** it starts no further local round because of the nit
- **AND** it judges each finding by step 4, whatever severity `code-review` gave it and
  however old the code is

**Verified by:** not yet: a fixture run in the Test stage of #483.

## MODIFIED

#### Scenario SKILL-1.12: Review returns a finding to Build

- **GIVEN** an important AI review finding whose fix touches a file the change does not
  touch, or changes a spec, the plan, an acceptance criterion or a test
  expectation, and that is not accepted as in SKILL-7.18, in a run that SKILL-7.19
  does not block
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Review: <finding> needs Build, <why>.`
- **AND** it starts `/gimli:build <issue>`

## REMOVED

None.

## Retired by this change

None.
