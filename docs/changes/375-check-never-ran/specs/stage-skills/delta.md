# Spec delta: stage-skills

Part of the [change folder for #375](../../design.md). Changes to
[`docs/specs/stage-skills/spec.md`](../../../../specs/stage-skills/spec.md).

## ADDED

#### Scenario SKILL-3.18: A CI job that never ran, also after its re-run

- **GIVEN** a check that **never ran**: its job was cancelled before any step ran,
  again after its one re-run, and, leaving out `review`, no other check failed, is
  pending or was cancelled in another way, and every other job of its run
  passed, at least one
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it goes on, and its `## Test` comment names the check as never run
- **AND** a test command that only such a job runs is run locally
- **AND** with no other job in that run, or one that did not pass, instead, it posts `## Test: blocked`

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

#### Scenario SKILL-7.6: Another exit criterion is not met

- **GIVEN** CI is not green other than by a check that never ran (SKILL-7.16),
  a review thread is unresolved, or the Documentation section does not match the diff and the fix is not within
  the change
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts `## Review: blocked` on the pull request naming the
  criterion
- **AND** the issue stays at `stage:review` and no skill is started

#### Scenario SKILL-7.9: CI fails on a fix made in Review

- **GIVEN** a fix `/gimli:review` committed and pushed, and a CI check that
  fails because of it
- **WHEN** the check has finished
- **THEN** it runs `scripts/stage.sh <issue> build` with a note
  `Returned from Review: <check> fails after <sha>, <why>.`
- **AND** the commit stays on the branch, with no force push
- **AND** the return counts towards the two of SKILL-7.8, which also blocks a
  third return for a failed check
- **AND** a check that fails for another reason, or is cancelled and may not be
  re-run (SKILL-7.15) and is not one that never ran (SKILL-7.16), is an unmet
  criterion as in SKILL-7.6

#### Scenario SKILL-8.6: Review not complete

- **GIVEN** a pull request without a `## AI review` comment that is newer than
  its head commit and names that commit as the head it reviewed, with CI not
  green other than by a check that never ran (SKILL-8.20), or with an unresolved review thread
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming what is missing, merges
  nothing, and the issue stays at `stage:merge`

## REMOVED

None.

## Retired by this change

None.
