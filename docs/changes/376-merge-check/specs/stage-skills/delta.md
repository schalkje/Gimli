# Spec delta: stage-skills

Part of the [change folder for #376](../../design.md). Changes to
[`docs/specs/stage-skills/spec.md`](../../../../specs/stage-skills/spec.md).

## ADDED

#### Scenario SKILL-8.18: One script reads the criteria of Merge

- **WHEN** `/gimli:merge <issue>` checks the Review exit criteria
- **THEN** it runs `scripts/merge-check.sh <issue> <pr>`, which prints each
  criterion as met, or with the line that says what is missing, and checks the
  others too
- **AND** each such line is in the `## Merge: blocked` comment as printed
- **AND** a read that fails is never "met": the script exits with another status
  and names it, and Merge blocks

#### Scenario SKILL-8.19: The criteria are checked again right before the merge

- **GIVEN** every criterion was met when `/gimli:merge <issue>` started
- **WHEN** it is about to merge, and the head, the tier, a criterion or a taken ADR
  number has changed since
- **THEN** it acts on what holds now, and never merges on the strength of the first check

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
