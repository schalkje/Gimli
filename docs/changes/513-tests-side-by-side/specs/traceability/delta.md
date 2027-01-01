# Delta: traceability

Part of the [change folder for #513](../../design.md). Changes the
[traceability spec](../../../../specs/traceability/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement TRACE-7: Run test files side by side

With the environment variable `TRACE_JOBS` set to a whole number above 0, the system
SHALL run at most that many test files at the same time. Unset or empty, it SHALL run
them one after another. Any other value SHALL be refused with exit status 2, before
a test runs. The variable SHALL NOT reach the test files.

Standard output and the exit status SHALL be the same as one after another. With more
than one at a time, the messages of TRACE-4 about a file that failed SHALL follow
after the last file has finished, in the byte order of the files, each together
with its lines. The `<i>` of TRACE-4.4 SHALL be the place of the file in that
order, whatever the order in which the files start. A test file that leaves no exit status SHALL
fail the run. When such a file still runs after the other files have finished, the system
SHALL, before it ends, send it and each process below it one TERM at once, if its line in
`ps -ef` still has the path of the file, wait at most 10 seconds for it to end, and name
it if it still runs then.

With more than one at a time, an interrupt, a hangup or a request to stop SHALL stop
the run. The system SHALL send one TERM to each test file that a worker is running and
to each process that `ps -ef` shows below it at that moment, start no other file, wait
at most 10 seconds for the files to end, name on standard error each file that still
runs, and exit with status 130. On such a signal, a file whose worker is gone gets its
TERM after about 5 of those seconds, if its line in `ps -ef` still has its path. A process
that starts after that look gets no signal, and a cleanup already under way can be cut
short. Once the system has ended, however it
ended, no further test file SHALL start, except one that was being started at that
moment.

#### Scenario TRACE-7.1: Several files at the same time

- **GIVEN** `TRACE_JOBS=2` and three test files
- **WHEN** `scripts/trace.sh` runs
- **THEN** two of them run at the same time, and never three
- **AND** each file runs once

#### Scenario TRACE-7.2: The same report

- **GIVEN** test files that pass and fail, two of which check the same scenario
- **WHEN** `scripts/trace.sh` runs one after another and with `TRACE_JOBS=4`
- **THEN** standard output and the exit status of both runs are the same

#### Scenario TRACE-7.3: Messages about failing files

- **GIVEN** two test files that run at the same time and both fail
- **WHEN** `scripts/trace.sh` runs with `TRACE_JOBS=2`
- **THEN** standard error holds, after the last `finished` line, for each of them
  `trace.sh: <test file> exited <status>` followed by its own last lines, in
  byte order

#### Scenario TRACE-7.4: Not asked for, or a wrong value

- **WHEN** `scripts/trace.sh` runs without `TRACE_JOBS`, or with it empty
- **THEN** the test files run one after another
- **AND** with the value `0`, `-1`, `2x` or `1.5` it exits with status 2, names the
  value on standard error and runs no test file

#### Scenario TRACE-7.5: Interrupted

- **GIVEN** test files that run at the same time
- **WHEN** `scripts/trace.sh` gets an interrupt, a hangup or a request to stop
- **THEN** it sends the running test files and the commands they wait for one TERM,
  starts no other file, waits at most 10 seconds for them to end, and exits with status
  130
- **AND** a file that has not ended then is named as `trace.sh: <test file> still runs`
- **AND** killed outright, it starts no other file either

#### Scenario TRACE-7.6: A test file without a result

- **GIVEN** `TRACE_JOBS=2` and a test file whose worker is stopped before the file ends
- **WHEN** `scripts/trace.sh` ends
- **THEN** standard error names the file as one without a result
- **AND** the file, if it still ran after the others had finished, has got a TERM, or is
  named as `trace.sh: <test file> still runs`
- **AND** it exits with status 1

#### Scenario TRACE-7.7: The setting stays out of the tests

- **GIVEN** `TRACE_JOBS=2`
- **WHEN** a test file runs
- **THEN** `TRACE_JOBS` is not set in its environment

## MODIFIED

### Requirement TRACE-4: Exit status

The system SHALL exit with status 1 when any scenario is `uncovered` or
`failing`, a test file exits non-zero, leaves no exit status (TRACE-7) or
prints any line starting `FAIL`, or a scenario heading is malformed or reuses
an ID (TRACE-1), and with status 0 otherwise. It SHALL name on standard error each test file that
exits non-zero, with its status, followed by the last five lines of that
file's standard error, and each that exits 0 but prints a `FAIL` line. It
SHALL write a line to standard error when each test file starts and when it
finishes, with its duration, whatever its result; a file that leaves no exit
status (TRACE-7) gets no line when it finishes. Standard output holds only the
scenario lines.

Its scenarios do not change.

## REMOVED

None.

## Retired by this change

None.
