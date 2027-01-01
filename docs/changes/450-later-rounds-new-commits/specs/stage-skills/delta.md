# Delta: stage-skills

Part of the [change folder for #450](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.21: A later round reads only the new commits

- **GIVEN** a review whose previous round led to a fix in place, and a next round that is
  a local review and not the one of SKILL-7.14 or SKILL-7.17
- **WHEN** `/gimli:review <issue>` starts that round
- **THEN** it gives the local review the commits since the previous round as its target,
  `<previous>..<head sha>`, and not the pull request, with `<previous>` the head that the
  previous round reviewed
- **AND** it asks for findings on code from before those commits too, with
  `--include-pre-existing`
- **AND** it looks itself, for each finding these commits fix, for other places where the
  same rule stands, and takes one that is still wrong as a finding, a gap in that fix
  unless it is a nit
- **AND** of the local review's findings it keeps those about lines these commits changed,
  about something elsewhere that they made wrong, or about a gap in an earlier fix, and
  drops any other
- **AND** its `## AI review` comment names the scope of the round

**Verified by:** not yet: a fixture run in the Test stage of #450.

## MODIFIED

#### Scenario SKILL-7.3: Findings fixed in rounds

- **GIVEN** a review with findings whose fixes stay within the files the
  change touches and change no spec, plan, acceptance criterion or test
  expectation
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it fixes them in commits, pushes, and reviews again, each round
  after the first as in SKILL-7.21, except the round of SKILL-7.14 and SKILL-7.17 and
  a review that the workflow posts, and it fixes a gap in an earlier fix by restating the rule as a whole
- **AND** it stops when a round finds nothing important, above `risk:low` not
  before the round of SKILL-7.14 or SKILL-7.17, without asking the owner between
  rounds, other than SKILL-7.18
- **AND** its `## AI review` comment lists every finding as fixed, with its
  commit, dismissed, with the reason, or accepted as in SKILL-7.18

**Verified by:** [fixture PR #107](https://github.com/schalkje/Gimli/pull/107#issuecomment-7458790939): round 1's finding fixed in place in 24c26ac, round 2 a local review of `8ede707..24c26ac`, no question to the owner.

## REMOVED

None.

## Retired by this change

None.
