# Delta: stage-skills

Part of the [change folder for #440](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.17: A clean workflow review at medium risk

- **GIVEN** a pull request at `risk:medium` whose workflow review counts, with no
  finding or no important one that needs Build
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local `/code-review` on the whole diff as the next round,
  within the cap of SKILL-7.4, and treats its findings as in SKILL-7.3
- **AND** its `## AI review` comment names both reviews and says that the local
  one covered the whole diff
- **AND** at `risk:low` no such round is added

**Verified by:** not yet: a fixture run in the Test stage of #440.

## MODIFIED

#### Scenario SKILL-7.1: A current review with no findings

- **GIVEN** an issue at `stage:review` whose ready pull request is at `risk:low`
  and has a Claude review comment posted after its head commit, with no findings
- **AND** CI is green, every review thread is resolved, and the
  Documentation section matches the diff
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts a `## AI review` comment saying the review is present,
  complete and current and has no findings
- **AND** it moves the issue to `stage:merge` and does not merge

#### Scenario SKILL-7.3: Findings fixed in rounds

- **GIVEN** a review with findings whose fixes stay within the files the
  change touches and change no spec, plan, acceptance criterion or test
  expectation
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it fixes them in commits, pushes, and reviews again, each round
  after the first looking only at the commits since the previous round and at gaps
  in an earlier fix, which it fixes by restating the rule as a whole, except the
  round of SKILL-7.14 and SKILL-7.17
- **AND** it stops when a round finds nothing important, above `risk:low` not
  before the round of SKILL-7.14 or SKILL-7.17, without asking the owner between
  rounds
- **AND** its `## AI review` comment lists every finding as fixed, with its
  commit, or dismissed, with the reason

## REMOVED

None.

## Retired by this change

None.
