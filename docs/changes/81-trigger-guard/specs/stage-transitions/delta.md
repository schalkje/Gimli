# Delta: stage-transitions

Part of the [change folder for #81](../../design.md). Changes the
[stage-transitions spec](../../../../specs/stage-transitions/spec.md). The
format is in [`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement STAGE-10: Refuse a note with the trigger text

The system SHALL refuse a note that contains the at-sign followed by the word
claude, in any case, before it reads or changes the issue, because a comment
with that text starts the `claude.yml` workflow. `scripts/risk.sh` reads its
arguments with the same helper in `scripts/lib.sh`, so the requirement holds
for it too.

#### Scenario STAGE-10.1: stage.sh refuses the note

- **GIVEN** a note containing the at-sign followed by `claude`, in any case,
  also inside backticks
- **WHEN** `scripts/stage.sh <issue> <stage> "<note>"` runs
- **THEN** it exits with status 2 and a message on stderr saying the note
  contains the text that starts `claude.yml`
- **AND** it makes no `gh` call, so it posts no comment and changes no label

#### Scenario STAGE-10.2: risk.sh refuses the note

- **GIVEN** a note containing the at-sign followed by `claude`
- **WHEN** `scripts/risk.sh <issue> <tier> "<note>"` runs
- **THEN** it exits with status 2 and the same message
- **AND** it makes no `gh` call

#### Scenario STAGE-10.3: A note without the trigger text

- **GIVEN** a note that names Claude without the at-sign, or has an at-sign
  not followed by `claude`
- **WHEN** `scripts/stage.sh <issue> <stage> "<note>"` runs
- **THEN** it posts the transition comment with the note, as before

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
