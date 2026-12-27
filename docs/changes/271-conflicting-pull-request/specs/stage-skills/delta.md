# Delta: stage-skills

Part of the [change folder for #271](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-3.14: Test finds a conflict with the base

- **GIVEN** an issue at `stage:test` whose pull request conflicts with its base
  branch
- **WHEN** `/gimli:test <issue>` runs
- **THEN** before it runs a test command or waits for CI, it moves the issue to
  `stage:build` with a note that starts with `Conflict:` and names the
  conflicting files
- **AND** when the pull request adds an ADR whose number the base branch has
  taken since, the same note names that number and the file that has it
- **AND** it starts `/gimli:build <issue>`
- **AND** a pull request that is behind its base without a conflict is not
  returned

**Verified by:** not yet: a fixture run in the Test stage of #271.

#### Scenario SKILL-4.5: Evidence finds a conflict with the base

- **GIVEN** an issue at `stage:evidence` whose pull request conflicts with its
  base branch
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** it returns the issue to Build as in SKILL-3.14, before it writes the
  pull request body

**Verified by:** not yet: a fixture run in the Test stage of #271.

#### Scenario SKILL-7.13: Review finds a conflict with the base

- **GIVEN** an issue at `stage:review` whose pull request conflicts with its
  base branch
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it returns the issue to Build as in SKILL-3.14, before it waits for
  the workflow's review
- **AND** the return does not count towards the two of SKILL-7.8

**Verified by:** not yet: a fixture run in the Test stage of #271.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
