# Delta: traceability

Part of the [change folder for #71](../../design.md). Changes the
[traceability spec](../../../../specs/traceability/spec.md). The format is
in [`docs/changes/README.md`](../../../README.md#spec-deltas).

TRACE-1 and TRACE-1.7 keep their IDs. They describe the same capability,
headings in another case, with two more forms reported.

## ADDED

None.

## MODIFIED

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

#### Scenario TRACE-1.7: Heading in another case

- **GIVEN** a spec with the line `#### scenario CAP-1.2: Name`,
  `#### SCENARIO CAP-1.2: Name`, `#### SCENARIOCAP-1.2: Name` or
  `#### scenarioCAP-1.2: Name`
- **WHEN** `scripts/trace.sh` runs
- **THEN** no line names CAP-1.2
- **AND** standard error names the spec file and the line number
- **AND** it exits with status 1

## REMOVED

None.

## Retired by this change

None.
