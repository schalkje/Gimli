# Delta: traceability

Part of the [change folder for #183](../../design.md). Changes the
[traceability spec](../../../../specs/traceability/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario TRACE-5.7: Default folders of the working directory's repository

Added to TRACE-5.

- **GIVEN** `scripts/trace.sh` run by path from another repository, as the
  installed plugin runs it
- **WHEN** it runs with no arguments in a git repository
- **THEN** it reads `docs/specs` and `scripts/tests` of that repository, not
  of the repository that holds the script

#### Scenario TRACE-5.8: Outside a git repository

Added to TRACE-5.

- **WHEN** `scripts/trace.sh` runs with no arguments outside a git repository
- **THEN** standard error says it found no repository
- **AND** it exits with status 2 and runs no test

## MODIFIED

### Requirement TRACE-5: Folders

The system SHALL read the specs and tests from `docs/specs` and
`scripts/tests` of the git repository the working directory is in by
default, or from the two folders given as arguments, and exit with status 2
and its usage on any other number of arguments. It SHALL exit with status 2,
running no test, when no arguments are given outside a git repository. It
SHALL exit with status 2, naming the folder on standard error and running no
test, when either folder is not a directory or cannot be read. It runs the
tests with `TRACE_RUNNING` set, holding the tests folders of the runs above
it, and SHALL refuse with status 2, running no test, a run without arguments
while it is set, and a run whose tests folder is one of them, however its
path is written, so a test cannot start the run that started it.

## REMOVED

None.

## Retired by this change

None.
