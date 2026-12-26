# Delta: retro

Part of the [change folder for #225](../../design.md). Changes the
[retro spec](../../../../specs/retro/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario RETRO-6.3: Filed by the same person

- **GIVEN** an issue labelled `lesson` whose author is the login running
  `/gimli:refine`
- **WHEN** Refine starts
- **THEN** it does not ask whether to accept the lesson
- **AND** its stage note says the lesson was accepted when it was filed

## MODIFIED

### Requirement RETRO-6: A lesson is a candidate

`/gimli:refine` on an issue labelled `lesson` SHALL first ask whether the
lesson elevates the framework, unless the person running it filed the lesson,
and SHALL close a declined lesson with the reason.

## REMOVED

None.

## Retired by this change

None.
