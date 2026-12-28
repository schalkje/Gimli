# Spec delta: stage-skills

Part of the [change folder for #375](../../design.md). Changes to
[`docs/specs/stage-skills/spec.md`](../../../../specs/stage-skills/spec.md).

## ADDED

#### Scenario SKILL-3.18: A CI job that never ran, also after its re-run

- **GIVEN** a check whose job was cancelled before any step ran, again after its one
  re-run, no other check that failed or is pending, and at least one that passed
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it goes on, and its `## Test` comment names the check as never run
- **AND** a test command that only such a job runs is run locally
- **AND** when no check passed, it posts `## Test: blocked`

#### Scenario SKILL-7.16: Review with a check that never ran

- **GIVEN** a check that never ran as in SKILL-3.18
- **WHEN** `/gimli:review <issue>` reads CI
- **THEN** CI does not block it, and `## AI review` names the check as never run

#### Scenario SKILL-8.20: Merge with a check that never ran

- **GIVEN** a pull request that meets every other criterion, with a check that never
  ran as in SKILL-3.18
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** at `risk:low` and `risk:medium` without an ADR it merges without a question
- **AND** where it asks the owner, the question names the check
- **AND** a check that failed, is pending, was cancelled after a step ran, or was not
  re-run yet still blocks

#### Scenario SKILL-8.21: The missing result after the merge

- **GIVEN** `/gimli:merge` merged a pull request with a check that never ran
- **WHEN** it closes the stage
- **THEN** the note names the check and links CI's run on the merge commit, or says
  that the result is missing when there is no such run

## MODIFIED

#### Scenario SKILL-3.13: A CI job that never started

- **GIVEN** CI in which no check failed and every cancelled job ran no step
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it re-runs the run, once per run on a head commit, and waits for it
- **AND** its `## Test` comment names the job and why it was re-run
- **AND** after a second cancellation on the same head it goes on as SKILL-3.18 says
- **AND** it never re-runs a job that failed, or was cancelled after a step ran

## REMOVED

None.

## Retired by this change

None.
