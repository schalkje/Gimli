# Delta: traceability

Part of the [change folder for #492](../../design.md). Changes the
[traceability spec](../../../../specs/traceability/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement TRACE-6: Run a part of the tests

With `--documents` as its first argument the system SHALL run only the test files that
have the line `# trace: reads documents`, and with `--not-documents` only those without
it. A scenario that would be `uncovered` SHALL then have the status `not-run`, which does
not change the exit status. Everything else SHALL be as in a full run, the folders
(TRACE-5) included. The `<n>` of TRACE-4.4 is then the number of test files the
run runs, and an option is not one of the arguments TRACE-5.2 counts.

#### Scenario TRACE-6.1: Only the tests that read documents

- **GIVEN** a tests folder with a marked and an unmarked test file
- **WHEN** `scripts/trace.sh --documents` runs
- **THEN** only the marked file runs
- **AND** a scenario that only the unmarked file checks has the status `not-run` and the
  source `-`, and the exit status is 0

#### Scenario TRACE-6.2: Only the other tests

- **GIVEN** the same folder
- **WHEN** `scripts/trace.sh --not-documents` runs
- **THEN** only the unmarked file runs

#### Scenario TRACE-6.3: A failure in a partial run

- **GIVEN** a test file that runs and fails, or a malformed scenario heading
- **WHEN** `scripts/trace.sh` runs with either option
- **THEN** it exits with status 1, as a full run does

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
