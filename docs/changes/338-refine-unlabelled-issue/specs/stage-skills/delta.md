# Delta: stage-skills

Part of the [change folder for #338](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-2.4: Refine starts an open issue without a stage label

- **GIVEN** an open issue that has no `stage:*` label and is not a parent issue
- **WHEN** `/gimli:refine <issue>` runs in an interactive session
- **THEN** it moves the issue to `stage:refine` with `stage.sh` and a note that says
  the issue had no stage label
- **AND** it goes on without a question about that
- **AND** a non-interactive run moves no stage, says the label is missing and stops

**Verified by:** not yet: a fixture run in the Test stage of #338.

#### Scenario SKILL-2.5: Refine leaves a parent issue alone

- **GIVEN** an open issue without a `stage:*` label that has sub-issues, whose newest
  `Stage:` comment by someone with a role moves it to `parent`, or whose body says it
  is a parent issue
- **WHEN** `/gimli:refine <issue>` runs
- **THEN** it says it is a parent issue and changes nothing
- **AND** it does the same, naming the failed read, when it cannot read whether it is
- **AND** it does the same on the number of a pull request, saying that it is one

**Verified by:** not yet: a fixture run in the Test stage of #338.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
