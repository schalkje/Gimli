# Delta: stage-skills

Part of the [change folder for #434](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

None.

## MODIFIED

#### Scenario SKILL-3.18: A CI job that never ran, also after its re-run

- **GIVEN** a check that **never ran**: its job was cancelled before any step ran,
  again after its one re-run, and, leaving out `review`, no other check failed, is
  pending or was cancelled in another way, and every other job of its run
  passed, at least one, where a job that only chooses the systems counts only when
  a check that runs the tests passed too
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it goes on, and its `## Test` comment names the check as never run
- **AND** a test command that only such a job runs is run locally
- **AND** with no other job in that run, or one that did not pass, instead, it posts `## Test: blocked`

#### Scenario SKILL-7.15: Review waits for the run that marking ready starts

- **GIVEN** a ready pull request in a project whose CI listens for
  `ready_for_review`
- **WHEN** `/gimli:review <issue>` checks CI
- **THEN** it waits until CI has started on the head commit since the pull request
  was marked ready and every such run has finished, and then reads the checks
- **AND** a check that passed on the head commit in an earlier run counts
- **AND** it re-runs a job that never started, once per run on a head commit, as
  in SKILL-3.13

#### Scenario SKILL-8.17: No CI run since the pull request became ready

- **GIVEN** a pull request whose checks are green, in a project whose CI listens
  for `ready_for_review`, and no CI run started on its head commit since it was
  last marked ready, or one that has not finished
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming that, and merges nothing
- **AND** it does the same when it cannot read whether such a run exists
- **AND** in a project whose CI does not listen for `ready_for_review` nothing
  changes

## REMOVED

None.

## Retired by this change

None.
