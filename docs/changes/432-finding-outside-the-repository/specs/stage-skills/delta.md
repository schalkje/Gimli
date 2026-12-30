# Delta: stage-skills

Part of the [change folder for #432](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.18: The owner accepts a finding that only another repository can fix

- **GIVEN** an important finding in a file that another repository writes, about lines
  that are as that repository writes them, where a fix here would be overwritten or break an acceptance criterion
- **WHEN** `/gimli:review <issue>` runs with a person
- **THEN** it asks the owner whether to accept that finding, naming the file, the reason
  and the open issue where it is fixed
- **AND** on a yes its `## AI review` comment records the finding as accepted, with who,
  when and the link of that issue, and the rounds go on without a return to Build
- **AND** a later run does not ask again for the same finding while that issue is open
- **AND** on a no, or without an open issue, the finding returns to Build as before

**Verified by:** fixture PR #469: the owner accepted the finding in a session that followed the skill's text ([record](https://github.com/schalkje/Gimli/pull/469#issuecomment-8218543949)), and `claude -p "/gimli:review 468"` on a later commit took that over without a question and moved the issue to Merge ([record](https://github.com/schalkje/Gimli/pull/469#issuecomment-8218664141)).

#### Scenario SKILL-7.19: Such a finding without a person

- **GIVEN** a finding as in SKILL-7.18 that nobody accepted
- **WHEN** `/gimli:review <issue>` runs without a person, or with one who has no admin
  permission on the repository
- **THEN** it posts `## Review: blocked` with a line that names the finding and why its
  fix is outside this repository
- **AND** it accepts nothing, returns nothing to Build, other than for a check its own
  fix broke (SKILL-7.9), and the issue stays at `stage:review`
- **AND** its `## AI review` comment does not start the count of SKILL-7.8 again
- **AND** the next run judges every finding that was left open, also when its own
  review does not find it again

**Verified by:** fixture PR #469: `claude -p "/gimli:review 468"` posted [`## Review: blocked`](https://github.com/schalkje/Gimli/pull/469#issuecomment-8218484497) with the finding, made no commit and left the issue at `stage:review`.

## MODIFIED

#### Scenario SKILL-1.12: Review returns a finding to Build

- **GIVEN** an AI review finding whose fix touches a file the change does not
  touch, or changes a spec, the plan, an acceptance criterion or a test
  expectation, and that is not accepted as in SKILL-7.18, in a run that SKILL-7.19
  does not block
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Review: <finding> needs Build, <why>.`
- **AND** it starts `/gimli:build <issue>`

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
  rounds, other than SKILL-7.18
- **AND** its `## AI review` comment lists every finding as fixed, with its
  commit, dismissed, with the reason, or accepted as in SKILL-7.18

The text of SKILL-7.17 is the one of #440, which is merged before this change is
built.

#### Scenario SKILL-8.4: High, or an ADR at low or medium, interactive

- **GIVEN** a pull request that meets the Review exit criteria and is labelled
  `risk:high`, or is labelled `risk:low` or `risk:medium` and adds an ADR
  whose number `main` has not taken, in an interactive session
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it asks the owner whether to merge, naming each comment and
  thumbs-down of a person that may still object, and each finding accepted as in
  SKILL-7.18 with its issue
- **AND** on the owner's instruction it posts
  `Human approval: <owner> instructed the merge on <date>.`, then
  squash-merges and closes the stage
- **AND** without it, it merges nothing and the issue stays at `stage:merge`

## REMOVED

None.

## Retired by this change

None.
