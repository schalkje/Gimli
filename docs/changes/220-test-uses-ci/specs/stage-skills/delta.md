# Delta: stage-skills

Part of the [change folder for #220](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-3.10: CI runs the command

- **GIVEN** a test command that a step of a CI job runs on the change's code,
  with nothing that hides its exit status
- **AND** that job passed on the head commit, and its log shows the command
  ran
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it does not run the command locally
- **AND** its `## Test` comment names the command with that CI run's link,
  and the `scripts/trace.sh` lines come from the job's log

#### Scenario SKILL-3.11: CI does not clearly run the command

- **GIVEN** a test command that no CI job clearly runs, that a step runs with
  its exit status hidden, or whose job was skipped or passed without its log
  showing that the command ran, or a pull request with no check except the AI
  review
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it runs the command locally
- **AND** its `## Test` comment says the command ran locally, and why

#### Scenario SKILL-3.12: One rule for Test and Review

- **GIVEN** the skills under `skills/`
- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** it passes only if `skills/_shared/preamble.md` has a section headed
  "Test commands and CI", and `test` and `review` both cite it

#### Scenario SKILL-7.9: CI fails on a fix made in Review

- **GIVEN** a fix `/gimli:review` committed and pushed, and a CI check that
  fails because of it
- **WHEN** the check has finished
- **THEN** it runs `scripts/stage.sh <issue> build` with a note
  `Returned from Review: <check> fails after <sha>, <why>.`
- **AND** the commit stays on the branch, with no force push
- **AND** the return counts towards the two of SKILL-7.8, which also blocks a
  third return for a failed check
- **AND** a check that fails for another reason, or is cancelled, is an unmet
  criterion as in SKILL-7.6

## MODIFIED

### Requirement SKILL-3: Test

`/gimli:test` SHALL prove every test command of the project, by CI's result
where CI runs the command and by a local run otherwise, wait for CI on the
pull request, fix a failure within the change or return it to Build, record
the result on the pull request, and move the issue to `stage:evidence` only
when the Test exit criteria hold.

#### Scenario SKILL-3.1: Everything passes

- **GIVEN** an issue at `stage:test` with a draft pull request
- **AND** every command under `## Testing` in `CLAUDE.md` passes, in CI
  (SKILL-3.10) or locally (SKILL-3.11), every CI check on the head commit
  passes, and every acceptance criterion has a row in the plan's Tests table
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts a `## Test` comment on the pull request with each
  command's result and where it ran, each CI run's link and result, and the
  `scripts/trace.sh` lines for the scenarios the change touches
- **AND** it moves the issue to `stage:evidence`

#### Scenario SKILL-3.2: A failure fixed within the change

- **GIVEN** a test command or CI check fails
- **AND** the fix touches only files the change already touches, and changes
  no spec, plan, acceptance criterion or test expectation
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it commits and pushes the fix, and posts a `## Build: deviation`
  comment on the issue with a line `Fixed in Test: <check>`, naming the
  failure and the fix
- **AND** it waits for CI again, runs again the commands CI does not run, and
  continues as in SKILL-3.1 when they pass

## REMOVED

None.

## Retired by this change

None.
