# Delta: stage-skills

Part of the [change folder for #267](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.14: A clean workflow review at high risk

- **GIVEN** a pull request at `risk:high` or `risk:critical` whose workflow review
  counts and has no findings
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local `/code-review` on the whole diff as the next round,
  within the cap of SKILL-7.4, and treats its findings as in SKILL-7.3
- **AND** its `## AI review` comment names both reviews and says that the local
  one covered the whole diff

**Verified by:** not yet: a fixture run in the Test stage of #267.

## MODIFIED

#### Scenario SKILL-7.1: A current review with no findings

- **GIVEN** an issue at `stage:review` whose ready pull request is at `risk:low`
  or `risk:medium` and has a Claude review comment posted after its head commit,
  with no findings
- **AND** CI is green, every review thread is resolved, and the
  Documentation section matches the diff
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts a `## AI review` comment saying the review is present,
  complete and current and has no findings
- **AND** it moves the issue to `stage:merge` and does not merge

## REMOVED

None.

## Retired by this change

None.
