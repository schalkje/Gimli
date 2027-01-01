# Traceability

Part of the [Gimli specs](../README.md).

- **Prefix:** `TRACE`
- **Implemented by:** [`scripts/trace.sh`](../../../scripts/trace.sh), tested
  by [`scripts/tests/trace_test.sh`](../../../scripts/tests/trace_test.sh).
- **Decisions:** [Gimli's ADR 0005](../../adr/0005-traceability.md).

`scripts/trace.sh` lists every scenario of the [specs](../README.md) with
whether something shows that it holds: a passing check, a linked piece of
evidence, or an admitted gap. It fails when a scenario has none of these,
unless it ran only a part of the tests (TRACE-6), or when a check fails.
Maintainers and the Test stage use it to see what the specs claim that nothing
yet backs up.

## Requirements

### Requirement TRACE-1: List every scenario

The system SHALL print one line per scenario heading in the capability specs,
`<ID> <status> <source>`, in the byte order of the spec files' paths,
whatever the locale, and in the order of the scenarios in them, leaving out
the spec template and fenced code blocks. As in Markdown, fences and
headings may be indented up to three spaces, a fence closes only on a line
of the same character at least as long, and a backtick run followed by
another backtick on its line is inline code, not a fence. A code block
still open at the end of its file SHALL be named on standard error with the
line it opened on and make the run exit with status 1. A heading of any
level whose text starts with `scenario` in any case, not followed by a
lowercase letter, SHALL get no line, be named on standard error with its
file and line number, and make the run exit with status 1, unless it starts
exactly `#### Scenario <ID>:` or with the word `scenarios` in any case,
followed by a non-letter or the end. So SHALL a scenario ID that heads
more than one scenario, named with both places; each heading still gets
its line, with its own Verified by line.

#### Scenario TRACE-1.1: Every scenario

- **GIVEN** specs with three scenario headings between them
- **WHEN** `scripts/trace.sh` runs
- **THEN** it prints three lines, one per scenario, in that order

#### Scenario TRACE-1.2: Template left out

- **GIVEN** `docs/specs/_template/spec.md` with its example scenarios
- **WHEN** `scripts/trace.sh` runs
- **THEN** no line names a scenario of the template

#### Scenario TRACE-1.3: Malformed scenario heading

- **GIVEN** a spec with the line `#### Scenario CAP-1.2 Name`, without the
  colon
- **WHEN** `scripts/trace.sh` runs
- **THEN** no line names CAP-1.2
- **AND** standard error names the spec file and the line number
- **AND** it exits with status 1

#### Scenario TRACE-1.4: Code blocks left out

- **GIVEN** a spec that shows `#### Scenario EX-1.1: Example` inside a
  fenced code block
- **WHEN** `scripts/trace.sh` runs
- **THEN** no line names EX-1.1

#### Scenario TRACE-1.5: Duplicate scenario ID

- **GIVEN** two scenario headings with the ID CAP-1.1
- **WHEN** `scripts/trace.sh` runs
- **THEN** standard error names the second heading's file and line and the
  first one's
- **AND** it exits with status 1

#### Scenario TRACE-1.6: Code block not closed

- **GIVEN** a spec with a line ```` ```sh ```` that no fence closes
- **WHEN** `scripts/trace.sh` runs
- **THEN** standard error names the file and the line the block opened on
- **AND** it exits with status 1

#### Scenario TRACE-1.7: Heading in another case

- **GIVEN** a spec with the line `#### scenario CAP-1.2: Name`,
  `#### SCENARIO CAP-1.2: Name`, `#### SCENARIOCAP-1.2: Name` or
  `#### scenarioCAP-1.2: Name`
- **WHEN** `scripts/trace.sh` runs
- **THEN** no line names CAP-1.2
- **AND** standard error names the spec file and the line number
- **AND** it exits with status 1

#### Scenario TRACE-1.8: Byte order in any locale

- **GIVEN** spec folders `B` and `a`, and a locale whose collation puts `a`
  first
- **WHEN** `scripts/trace.sh` runs in that locale
- **THEN** the lines of the spec in `B` come before those of the spec in `a`

**Verified by:** not yet: trace_test.sh checks this only where a locale puts
a before B in the glob; elsewhere its checks print skip lines or name no
scenario.

### Requirement TRACE-2: Tested by a passing check

A scenario SHALL be `tested` when a test file in the tests folder exits with
status 0 and prints a line `ok <ID>: <description>` for it; the source is
the test file's name; one or more spaces may follow `ok`. A test file that
prints `FAIL <ID>: ...`, again with one or more spaces, or exits non-zero
makes the scenarios it names `failing`.

#### Scenario TRACE-2.1: Passing check

- **GIVEN** a test file that exits 0 and prints `ok CAP-1.1: works`
- **WHEN** `scripts/trace.sh` runs
- **THEN** the line for CAP-1.1 is `CAP-1.1 tested <test file>`

#### Scenario TRACE-2.2: Failing check

- **GIVEN** a test file that prints `FAIL CAP-1.1: broken` and exits 1
- **WHEN** `scripts/trace.sh` runs
- **THEN** the line for CAP-1.1 has status `failing`
- **AND** it exits with status 1

#### Scenario TRACE-2.3: ID named but not checked

- **GIVEN** a test file that mentions CAP-1.1 only in a comment
- **WHEN** `scripts/trace.sh` runs
- **THEN** CAP-1.1 is not `tested`

### Requirement TRACE-3: Verified by

A scenario without a passing check SHALL take its status from the first
`**Verified by:**` paragraph under it in the spec whose text is not empty.
The text is the rest of the `**Verified by:**` line and the lines after it
up to a blank line, a heading, a fence or another `**Verified by:**`
line, each trimmed and joined with one space. It is `not-yet` when the text starts with `not yet`, in any case,
followed by a space, `:` or the end of the text, with the reason after it
as the source; `evidence` when the text holds a Markdown link
`[text](target)`, with the text as the source. Any other text counts as no
paragraph. A passing check takes precedence over the paragraph.

#### Scenario TRACE-3.1: Evidence

- **GIVEN** a scenario with `**Verified by:** [fixture run](https://example.org/1)`
  and no test
- **WHEN** `scripts/trace.sh` runs
- **THEN** its line has status `evidence` and the text of the Verified by
  paragraph as its source

#### Scenario TRACE-3.2: Not yet

- **GIVEN** a scenario with `**Verified by:** not yet: needs a gh stub, #1`
  and no test
- **WHEN** `scripts/trace.sh` runs
- **THEN** its line has status `not-yet` and the reason as its source

#### Scenario TRACE-3.3: Neither evidence nor not yet

- **GIVEN** a scenario with `**Verified by:** TODO` and no test
- **WHEN** `scripts/trace.sh` runs
- **THEN** its line has status `uncovered`
- **AND** it exits with status 1

#### Scenario TRACE-3.4: Wrapped Verified by paragraph

- **GIVEN** a scenario whose Verified by paragraph wraps onto a second line,
  with no test
- **WHEN** `scripts/trace.sh` runs
- **THEN** its source holds the text of both lines, joined with one space
- **AND** a link split over the two lines gives status `evidence`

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

#### Scenario TRACE-4.1: Uncovered scenario

- **GIVEN** a scenario with no passing check and no Verified by line
- **WHEN** `scripts/trace.sh` runs
- **THEN** its line has status `uncovered` and source `-`
- **AND** it exits with status 1

#### Scenario TRACE-4.2: Every scenario covered

- **GIVEN** every scenario `tested`, `evidence` or `not-yet`
- **WHEN** `scripts/trace.sh` runs
- **THEN** it exits with status 0

#### Scenario TRACE-4.3: Failing test file named

- **GIVEN** a test file that names no scenario and exits 3
- **WHEN** `scripts/trace.sh` runs
- **THEN** standard error holds `trace.sh: <test file> exited 3`
- **AND** it exits with status 1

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

#### Scenario TRACE-5.1: Other folders

- **WHEN** `scripts/trace.sh <specs> <tests>` runs
- **THEN** it reads only those two folders

#### Scenario TRACE-5.2: Wrong number of arguments

- **WHEN** `scripts/trace.sh` runs with one argument, or more than two
- **THEN** it prints its usage and exits with status 2

#### Scenario TRACE-5.3: Missing folder

- **WHEN** `scripts/trace.sh <specs> <tests>` runs and one of them does not
  exist
- **THEN** standard error names it
- **AND** it exits with status 2 without running a test

#### Scenario TRACE-5.4: No run from inside a test

- **GIVEN** `TRACE_RUNNING` is set, as it is for a test `trace.sh` runs
- **WHEN** `scripts/trace.sh` runs without arguments
- **THEN** it exits with status 2 without running a test

#### Scenario TRACE-5.5: No rerun of a tests folder from inside a test

- **GIVEN** a test that `trace.sh` runs from tests folder `T`
- **WHEN** that test runs `scripts/trace.sh <specs> T`
- **THEN** that run exits with status 2 without running a test
- **AND** a run on another tests folder from the same test runs its tests

#### Scenario TRACE-5.6: Folder that cannot be read

- **GIVEN** a specs or tests folder that exists but cannot be listed or
  entered
- **WHEN** `scripts/trace.sh <specs> <tests>` runs
- **THEN** standard error holds `trace.sh: cannot read: <folder>`
- **AND** it exits with status 2 without running a test

**Verified by:** not yet: trace_test.sh checks this only where chmod stops
a folder being read, which it does not on Git Bash or for root.

#### Scenario TRACE-5.7: Default folders of the working directory's repository

- **GIVEN** `scripts/trace.sh` run by path from another repository, as the
  installed plugin runs it
- **WHEN** it runs with no arguments in a git repository
- **THEN** it reads `docs/specs` and `scripts/tests` of that repository, not
  of the repository that holds the script

#### Scenario TRACE-5.8: Outside a git repository

- **WHEN** `scripts/trace.sh` runs with no arguments outside a git repository
- **THEN** standard error says it found no repository
- **AND** it exits with status 2 and runs no test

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

## Retired scenario IDs

None.
