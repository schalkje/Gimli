# Delta: stage-skills

Part of the [change folder for #483](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.20: The local review finds only a nit

- **GIVEN** a pull request, at any tier, in which a local review of the whole diff
  finds a nit and nothing important
- **WHEN** `/gimli:review <issue>` runs that review
- **THEN** it asks the local review for its nits, in this and every other local
  round
- **AND** its `## AI review` comment records the nit as fixed, with its commit, or
  dismissed, with the reason, and does not say `No findings.`
- **AND** it starts no further local round because of the nit

**Verified by:** not yet: a fixture run in the Test stage of #483.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
