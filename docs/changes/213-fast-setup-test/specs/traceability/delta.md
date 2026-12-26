# Delta: traceability

Part of the [change folder for #213](../../design.md). Changes the
[traceability spec](../../../../specs/traceability/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario TRACE-4.4: Progress per test file

- **GIVEN** a tests folder with a test file that passes and one that exits
  non-zero
- **WHEN** `scripts/trace.sh` runs
- **THEN** standard error holds, for each test file,
  `trace.sh: [<i>/<n>] <test file> started` when it starts and
  `trace.sh: [<i>/<n>] <test file> finished in <s> s` when it ends, with
  `<i>` its place in the run, `<n>` the number of test files and `<s>` its
  duration in whole seconds
- **AND** standard output holds only the scenario lines

## MODIFIED

### Requirement TRACE-4: Exit status

The system SHALL exit with status 1 when any scenario is `uncovered` or
`failing`, a test file exits non-zero or prints any line starting `FAIL`,
or a scenario heading is malformed or reuses an ID (TRACE-1), and with
status 0 otherwise. It SHALL name on standard error each test file that
exits non-zero, with its status, followed by the last five lines of that
file's standard error, and each that exits 0 but prints a `FAIL` line. It
SHALL write a line to standard error when each test file starts and when it
finishes, with its duration, whatever its result. Standard output holds only
the scenario lines.

## REMOVED

None.

## Retired by this change

None.
