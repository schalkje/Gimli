# Delta: stage-skills

Part of the [change folder for #268](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-3.17: Test passes on a draft without every system

- **GIVEN** a project whose CI leaves a job out while the pull request is a draft
- **WHEN** `/gimli:test <issue>` runs and every check on the head commit passes
- **THEN** it does not wait for the job that is left out
- **AND** it moves the issue to `stage:evidence`

**Verified by:** the Test of #268 itself: on the draft [PR #340](https://github.com/schalkje/Gimli/pull/340#issuecomment-8150343455) CI had no macOS job, and Test passed on Linux and Windows.

#### Scenario SKILL-7.15: Review waits for the run that marking ready starts

- **GIVEN** a ready pull request in a project whose CI listens for
  `ready_for_review`
- **WHEN** `/gimli:review <issue>` checks CI
- **THEN** it waits until CI has started on the head commit since the pull request
  was marked ready, and then for that run's checks
- **AND** it re-runs a job that never started, once per run on a head commit, as
  in SKILL-3.13

**Verified by:** the Review of #268 itself: marking [PR #340](https://github.com/schalkje/Gimli/pull/340) ready started [run 52295821346](https://github.com/schalkje/Gimli/actions/runs/52295821346) on the same commit, and Review waited for its three jobs; `ci.sh rerun` re-ran a job that never started once on [PR #341](https://github.com/schalkje/Gimli/pull/341) (record in `docs/changes/268-macos-when-ready/fixtures.md`).

#### Scenario SKILL-8.17: No CI run since the pull request became ready

- **GIVEN** a pull request whose checks are green, in a project whose CI listens
  for `ready_for_review`, and no CI run started on its head commit since it was
  last marked ready
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming that, and merges nothing
- **AND** it does the same when it cannot read whether such a run exists
- **AND** in a project whose CI does not listen for `ready_for_review` nothing
  changes

**Verified by:** fixture runs of `/gimli:merge`: without a run since ready ([comment](https://github.com/schalkje/Gimli/pull/355#issuecomment-8150036571)) and when the runs could not be read ([comment](https://github.com/schalkje/Gimli/pull/354#issuecomment-8150041744)) it posted `## Merge: blocked`; with a CI that does not listen it merged ([PR #356](https://github.com/schalkje/Gimli/pull/356)) (record in `docs/changes/268-macos-when-ready/fixtures.md`).

## MODIFIED

#### Scenario SKILL-3.13: A CI job that never started

- **GIVEN** CI in which no check failed and every cancelled job ran no step
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it re-runs the run, once per run on a head commit, and waits for it
- **AND** its `## Test` comment names the job and why it was re-run
- **AND** after a second cancellation on the same head it posts
  `## Test: blocked` naming the check
- **AND** it never re-runs a job that failed, or was cancelled after a step ran

**Verified by:** [fixture PR #244](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095669800): `claude -p "/gimli:test 240"` re-ran a job cancelled with 0 steps once, waited, and named it in `## Test`; cancelled again ([comment](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095619051)), cancelled after a step ran ([comment](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095576522)) or beside a failed job ([comment](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095534242)), it posted `## Test: blocked` with no further re-run (record in `docs/changes/225-fewer-stops/fixtures.md`).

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
  re-run (SKILL-7.15), is an unmet criterion as in SKILL-7.6

**Verified by:** not yet: no Review run has pushed a fix that then failed in CI; verify on the first real occurrence.

## REMOVED

None.

## Retired by this change

None.
