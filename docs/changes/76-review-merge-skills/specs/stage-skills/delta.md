# Delta: stage-skills

Part of the [change folder for #76](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement SKILL-1: Hand on to the next stage

(Existing requirement; these scenarios are added to it.)

#### Scenario SKILL-1.10: Assess hands on to Review

- **GIVEN** `/assess` has moved the issue to `stage:review`
- **AND** `.claude/skills/review/` exists
- **WHEN** it finishes
- **THEN** it starts `/review <issue>`

#### Scenario SKILL-1.11: Review hands on to Merge

- **GIVEN** `/review` has moved the issue to `stage:merge`
- **WHEN** it finishes
- **THEN** it starts `/merge <issue>`

#### Scenario SKILL-1.12: Review returns a finding to Build

- **GIVEN** an AI review finding whose fix touches a file the change does not
  touch, or changes a spec, the plan, an acceptance criterion or a test
  expectation
- **WHEN** `/review <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Review: <finding> needs Build, <why>.`
- **AND** it starts `/build <issue>`

### Requirement SKILL-7: Review

`/review` SHALL make sure an AI review that is present, complete and current
exists, resolve its findings in rounds that the risk tier caps, record every
finding in the `## AI review` comment, check the other Review exit criteria,
and move the issue to `stage:merge` only when they hold. It SHALL never
merge.

#### Scenario SKILL-7.1: A current review with no findings

- **GIVEN** an issue at `stage:review` whose ready pull request has a Claude
  review comment posted after its head commit, with no findings
- **AND** CI is green, every review thread is resolved, and the
  Documentation section matches the diff
- **WHEN** `/review <issue>` runs
- **THEN** it posts a `## AI review` comment saying the review is present,
  complete and current and has no findings
- **AND** it moves the issue to `stage:merge` and does not merge

#### Scenario SKILL-7.2: No current review

- **GIVEN** the workflow's review skipped, posted nothing, was held, was
  cancelled, or a commit landed after it
- **WHEN** `/review <issue>` runs
- **THEN** it runs the local `/code-review` on the pull request and treats
  its findings as in SKILL-7.3
- **AND** its `## AI review` comment says why the workflow's review did not
  count

#### Scenario SKILL-7.3: Findings fixed in rounds

- **GIVEN** a review with findings whose fixes stay within the files the
  change touches and change no spec, plan, acceptance criterion or test
  expectation
- **WHEN** `/review <issue>` runs
- **THEN** it fixes them in commits, pushes, and reviews again, each round
  after the first looking only at the commits since the previous round
- **AND** it stops when a round finds nothing important, without asking the
  owner between rounds
- **AND** its `## AI review` comment lists every finding as fixed, with its
  commit, or dismissed, with the reason

#### Scenario SKILL-7.4: The round cap

- **GIVEN** important findings left after the last round the tier allows:
  two rounds for `risk:low` (a full review and a pass over the fixes), three
  for `risk:medium`, five for `risk:high` and `risk:critical`
- **WHEN** `/review <issue>` runs
- **THEN** it creates one follow-up issue from the work item template
  listing them
- **AND** its `## AI review` comment records them as moved to that issue,
  with its link

#### Scenario SKILL-7.5: The review workflow failed

- **GIVEN** the AI review workflow run on the head commit failed
- **WHEN** `/review <issue>` runs
- **THEN** it reads the run's failing log lines and names the cause in the
  `## AI review` comment, and for a missing or empty credential names the
  secret to set
- **AND** it falls back to the local review as in SKILL-7.2

#### Scenario SKILL-7.6: Another exit criterion is not met

- **GIVEN** CI is not green, a review thread is unresolved, or the
  Documentation section does not match the diff and the fix is not within
  the change
- **WHEN** `/review <issue>` runs
- **THEN** it posts `## Review: blocked` on the pull request naming the
  criterion
- **AND** the issue stays at `stage:review` and no skill is started

#### Scenario SKILL-7.7: No accidental trigger

- **WHEN** `/review` writes a comment, a note or a commit message
- **THEN** none contains the at-sign followed by `claude`, the text that
  starts `claude.yml`

#### Scenario SKILL-7.8: At most two returns to Build

- **GIVEN** two `Returned from Review:` notes on the issue newer than the
  newest `## AI review` comment, and a finding whose fix needs Build again
- **WHEN** `/review <issue>` runs
- **THEN** it posts `## Review: blocked` naming the finding, with lines
  starting `Return 1:` and `Return 2:` quoting the earlier notes
- **AND** the issue stays at `stage:review` and no skill is started

### Requirement SKILL-8: Merge

`/merge` SHALL squash-merge a pull request whose Review exit criteria hold,
unattended for `risk:low` and only on the owner's explicit instruction in the
session for `risk:medium` and higher, recording that instruction before it
merges, and SHALL close the issue's stage. It SHALL never change the branch
of the local checkout.

#### Scenario SKILL-8.1: Low risk merges unattended

- **GIVEN** an issue at `stage:merge` whose pull request is labelled
  `risk:low`, adds no ADR, and meets the Review exit criteria
- **WHEN** `/merge <issue>` runs, interactive or not
- **THEN** it squash-merges the pull request without a question
- **AND** it runs `scripts/stage.sh <issue> close "Merged in #<pr>"`

#### Scenario SKILL-8.2: An ADR waits for the owner

- **GIVEN** a `risk:low` pull request that adds an ADR whose number `main`
  has not taken
- **WHEN** `/merge <issue>` runs
- **THEN** it does not merge and posts `## Merge: waiting` saying the ADR's
  number is checked against `main` at merge by the owner

#### Scenario SKILL-8.3: An ADR number taken on main

- **GIVEN** a pull request that adds an ADR whose number `main` has taken
  since
- **WHEN** `/merge <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Merge: ADR <number> is taken on main; renumber it.`
- **AND** it starts `/build <issue>`

#### Scenario SKILL-8.4: Medium and higher, interactive

- **GIVEN** a pull request labelled `risk:medium` or higher that meets the
  Review exit criteria, in an interactive session
- **WHEN** `/merge <issue>` runs
- **THEN** it asks the owner whether to merge
- **AND** on the owner's instruction it posts
  `Human approval: <owner> instructed the merge on <date>.`, then
  squash-merges and closes the stage
- **AND** without it, it merges nothing and the issue stays at `stage:merge`

#### Scenario SKILL-8.5: Medium and higher, non-interactive

- **GIVEN** a pull request labelled `risk:medium` or higher
- **WHEN** `/merge <issue>` runs in `claude -p`
- **THEN** it posts `## Merge: waiting` saying the owner's instruction is
  needed, merges nothing, and the issue stays at `stage:merge`

#### Scenario SKILL-8.6: Review not complete

- **GIVEN** a pull request without a `## AI review` comment newer than its
  head commit, with CI not green, or with an unresolved review thread
- **WHEN** `/merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming what is missing, merges
  nothing, and the issue stays at `stage:merge`

#### Scenario SKILL-8.7: The local checkout stays

- **WHEN** `/merge <issue>` runs
- **THEN** the branch of the checkout it runs in is the same afterwards

## MODIFIED

### Requirement SKILL-6: Declared writes

In a session that cannot ask, `/test`, `/evidence`, `/assess`, `/review` and
`/merge` SHALL make only the writes their skill declares, and SHALL not post
a blocked or waiting comment again when nothing has changed.

#### Scenario SKILL-6.1: Non-interactive run

- **WHEN** `/test`, `/evidence`, `/assess`, `/review` or `/merge` runs in
  `claude -p`
- **THEN** every write it makes is one its skill declares for that mode

#### Scenario SKILL-6.2: Repeated blocked run

- **GIVEN** a `## Test: blocked`, `## Evidence: blocked`,
  `## Review: blocked`, `## Merge: blocked` or `## Merge: waiting` comment,
  and no change to the issue or pull request since
- **WHEN** the same skill runs again in `claude -p`
- **THEN** it posts nothing and reports the guard's `skip:` line

## REMOVED

None.

## Retired by this change

None.
