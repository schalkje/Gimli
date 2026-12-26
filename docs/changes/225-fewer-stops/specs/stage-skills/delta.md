# Delta: stage-skills

Part of the [change folder for #225](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-3.13: A CI job that never started

- **GIVEN** CI in which no check failed and every cancelled job ran no step
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it re-runs the run once for that head commit and waits for it
- **AND** its `## Test` comment names the job and why it was re-run
- **AND** after a second cancellation on the same head it posts
  `## Test: blocked` naming the check
- **AND** it never re-runs a job that failed, or was cancelled after a step ran

#### Scenario SKILL-7.10: The change edits the review workflow

- **GIVEN** a pull request that changes
  `.github/workflows/claude-code-review.yml`
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local review without waiting for the workflow
- **AND** its `## AI review` comment names that file as the reason

#### Scenario SKILL-8.10: An objection stops an unattended merge

- **GIVEN** a `risk:low` or `risk:medium` pull request that meets the Review
  exit criteria, and a person's comment on it or its issue, made since the move
  to Plan, that objects, asks for a change or asks a question and that nothing
  later settles, or a person's thumbs-down on the plan, the issue or the pull
  request
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it merges nothing and posts `## Merge: waiting` naming each

#### Scenario SKILL-8.11: The merge is blocked by the permission mode

- **GIVEN** a permission rule or auto mode refuses `gh pr merge`
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: waiting` linking the setting that allows it
- **AND** it tries no other command and changes no setting

#### Scenario SKILL-8.12: Cleanup after a merge

- **GIVEN** `/gimli:merge` merged the pull request in this run
- **WHEN** the change's worktree is clean, holds nothing ignored but
  dependency, build or cache folders, holds no other worktree, is not the main
  worktree, and its branch tip equals the merged head
- **THEN** it removes the worktree and the local branch, without force
- **AND** otherwise it leaves both and its report says why

#### Scenario SKILL-8.13: Medium merges on the standing rule

- **GIVEN** a pull request labelled `risk:medium` that adds no ADR, meets the
  Review exit criteria and has no open objection
- **WHEN** `/gimli:merge <issue>` runs, interactive or not
- **THEN** it posts the `Standing approval:` comment, squash-merges the pinned
  head without a question and closes the stage

### Requirement SKILL-12: Stop only for the owner's decisions

A stage skill SHALL ask the user only about product direction, scope, cost, or
something hard to undo. For `risk:low` and `risk:medium` it SHALL not ask the
user to confirm its own draft. It SHALL record every other open decision it
took, with the reason, under `Decided without asking`.

#### Scenario SKILL-12.1: Refine writes without confirmation

- **GIVEN** an interactive `/gimli:refine` with every question answered and a
  preliminary tier of Low or Medium
- **WHEN** the body is drafted
- **THEN** it writes the body and moves the issue to `stage:plan` without a
  question

#### Scenario SKILL-12.2: Plan posts without confirmation

- **GIVEN** an interactive `/gimli:plan` that scored `risk:low` or
  `risk:medium`
- **WHEN** the plan is drafted
- **THEN** it posts the plan and moves the issue to `stage:build` without a
  question

#### Scenario SKILL-12.3: Build publishes without confirmation

- **GIVEN** an issue labelled `risk:low` or `risk:medium`
- **WHEN** `/gimli:build <issue>` has done the planned steps, interactive or
  not
- **THEN** it pushes, opens or updates the draft pull request and moves the
  issue to `stage:test` without a question

#### Scenario SKILL-12.4: High and critical still ask

- **GIVEN** an issue whose tier is High or Critical
- **WHEN** Refine, Plan or Build would write its draft
- **THEN** it asks the user first, as before

#### Scenario SKILL-12.5: A default is recorded, not asked

- **GIVEN** an open decision that is not about product direction, scope, cost
  or something hard to undo
- **WHEN** Refine or Plan reaches it
- **THEN** it takes its recommendation and lists it with the reason under
  `Decided without asking`

### Requirement SKILL-13: Plan checks what later stages need

`/gimli:plan` SHALL find at Plan what would stop or slow Test later.

#### Scenario SKILL-13.1: No Testing section

- **GIVEN** a base whose `CLAUDE.md` has no level-2 `## Testing` section with
  a backticked command
- **WHEN** `/gimli:plan <issue>` drafts the plan
- **THEN** the plan names the missing section and has a step that adds it

#### Scenario SKILL-13.2: A slow check

- **GIVEN** a check expected to take longer than 10 minutes
- **WHEN** `/gimli:plan <issue>` drafts the Tests table
- **THEN** the table names its expected duration
- **AND** a baseline of old behaviour above that limit is planned only when an
  acceptance criterion requires it

## MODIFIED

#### Scenario SKILL-1.4: Refine hands on to Plan

- **GIVEN** an interactive `/gimli:refine` has written the body and
  moved the issue to `stage:plan`
- **WHEN** it finishes
- **THEN** it starts `/gimli:plan <issue>`

### Requirement SKILL-8: Merge

`/gimli:merge` SHALL squash-merge a pull request whose Review exit criteria hold:
unattended for `risk:low` and `risk:medium` when no person's objection is
open, recording the standing approval first for `risk:medium`, and only on the
owner's explicit instruction in the session for `risk:high`, recording that
instruction before it merges. It SHALL never merge `risk:critical`, and SHALL
leave a pull request that adds an ADR to the owner. It SHALL close the issue's
stage. After a merge it made, it SHALL remove the change's worktree and branch
when nothing can be lost, and start `/gimli:retro <issue>`. It SHALL never
change the branch of the local checkout. A user's instruction in the session
not to merge SHALL hold at every tier.

#### Scenario SKILL-8.1: Low risk merges unattended

- **GIVEN** an issue at `stage:merge` whose pull request is labelled
  `risk:low`, adds no ADR, meets the Review exit criteria and has no open
  objection
- **WHEN** `/gimli:merge <issue>` runs, interactive or not
- **THEN** it squash-merges the pull request without a question
- **AND** it runs `scripts/stage.sh <issue> close "Merged in #<pr>"`

#### Scenario SKILL-8.4: High, or an ADR at medium, interactive

- **GIVEN** a pull request that meets the Review exit criteria and is labelled
  `risk:high`, or is labelled `risk:medium` and adds an ADR, in an interactive
  session
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it asks the owner whether to merge
- **AND** on the owner's instruction it posts
  `Human approval: <owner> instructed the merge on <date>.`, then
  squash-merges and closes the stage
- **AND** without it, it merges nothing and the issue stays at `stage:merge`

#### Scenario SKILL-8.5: High, or an ADR at medium, non-interactive

- **GIVEN** a pull request labelled `risk:high`, or labelled `risk:medium`
  that adds an ADR
- **WHEN** `/gimli:merge <issue>` runs in `claude -p`
- **THEN** it posts `## Merge: waiting` saying the owner's instruction is
  needed, merges nothing, and the issue stays at `stage:merge`

#### Scenario SKILL-8.6: Review not complete

- **GIVEN** a pull request without a `## AI review` comment that is newer than
  its head commit and names that commit as the head it reviewed, with CI not
  green, or with an unresolved review thread
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming what is missing, merges
  nothing, and the issue stays at `stage:merge`

## REMOVED

None.

## Retired by this change

None.
