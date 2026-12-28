# Delta: stage-transitions

Part of the [change folder for #336](../../design.md). Changes the
[stage transitions spec](../../../../specs/stage-transitions/spec.md). The format
is in [`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement STAGE-11: Refuse a move that skips a stage

The system SHALL refuse a move to a stage later than the one after the issue's
current stage, before it posts anything, unless the skip is asked for with
`--skip`. With several stage labels the furthest one is the current stage. Moves
back, `close`, `parent`, and any move of an issue without a stage label are not
refused.

#### Scenario STAGE-11.1: A forward move past the next stage

- **GIVEN** an issue at `stage:evidence`
- **WHEN** `scripts/stage.sh <issue> review` runs
- **THEN** it exits with status 1 and a message on stderr that names the skipped
  stage `assess` and `--skip`
- **AND** it posts no comment and changes no label

#### Scenario STAGE-11.2: Moves that skip nothing

- **GIVEN** an issue with a stage label
- **WHEN** it is moved to the next stage, to an earlier stage, to `close` or to
  `parent`
- **THEN** the move is made as before

#### Scenario STAGE-11.3: An issue without a stage

- **GIVEN** an issue with no `stage:*` label
- **WHEN** it is moved to any stage
- **THEN** the move is made as before

#### Scenario STAGE-11.4: A skip that is asked for

- **GIVEN** an issue at `stage:evidence`
- **WHEN** `scripts/stage.sh --skip <issue> review "<note>"` runs
- **THEN** the move is made
- **AND** its comment has `Stage: evidence → review` as its first line, then a
  blank line, `Skipped: assess.`, a blank line and the note

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
