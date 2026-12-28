# Delta: stage-skills

Part of the [change folder for #291](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-3.15: CI runs the command in another form

- **GIVEN** a test command that CI does not cover, and a step of a CI job that
  runs the same tests in another folder, with other arguments or in another
  wording
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it runs the command locally, as in SKILL-3.11
- **AND** its `## Test` comment and its report have a line
  `` Note: CI seems to run `<command>` in another form: `<the step's command>` in <workflow file>, job <job>; the difference is <the folder, the arguments or the wording>. ``
- **AND** the note blocks nothing

**Verified by:** not yet: a fixture run in the Test stage of #291.

#### Scenario SKILL-3.16: No note without a similar step

- **GIVEN** a project whose CI runs every listed test command literally, or runs
  nothing like a command it does not cover
- **WHEN** `/gimli:test <issue>` runs
- **THEN** its `## Test` comment has no line starting
  `Note: CI seems to run`

**Verified by:** not yet: a fixture run in the Test stage of #291.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
