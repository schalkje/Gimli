# Stage skills

Part of the [Gimli specs](../README.md).

- **Prefix:** `SKILL`
- **Implemented by:** the stage skills
  [`refine`](../../../skills/refine/SKILL.md),
  [`plan`](../../../skills/plan/SKILL.md),
  [`build`](../../../skills/build/SKILL.md),
  [`test`](../../../skills/test/SKILL.md),
  [`evidence`](../../../skills/evidence/SKILL.md),
  [`assess`](../../../skills/assess/SKILL.md),
  [`review`](../../../skills/review/SKILL.md) and
  [`merge`](../../../skills/merge/SKILL.md), and the shared
  preamble [`_shared/preamble.md`](../../../skills/_shared/preamble.md) and
  the shared grilling method
  [`_shared/grilling.md`](../../../skills/_shared/grilling.md), and the scripts
  [`scripts/ci.sh`](../../../scripts/ci.sh),
  [`scripts/comments.sh`](../../../scripts/comments.sh),
  [`scripts/gap-record.sh`](../../../scripts/gap-record.sh) and
  [`scripts/short-path.sh`](../../../scripts/short-path.sh);
  checked by [`scripts/tests/skills_test.sh`](../../../scripts/tests/skills_test.sh),
  [`scripts/tests/ci_test.sh`](../../../scripts/tests/ci_test.sh),
  [`scripts/tests/comments_test.sh`](../../../scripts/tests/comments_test.sh),
  [`scripts/tests/gap_record_test.sh`](../../../scripts/tests/gap_record_test.sh)
  and [`scripts/tests/short_path_test.sh`](../../../scripts/tests/short_path_test.sh).
- **Decisions:** [Gimli's ADR 0006](../../adr/0006-stage-skills-hand-on.md),
  [Gimli's ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md),
  [Gimli's ADR 0008](../../adr/0008-one-change-one-worktree.md),
  [Gimli's ADR 0011](../../adr/0011-retro-after-merge.md),
  [Gimli's ADR 0012](../../adr/0012-stop-only-for-the-owners-decisions.md),
  [Gimli's ADR 0014](../../adr/0014-scripts-decide-skills-judge.md),
  [Gimli's ADR 0016](../../adr/0016-a-check-that-never-ran.md) and
  [Gimli's ADR 0017](../../adr/0017-one-record-on-the-short-path.md); the
  stages themselves are defined in [`lifecycle.md`](../../lifecycle.md).

The stage skills run the lifecycle stages of
[`docs/lifecycle.md`](../../lifecycle.md) in Claude Code, one skill per
stage. Each starts with the shared preamble and hands on to the next stage's
skill; on the short path (SKILL-15), `/gimli:test` also does the work of
Evidence and Assess. This spec says what the skills do; `lifecycle.md` says what
the stages are. The spec covers every stage skill from Refine to Merge.

## Requirements

### Requirement SKILL-1: Hand on to the next stage

A stage skill that has moved an issue to the next stage SHALL start that
stage's skill on the same issue in the same session, unless the risk tier
reserves the next step for a human or the next stage has no skill.

#### Scenario SKILL-1.1: Build hands on to Test

- **GIVEN** `/gimli:build` has published and moved the issue to `stage:test`
- **WHEN** it finishes
- **THEN** it starts `/gimli:test <issue>`

**Verified by:** [fixture #99](https://github.com/schalkje/Gimli/issues/99#issuecomment-7455291003): `/build` posted `Stage: build → test` and started `/test 99`.

#### Scenario SKILL-1.2: Test hands on to Evidence

- **GIVEN** `/gimli:test` has moved the issue to `stage:evidence`
- **WHEN** it finishes
- **THEN** it starts `/gimli:evidence <issue>`

**Verified by:** [fixture #85](https://github.com/schalkje/Gimli/issues/85#issuecomment-7455044561) and [fixture #99](https://github.com/schalkje/Gimli/issues/99#issuecomment-7455346281): `/test` posted `Stage: test → evidence` and started `/evidence`.

#### Scenario SKILL-1.3: Evidence hands on to Assess

- **GIVEN** `/gimli:evidence` has moved the issue to `stage:assess`
- **WHEN** it finishes
- **THEN** it starts `/gimli:assess <issue>`

**Verified by:** [fixture #85](https://github.com/schalkje/Gimli/issues/85#issuecomment-7455056596) and [fixture #99](https://github.com/schalkje/Gimli/issues/99#issuecomment-7455352914): `/evidence` posted `Stage: evidence → assess` and started `/assess`.

#### Scenario SKILL-1.4: Refine hands on to Plan

- **GIVEN** an interactive `/gimli:refine` has written the body and
  moved the issue to `stage:plan`
- **WHEN** it finishes
- **THEN** it starts `/gimli:plan <issue>`

**Verified by:** not yet: Refine writes only in an interactive session; verify on the first issue refined with the skills of #225.

#### Scenario SKILL-1.5: Plan hands on to Build at low and medium

- **GIVEN** `/gimli:plan` has posted a `risk:low` or `risk:medium` plan and moved
  the issue to `stage:build`
- **WHEN** it finishes
- **THEN** it starts `/gimli:build <issue>`

**Verified by:** [fixture #99](https://github.com/schalkje/Gimli/issues/99#issuecomment-7455281527): `/plan` posted a `risk:low` plan, `Stage: plan → build` and started `/build 99`.

#### Scenario SKILL-1.6: Plan waits at high and critical

- **GIVEN** `/gimli:plan` has posted a `risk:high` or `risk:critical` plan
- **WHEN** it finishes
- **THEN** the issue stays at `stage:plan`
- **AND** no other skill is started

**Verified by:** [fixture #100](https://github.com/schalkje/Gimli/issues/100): `/plan` posted a `risk:high` plan and left the issue at `stage:plan`, starting nothing.

#### Scenario SKILL-1.7: Plan finds the acknowledgement

- **GIVEN** an issue at `stage:plan` whose `risk:high` plan has a reaction by an
  owner, member or collaborator, or a later comment by one that is not a line
  the skills and scripts write
- **WHEN** `/gimli:plan <issue>` runs in an interactive session
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Plan acknowledged by <login> (<reaction or comment>, <date>).`
- **AND** it starts `/gimli:build <issue>` without drafting a new plan

**Verified by:** [fixture #100](https://github.com/schalkje/Gimli/issues/100#issuecomment-7456583991): after the owner's reaction, `/plan` posted `Plan acknowledged by schalkje (reaction, 2026-12-06).` and started `/build 100`, with one `## Plan` comment.

#### Scenario SKILL-1.8: An unmet exit criterion ends the chain

- **GIVEN** a stage skill that cannot meet one of its stage's exit criteria
- **WHEN** it finishes
- **THEN** the issue stays at its stage
- **AND** no other skill is started

**Verified by:** [fixture PR #83](https://github.com/schalkje/Gimli/pull/83), [PR #90](https://github.com/schalkje/Gimli/pull/90) and [PR #92](https://github.com/schalkje/Gimli/pull/92): blocked runs left the stage and started no skill.

#### Scenario SKILL-1.9: Assess ends the chain until Review has a skill

- **GIVEN** `/gimli:assess` has moved the issue to `stage:review`
- **AND** `skills/review/` does not exist
- **WHEN** it finishes
- **THEN** it reports that Review is next and starts no skill

**Verified by:** [fixture #85](https://github.com/schalkje/Gimli/issues/85#issuecomment-7455065734) and [fixture #99](https://github.com/schalkje/Gimli/issues/99#issuecomment-7455361618): `/assess` moved the issue to Review and reported `Review is next`, starting nothing.

#### Scenario SKILL-1.10: Assess hands on to Review

- **GIVEN** `/gimli:assess` has moved the issue to `stage:review`
- **AND** `skills/review/` exists
- **WHEN** it finishes
- **THEN** it starts `/gimli:review <issue>`

**Verified by:** [fixture #104](https://github.com/schalkje/Gimli/issues/104#issuecomment-7458701244): `/assess` moved the issue to Review and started `/review 104`.

#### Scenario SKILL-1.11: Review hands on to Merge

- **GIVEN** `/gimli:review` has moved the issue to `stage:merge`
- **WHEN** it finishes
- **THEN** it starts `/gimli:merge <issue>`

**Verified by:** [fixture #104](https://github.com/schalkje/Gimli/issues/104#issuecomment-7458710476) and [fixture #106](https://github.com/schalkje/Gimli/issues/106#issuecomment-7458792015): `/review` moved the issue to Merge and started `/merge`.

#### Scenario SKILL-1.12: Review returns a finding to Build

- **GIVEN** an important AI review finding whose fix touches a file the change does not
  touch, or changes a spec, the plan, an acceptance criterion or a test
  expectation, and that is not accepted as in SKILL-7.18, in a run that SKILL-7.19
  does not block
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Review: <finding> needs Build, <why>.`
- **AND** it starts `/gimli:build <issue>`

**Verified by:** [fixture #108](https://github.com/schalkje/Gimli/issues/108#issuecomment-7458755097): `Returned from Review: scripts/tests/fx_sum_test.sh:4 needs Build, ...` and a hand-on to `/build 108`.

### Requirement SKILL-2: Any session may start a stage skill

No stage skill SHALL restrict who may invoke it; each SHALL start with the
shared preamble, whose stage check keeps it from acting on an issue at
another stage.

#### Scenario SKILL-2.1: No skill is reserved for the user

- **WHEN** the frontmatter of every `skills/*/SKILL.md` is read
- **THEN** none sets `disable-model-invocation`

#### Scenario SKILL-2.2: Every stage skill starts with the preamble

- **WHEN** the `skills/<stage>/SKILL.md` of every stage skill is read
- **THEN** each cites `_shared/preamble.md` and names its expected stage as
  `` `stage:<stage>` ``

#### Scenario SKILL-2.3: Started on an issue at another stage

- **GIVEN** an issue at `stage:build`
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it says the issue is not at `stage:test` and changes nothing

**Verified by:** [fixture #87](https://github.com/schalkje/Gimli/issues/87): `/test 87` at `stage:build` said so and wrote nothing (transcript quoted in the Test comment of PR #79).

#### Scenario SKILL-2.4: Refine starts an open issue without a stage label

- **GIVEN** an open issue that has no `stage:*` label and is not a parent issue
- **WHEN** `/gimli:refine <issue>` runs in an interactive session
- **THEN** it moves the issue to `stage:refine` with `stage.sh` and a note that says
  the issue had no stage label
- **AND** it goes on without a question about that
- **AND** a non-interactive run moves no stage, says the label is missing and stops

**Verified by:** fixture runs of `/gimli:refine`: it moved [#370](https://github.com/schalkje/Gimli/issues/370#issuecomment-8150510193) and went on to the gap report; a non-interactive run on [#362](https://github.com/schalkje/Gimli/issues/362) changed nothing (record in `docs/changes/338-refine-unlabelled-issue/fixtures.md`).

#### Scenario SKILL-2.5: Refine leaves a parent issue alone

- **GIVEN** an open issue without a `stage:*` label that has sub-issues, whose newest
  `Stage:` comment by someone with a role moves it to `parent`, or whose body says it
  is a parent issue
- **WHEN** `/gimli:refine <issue>` runs
- **THEN** it says it is a parent issue and changes nothing
- **AND** it does the same, naming the failed read, when it cannot read whether it is
- **AND** it does the same on the number of a pull request, saying that it is one

**Verified by:** fixture runs of `/gimli:refine` that changed nothing: a sub-issue ([#371](https://github.com/schalkje/Gimli/issues/371)), a `→ parent` comment ([#365](https://github.com/schalkje/Gimli/issues/365)), a body that says so ([#369](https://github.com/schalkje/Gimli/issues/369)), a failed read ([#368](https://github.com/schalkje/Gimli/issues/368)) and a pull request (#358) (record in `docs/changes/338-refine-unlabelled-issue/fixtures.md`).

### Requirement SKILL-3: Test

`/gimli:test` SHALL prove every test command of the project, by CI's result
where CI runs the command and by a local run otherwise, wait for CI on the
pull request, fix a failure within the change or return it to Build, record
the result on the pull request, and move the issue to `stage:evidence` only
when the Test exit criteria hold.

#### Scenario SKILL-3.1: Everything passes

- **GIVEN** an issue at `stage:test` with a draft pull request
- **AND** every command under `## Testing` in `CLAUDE.md` passes, in CI
  (SKILL-3.10) or locally (SKILL-3.11), every CI check on the head commit
  passes, and every acceptance criterion has a row in the plan's Tests table
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts a `## Test` comment on the pull request with each
  command's result and where it ran, each CI run's link and result, and the
  `scripts/trace.sh` lines for the scenarios the change touches
- **AND** it moves the issue to `stage:evidence`

**Verified by:** [fixture PR #101](https://github.com/schalkje/Gimli/pull/101): the `## Test` comment with both commands, three CI runs and the trace lines, then `Stage: test → evidence`.

#### Scenario SKILL-3.2: A failure fixed within the change

- **GIVEN** a test command or CI check fails
- **AND** the fix touches only files the change already touches, and changes
  no spec, plan, acceptance criterion or test expectation
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it commits and pushes the fix, and posts a `## Build: deviation`
  comment on the issue with a line `Fixed in Test: <check>`, naming the
  failure and the fix
- **AND** it waits for CI again, runs again the commands CI does not run, and
  continues as in SKILL-3.1 when they pass

**Verified by:** [fixture #85](https://github.com/schalkje/Gimli/issues/85#issuecomment-7454957393): `Fixed in Test: sh scripts/fixture_check.sh`, a fix commit, a green rerun.

#### Scenario SKILL-3.3: Setup change without CI

- **GIVEN** a pull request with no check except the AI review
- **AND** no merged pull request in the repository has a `## Test` comment
  with a line starting `Setup-change exception:`
- **AND** the pull request links an open issue to add CI
- **AND** every test command exits 0
- **WHEN** `/gimli:test <issue>` runs
- **THEN** its `## Test` comment has the full local output and a line
  `Setup-change exception: no CI yet; adding it is #<ci-issue>.`
- **AND** it moves the issue to `stage:evidence`

**Verified by:** [fixture PR #86](https://github.com/schalkje/Gimli/pull/86): `Setup-change exception: no CI yet; adding it is #84.`

#### Scenario SKILL-3.4: Without CI after the exception was used

- **GIVEN** a pull request with no check except the AI review
- **AND** a merged pull request has a `## Test` comment with a
  `Setup-change exception:` line
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts `## Test: blocked` saying the project has no CI and the
  exception is used, linking that pull request
- **AND** the issue stays at `stage:test`

**Verified by:** [fixture PR #98](https://github.com/schalkje/Gimli/pull/98): `## Test: blocked`, the exception used by PR #86.

#### Scenario SKILL-3.5: Setup change without a CI issue

- **GIVEN** a pull request with no check except the AI review, the exception
  not yet used, and no linked open issue to add CI
- **WHEN** `/gimli:test <issue>` runs interactively
- **THEN** it offers to create the CI issue from the work item template
- **AND** on agreement creates it, links it from the pull request and
  continues as in SKILL-3.3
- **AND** in a non-interactive run it posts `## Test: blocked` naming the
  missing issue instead

**Verified by:** not yet: the setup-change exception was used in Gimli by the SKILL-3.3 fixture (PR #86) before 3.5 ran; verify on a project without CI, such as Shifu's next change.

#### Scenario SKILL-3.6: No test commands

- **GIVEN** a `CLAUDE.md` without a `## Testing` section
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts `## Test: blocked` saying the section is missing
- **AND** the issue stays at `stage:test`

**Verified by:** [fixture PR #83](https://github.com/schalkje/Gimli/pull/83): `## Test: blocked`, no `## Testing` section.

#### Scenario SKILL-3.7: A process the skill did not start

- **GIVEN** a test command fails because a process the skill did not start
  holds a file or a port
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it does not stop that process
- **AND** it names the process and posts `## Test: blocked`, or in an
  interactive run asks the owner to stop it and runs the command again

**Verified by:** not yet: no reliable fixture for a process holding a file; verify when it occurs.

#### Scenario SKILL-3.8: A failure that needs Build

- **GIVEN** a test command or CI check fails, and its fix would touch a file
  the change does not touch, or change a spec, the plan, an acceptance
  criterion or a test expectation
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Test: <check> fails, <why>.`
- **AND** it starts `/gimli:build <issue>`

**Verified by:** [fixture #87](https://github.com/schalkje/Gimli/issues/87#issuecomment-7455011662): `Returned from Test: ... fails, ...` and a hand-on to `/build 87`.

#### Scenario SKILL-3.9: Two failed attempts

- **GIVEN** a check that still fails after two attempts to fix it, counted
  from the `Fixed in Test: <check>` lines in `## Build: deviation` comments
  and the `Returned from Test:` notes on the issue that name it and are newer
  than the newest `## Test` comment, so a return to Build counts as an
  attempt and Build's own deviation comments do not
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts a `## Test: blocked` comment on the pull request naming
  the check, its failing lines and both attempts
- **AND** the issue stays at `stage:test` and no other skill is started

**Verified by:** [fixture PR #90](https://github.com/schalkje/Gimli/pull/90): `## Test: blocked` with `Attempt 1:` and `Attempt 2:`.

#### Scenario SKILL-3.10: CI runs the command

- **GIVEN** a test command that a step of a CI job runs on the change's code,
  with nothing that hides its exit status
- **AND** that job passed on the head commit, and its log shows the command
  ran
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it does not run the command locally
- **AND** its `## Test` comment names the command with that CI run's link,
  and the `scripts/trace.sh` lines come from the job's log

**Verified by:** [PR #227](https://github.com/schalkje/Gimli/pull/227): its `## Test` comment names `scripts/trace.sh` as passed in CI with the run link, and no local run was made.

#### Scenario SKILL-3.11: CI does not clearly run the command

- **GIVEN** a test command that no CI job clearly runs, that a step runs with
  its exit status hidden, or whose job was skipped or passed without its log
  showing that the command ran, or a pull request with no check except the AI
  review
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it runs the command locally
- **AND** its `## Test` comment says the command ran locally, and why

**Verified by:** not yet: no real run has had a command CI does not clearly run; the rule was tried on written cases in `docs/changes/220-test-uses-ci/evidence/rule-trial.md`.

#### Scenario SKILL-3.12: One rule for Test and Review

- **GIVEN** the skills under `skills/`
- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** it passes only if `skills/_shared/preamble.md` has a section headed
  "Test commands and CI", and `test` and `review` both cite it

#### Scenario SKILL-3.13: A CI job that never started

- **GIVEN** CI in which no check failed and every cancelled job ran no step
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it re-runs the run, once per run on a head commit, and waits for it
- **AND** its `## Test` comment names the job and why it was re-run
- **AND** after a second cancellation on the same head it goes on as SKILL-3.18 says
- **AND** it never re-runs a job that failed, or was cancelled after a step ran

**Verified by:** [fixture PR #244](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095669800): `claude -p "/gimli:test 240"` re-ran a job cancelled with 0 steps once, waited, and named it in `## Test`; cancelled after a step ran ([comment](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095576522)) or beside a failed job ([comment](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095534242)), it posted `## Test: blocked` with no further re-run (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-3.14: Test finds a conflict with the base

- **GIVEN** an issue at `stage:test` whose pull request conflicts with its base
  branch
- **WHEN** `/gimli:test <issue>` runs
- **THEN** before it runs a test command or waits for CI, it moves the issue to
  `stage:build` with a note that starts with `Conflict:` and names the
  conflicting files
- **AND** when the pull request adds an ADR whose number the base branch has
  taken since, the same note names that number and the file that has it
- **AND** it starts `/gimli:build <issue>`
- **AND** a pull request that is behind its base without a conflict is not
  returned

**Verified by:** [fixture issue #330](https://github.com/schalkje/Gimli/issues/330#issuecomment-8132428952): a conflict in one file and a taken ADR number; `claude -p "/gimli:test 330"` ran no test, returned it to Build with both in the note and invoked `gimli:build`. On [fixture issue #331](https://github.com/schalkje/Gimli/pull/333#issuecomment-8132430433), only behind its base, nothing was returned.

#### Scenario SKILL-3.15: CI runs the command in another form

- **GIVEN** a test command that CI does not cover, and a step of a CI job that
  runs the same tests in another folder, with other arguments or in another
  wording
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it runs the command locally, as in SKILL-3.11
- **AND** its `## Test` comment and its report have a line
  `` Note: CI seems to run `<command>` in another form: `<the step's command>` in <workflow file>, job <job>; the difference is <the folder, the arguments or the wording>. ``
- **AND** the note blocks nothing

**Verified by:** [fixture PR #324](https://github.com/schalkje/Gimli/pull/324#issuecomment-8132399986): CI ran `sh check.sh` in the folder `fixture291` and `CLAUDE.md` lists `sh fixture291/check.sh`; `claude -p "/gimli:test 321"` ran it locally and wrote the note with "the difference is the folder" in the comment and the report.

#### Scenario SKILL-3.16: No note without a similar step

- **GIVEN** a project whose CI runs every listed test command literally, or runs
  nothing like a command it does not cover
- **WHEN** `/gimli:test <issue>` runs
- **THEN** its `## Test` comment has no line starting
  `Note: CI seems to run`

**Verified by:** [fixture PR #323](https://github.com/schalkje/Gimli/pull/323#issuecomment-8132401378): one listed command runs literally in CI and CI runs nothing like the other, only another script; `claude -p "/gimli:test 322"` ran the second locally and wrote no note.

#### Scenario SKILL-3.17: Test passes on a draft without every system

- **GIVEN** a project whose CI leaves a job out while the pull request is a draft
- **WHEN** `/gimli:test <issue>` runs and every check on the head commit passes
- **THEN** it does not wait for the job that is left out
- **AND** it moves the issue to `stage:evidence`

**Verified by:** the Test of #268 itself: on the draft [PR #340](https://github.com/schalkje/Gimli/pull/340#issuecomment-8150343455) CI had no macOS job, and Test passed on Linux and Windows.

#### Scenario SKILL-3.18: A CI job that never ran, also after its re-run

- **GIVEN** a check that **never ran**: its job was cancelled before any step ran,
  again after its one re-run, and, leaving out `review`, no other check failed, is
  pending or was cancelled in another way, and every other job of its run
  passed, at least one, where a job that only chooses the systems counts only when
  a check that runs the tests passed too
- **WHEN** `/gimli:test <issue>` reads CI
- **THEN** it goes on, and its `## Test` comment names the check as never run
- **AND** a test command that only such a job runs is run locally
- **AND** with no other job in that run, or one that did not pass, instead, it posts `## Test: blocked`

**Verified by:** fixture runs of `/gimli:test`: with a check that never ran it ran the job's command locally, named the check in `## Test` and went on ([comment](https://github.com/schalkje/Gimli/pull/389#issuecomment-8157886709)); with no check passed it posted `## Test: blocked` ([comment](https://github.com/schalkje/Gimli/pull/391#issuecomment-8157928079)) (record in `docs/changes/375-check-never-ran/fixtures.md`).

### Requirement SKILL-4: Evidence

`/gimli:evidence` SHALL fill every section of the pull request template except
Risk assessment from the issue, the plan, the Build deviation comments and
the Test comment, and mark the pull request ready only when the Evidence exit
criteria hold.

#### Scenario SKILL-4.1: Complete evidence

- **GIVEN** an issue at `stage:evidence` whose pull request has a `## Test`
  comment
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** the pull request body has one evidence row per `AC<n>`, a
  Documentation section listing the documents updated, the Test output, the
  known limitations and a digest of the deviations, and an untouched Risk
  assessment section
- **AND** it marks the pull request ready and moves the issue to
  `stage:assess`

**Verified by:** [fixture PR #86](https://github.com/schalkje/Gimli/pull/86) and [PR #101](https://github.com/schalkje/Gimli/pull/101): body filled, marked ready, `Stage: evidence → assess`.

#### Scenario SKILL-4.2: A criterion without evidence

- **GIVEN** an acceptance criterion with no evidence in the plan's Tests
  table, the Test comment or the diff
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** it writes the body with that row marked missing
- **AND** posts `## Evidence: blocked` naming the criterion, leaves the pull
  request a draft and the issue at `stage:evidence`

**Verified by:** [fixture PR #92](https://github.com/schalkje/Gimli/pull/92): the AC2 row begins `missing`, `## Evidence: blocked`, still a draft.

#### Scenario SKILL-4.3: No documentation entry

- **GIVEN** a change whose diff updates no document and whose plan gives no
  `None, because <reason>`
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** it posts `## Evidence: blocked` saying the Documentation section
  would be empty or a bare `None`
- **AND** leaves the pull request a draft and the issue at `stage:evidence`

**Verified by:** [fixture PR #92](https://github.com/schalkje/Gimli/pull/92): `## Evidence: blocked` names the bare `None` Documentation entry.

#### Scenario SKILL-4.4: Image evidence

- **GIVEN** evidence that is an image, such as a screenshot the plan names
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** it commits the image to `docs/changes/<n>-<slug>/evidence/`, or
  `docs/evidence/<n>/` for a change without a change folder, and pushes it
- **AND** links it from the body as
  `https://github.com/<owner>/<repo>/blob/<sha>/<path>?raw=true`

**Verified by:** not yet: no change with image evidence yet; verify on the first one, such as a Shifu screenshot.

#### Scenario SKILL-4.5: Evidence finds a conflict with the base

- **GIVEN** an issue at `stage:evidence` whose pull request conflicts with its
  base branch
- **WHEN** `/gimli:evidence <issue>` runs
- **THEN** it returns the issue to Build as in SKILL-3.14, before it writes the
  pull request body

**Verified by:** [fixture issue #329](https://github.com/schalkje/Gimli/issues/329#issuecomment-8132426567): `claude -p "/gimli:evidence 329"` returned it to Build with the file in the note, left the pull request a draft with its body unchanged and invoked `gimli:build`.

### Requirement SKILL-5: Assess

`/gimli:assess` SHALL score the pull request's diff against
`docs/risk-assessment.md`, set the tier on the pull request, record it in the
Risk assessment section, and move the issue to `stage:review`.

#### Scenario SKILL-5.1: Same tier as Plan

- **GIVEN** an issue at `stage:assess` whose diff scores the tier set at Plan
- **WHEN** `/gimli:assess <issue>` runs
- **THEN** the Risk assessment section has the tier, a row per dimension and
  a justification saying the tier is unchanged
- **AND** it runs `scripts/risk.sh <pr> <tier>` and moves the issue to
  `stage:review`

**Verified by:** [fixture PR #86](https://github.com/schalkje/Gimli/pull/86): `risk:low`, `unchanged from Plan`, `Stage: assess → review`.

#### Scenario SKILL-5.2: Higher than Plan

- **GIVEN** a diff that scores higher than the tier set at Plan
- **WHEN** `/gimli:assess <issue>` runs
- **THEN** it sets the higher tier on the pull request and says in the
  justification what raised it

**Verified by:** [fixture PR #96](https://github.com/schalkje/Gimli/pull/96) and [PR #101](https://github.com/schalkje/Gimli/pull/101): raised to `risk:high`; the issue kept its Plan label.

#### Scenario SKILL-5.3: Lower than Plan

- **GIVEN** a diff that scores lower than the tier set at Plan
- **WHEN** `/gimli:assess <issue>` runs
- **THEN** it sets the Plan tier on the pull request
- **AND** records the lower tier and its reason as a proposal for the owner
  in the justification

**Verified by:** [fixture PR #94](https://github.com/schalkje/Gimli/pull/94): the Plan's `risk:high` kept, `Proposal for the owner: risk:low`.

#### Scenario SKILL-5.4: A tier raised on the pull request

- **GIVEN** a pull request whose `risk:*` label is higher than the issue's and than the
  score of the diff
- **WHEN** `/gimli:assess <issue>` runs
- **THEN** it keeps the pull request's tier, also where SKILL-5.1 or SKILL-5.3 asks for the
  tier set at Plan
- **AND** records the lower score as a proposal for the owner

**Verified by:** not yet: no pull request has been raised above its score before Assess.

### Requirement SKILL-6: Declared writes

In a session that cannot ask, `/gimli:test`, `/gimli:evidence`,
`/gimli:assess`, `/gimli:review` and `/gimli:merge` SHALL make only the writes their skill declares, and SHALL not post
a blocked or waiting comment again when nothing has changed.

#### Scenario SKILL-6.1: Non-interactive run

- **WHEN** `/gimli:test`, `/gimli:evidence`, `/gimli:assess`,
  `/gimli:review` or `/gimli:merge` runs in
  `claude -p`
- **THEN** every write it makes is one its skill declares for that mode

**Verified by:** [fixture PR #83](https://github.com/schalkje/Gimli/pull/83) and the other `claude -p` runs: only declared writes (transcripts summarised in the Test comment of PR #79). For /review and /merge: the `claude -p` runs on #76's fixtures #104 to #120, and the repeat on [PR #121](https://github.com/schalkje/Gimli/pull/121) that posted nothing.

#### Scenario SKILL-6.2: Repeated blocked run

- **GIVEN** a `## Test: blocked`, `## Evidence: blocked`,
  `## Review: blocked`, `## Merge: blocked` or `## Merge: waiting` comment,
  and no change to the issue or pull request since
- **WHEN** the same skill runs again in `claude -p`
- **THEN** it posts nothing and reports the guard's `skip:` line

**Verified by:** [fixture PR #83](https://github.com/schalkje/Gimli/pull/83): the repeated run posted nothing and quoted the guard's `skip:` line. For /review and /merge: the `claude -p` runs on #76's fixtures #104 to #120, and the repeat on [PR #121](https://github.com/schalkje/Gimli/pull/121) that posted nothing.

### Requirement SKILL-7: Review

`/gimli:review` SHALL make sure an AI review that is present, complete and current
exists, resolve its findings in rounds that the risk tier caps, record every
finding in the `## AI review` comment, check the other Review exit criteria,
and move the issue to `stage:merge` only when they hold. It SHALL never
merge.

#### Scenario SKILL-7.1: A current review with no findings

- **GIVEN** an issue at `stage:review` whose ready pull request is at `risk:low`
  and has a Claude review comment posted after its head commit, with no findings
- **AND** CI is green, every review thread is resolved, and the
  Documentation section matches the diff
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts a `## AI review` comment saying the review is present,
  complete and current and has no findings
- **AND** it moves the issue to `stage:merge` and does not merge

**Verified by:** [fixture PR #105](https://github.com/schalkje/Gimli/pull/105#issuecomment-7458709536): the workflow's review on the head counted, no findings, `Stage: review → merge`.

#### Scenario SKILL-7.2: No current review

- **GIVEN** the workflow's review skipped, posted nothing, was held, was
  cancelled, or a commit landed after it
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local `/code-review` on the pull request and treats
  its findings as in SKILL-7.3
- **AND** its `## AI review` comment says why the workflow's review did not
  count

**Verified by:** not yet: on every fixture of #76 the workflow's review counted, so the local review ran only as a later round (PR #107); a pull request whose workflow review does not count is verified on first real use.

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

**Verified by:** [fixture PR #529](https://github.com/schalkje/Gimli/pull/529#issuecomment-8302281976) at `risk:low`: round 1 a local review of the whole diff, its finding fixed in place in f91b8e7, round 2 a local review of `3a7d2b7..f91b8e7`, no question to the owner.

#### Scenario SKILL-7.4: The round cap

- **GIVEN** important findings left after the last round the tier allows:
  two rounds for `risk:low` (a full review and a pass over the fixes), three
  for `risk:medium`, five for `risk:high` and `risk:critical`
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it creates one follow-up issue from the work item template
  listing them, or uses the open one that an earlier Review of the pull
  request made for the findings that one holds or can still take
- **AND** its `## AI review` comment records them as moved to that issue,
  with its link

**Verified by:** [fixture PR #107](https://github.com/schalkje/Gimli/pull/107#issuecomment-7458790939): an important finding left at the `risk:low` cap of two rounds moved to follow-up issue #124.

#### Scenario SKILL-7.5: The review workflow failed

- **GIVEN** the AI review workflow run on the head commit failed
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it reads the run's failing log lines and names the cause in the
  `## AI review` comment, and for a missing or empty credential names the
  secret to set
- **AND** it falls back to the local review as in SKILL-7.2

**Verified by:** not yet: no failed review workflow run could be produced safely in Gimli; verify on the first real failure, such as Shifu's empty-secret run.

#### Scenario SKILL-7.6: Another exit criterion is not met

- **GIVEN** CI is not green other than by a check that never ran (SKILL-7.16),
  a review thread is unresolved, or the Documentation section does not match the diff and the fix is not within
  the change
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts `## Review: blocked` on the pull request naming the
  criterion
- **AND** the issue stays at `stage:review` and no skill is started

**Verified by:** [fixture PR #113](https://github.com/schalkje/Gimli/pull/113#issuecomment-7458755475): `## Review: blocked` on a person's unresolved thread.

#### Scenario SKILL-7.7: No accidental trigger

- **WHEN** `/gimli:review` writes a comment, a note or a commit message
- **THEN** none contains the at-sign followed by `claude`, the text that
  starts `claude.yml`

**Verified by:** [fixture PR #107](https://github.com/schalkje/Gimli/pull/107#issuecomment-7458790939) and every other comment, note and commit of #76's fixture runs (#104 to #124): no trigger text, and all 40 `claude.yml` runs in that window skipped.

#### Scenario SKILL-7.8: At most two returns to Build

- **GIVEN** two `Returned from Review:` notes on the issue newer than the
  newest `## AI review` comment, and a finding whose fix needs Build again
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it posts `## Review: blocked` naming the finding, with lines
  starting `Return 1:` and `Return 2:` quoting the earlier notes
- **AND** the issue stays at `stage:review` and no skill is started

**Verified by:** [fixture PR #111](https://github.com/schalkje/Gimli/pull/111#issuecomment-7458755127): `## Review: blocked` refusing a third return, with `Return 1:` and `Return 2:` lines.

#### Scenario SKILL-7.9: CI fails on a fix made in Review

- **GIVEN** a fix `/gimli:review` committed and pushed, and a CI check that
  fails because of it
- **WHEN** the check has finished
- **THEN** it runs `scripts/stage.sh <issue> build` with a note
  `Returned from Review: <check> fails after <sha>, <why>.`
- **AND** the commit stays on the branch, with no force push
- **AND** the return counts towards the two of SKILL-7.8, which also blocks a
  third return for a failed check
- **AND** a check that fails for another reason, or is cancelled and may not be
  re-run (SKILL-7.15) and is not one that never ran (SKILL-7.16), is an unmet
  criterion as in SKILL-7.6

**Verified by:** not yet: no Review run has pushed a fix that then failed in CI; verify on the first real occurrence.

#### Scenario SKILL-7.10: The change edits the review workflow

- **GIVEN** a pull request that changes
  `.github/workflows/claude-code-review.yml`
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local review without waiting for the workflow
- **AND** its `## AI review` comment names that file as the reason

**Verified by:** [fixture PR #252](https://github.com/schalkje/Gimli/pull/252#issuecomment-8095565980): `claude -p "/gimli:review 251"` started the local review while the `review` job was still running, and `## AI review` names the changed workflow file as the reason (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-7.11: Review answers a request in Claude's thread

- **GIVEN** an unresolved thread Claude started, in which a person asked for a
  change that this run made
- **WHEN** `/gimli:review <issue>` checks the review threads
- **THEN** it replies in that thread with the first line `## Review: answered`
  and the commit, and resolves the thread
- **AND** no person has to write there for Review to finish

**Verified by:** [fixture PR #278](https://github.com/schalkje/Gimli/pull/278#discussion_r5066269793): asked in a thread of the Claude app to rename a variable, `claude -p "/gimli:review 275"` did it in 9cc7db7, replied there with `## Review: answered` and that commit, resolved the thread and moved the issue to `stage:merge` without another word from a person; `/gimli:merge 275` then found the request settled (record in `docs/changes/266-tested-comment-reads/fixtures.md`).

#### Scenario SKILL-7.12: Another bot replies in a thread

- **GIVEN** an unresolved thread Claude started, whose finding is handled, with
  a reply by another bot
- **WHEN** `/gimli:review <issue>` checks the review threads
- **THEN** the reply is no open objection and the thread is resolved

**Verified by:** not yet: needs a second bot in a review thread; verify on the first pull request that has one. SKILL-14.4 tests the rule.

#### Scenario SKILL-7.13: Review finds a conflict with the base

- **GIVEN** an issue at `stage:review` whose pull request conflicts with its
  base branch
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it returns the issue to Build as in SKILL-3.14, before it waits for
  the workflow's review
- **AND** the return does not count towards the two of SKILL-7.8

**Verified by:** [fixture issue #328](https://github.com/schalkje/Gimli/issues/328#issuecomment-8132427867): already returned from Review twice; `claude -p "/gimli:review 328"` still returned it to Build, looked for no review and invoked `gimli:build`.

#### Scenario SKILL-7.14: A clean workflow review at high risk

- **GIVEN** a pull request at `risk:high` or `risk:critical` whose workflow review
  counts, with no finding or no important one that needs Build
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local `/code-review` on the whole diff as the next round,
  within the cap of SKILL-7.4, and treats its findings as in SKILL-7.3
- **AND** its `## AI review` comment names both reviews and says that the local
  one covered the whole diff

**Verified by:** [fixture issue #326](https://github.com/schalkje/Gimli/issues/326#issuecomment-8132825205) at `risk:high`: the workflow's [review of PR #327](https://github.com/schalkje/Gimli/pull/327#issuecomment-8132402106) found nothing, `claude -p "/gimli:review 326"` then ran `/code-review high 327` on the whole diff, and its finding returned the issue to Build. The run ended before an `## AI review` comment; its two lines are checked in the skill's text.

#### Scenario SKILL-7.15: Review waits for the run that marking ready starts

- **GIVEN** a ready pull request in a project whose CI listens for
  `ready_for_review`
- **WHEN** `/gimli:review <issue>` checks CI
- **THEN** it waits until CI has started on the head commit since the pull request
  was marked ready and every such run has finished, and then reads the checks
- **AND** a check that passed on the head commit in an earlier run counts
- **AND** a run that ended before all its jobs were there does not count, and Review
  does not wait for it
- **AND** it re-runs a job that never started, once per run on a head commit, as
  in SKILL-3.13

**Verified by:** the Review of #268 itself: marking [PR #340](https://github.com/schalkje/Gimli/pull/340) ready started [run 52295821346](https://github.com/schalkje/Gimli/actions/runs/52295821346) on the same commit, and Review waited for its three jobs; `ci.sh rerun` re-ran a job that never started once on [PR #341](https://github.com/schalkje/Gimli/pull/341) (record in `docs/changes/268-macos-when-ready/fixtures.md`).

#### Scenario SKILL-7.16: Review with a check that never ran

- **GIVEN** a check that never ran as in SKILL-3.18
- **WHEN** `/gimli:review <issue>` reads CI
- **THEN** CI does not block it, and `## AI review` names the check as never run

**Verified by:** fixture run of `/gimli:review`: the `## AI review` names the check that never ran, and the issue went to Merge ([comment](https://github.com/schalkje/Gimli/pull/393#issuecomment-8157995171)) (record in `docs/changes/375-check-never-ran/fixtures.md`).

#### Scenario SKILL-7.17: A clean workflow review at medium risk

- **GIVEN** a pull request at `risk:medium` whose workflow review counts, with no
  finding or no important one that needs Build
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it runs the local `/code-review` on the whole diff as the next round,
  within the cap of SKILL-7.4, and treats its findings as in SKILL-7.3
- **AND** its `## AI review` comment names both reviews and says that the local
  one covered the whole diff
- **AND** at `risk:low` no such round is added

**Verified by:** issue #439 at `risk:medium`: the workflow's [review of PR #443](https://github.com/schalkje/Gimli/pull/443#issuecomment-8186928144) found nothing, `claude -p "/gimli:review 439"` then ran `/code-review high 443` on the whole diff, and its findings [returned the issue to Build](https://github.com/schalkje/Gimli/issues/439#issuecomment-8192471390). The run ended before an `## AI review` comment; its lines are checked in the skill's text.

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

#### Scenario SKILL-7.20: The local review finds only a nit

- **GIVEN** a pull request, at any tier, in which a local review of the whole diff
  finds a nit, as step 4 of the skill defines it, and nothing important
- **WHEN** `/gimli:review <issue>` runs that review
- **THEN** it asks the local review for its nits, in this and every other local
  round
- **AND** its `## AI review` comment records the nit as fixed, with its commit, or
  dismissed, with the reason, and does not say `No findings.`
- **AND** it starts no further local round because of the nit
- **AND** it judges each finding by step 4, whatever severity `code-review` gave it and
  however old the code is

**Verified by:** fixture PR #509 at `risk:low`: `claude -p "/gimli:review 508"` on Opus 5.6 called `code-review` with `medium 509 --include-nits --max-findings all`, and its [`## AI review`](https://github.com/schalkje/Gimli/pull/509#issuecomment-8261287423) records the one nit, a doubled word, as fixed in 0967a2c after one round.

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
- **AND** of the local review's findings it counts a fault that these commits caused,
  triggered or made worse, wherever it stands; a fault that the pull request brought, on a
  line these commits changed; and a gap in an earlier fix, wherever it stands
- **AND** it dismisses any other, with the reason that it is not about these commits
- **AND** its `## AI review` comment names the scope of the round

**Verified by:** fixture PR #529 at `risk:low`: `claude -p "/gimli:review 528"` on Opus 5.6 called `code-review` with `medium 529 --include-nits --max-findings all`, fixed a finding in place, then called it with `medium 3a7d2b7367d63eb948524e1a674592e4e283be33..f91b8e7070425410d2e9dd5cb5d708db412a46db --include-nits --max-findings all --include-pre-existing` and searched the repository itself for other places of the fixed rule. Its [`## AI review`](https://github.com/schalkje/Gimli/pull/529#issuecomment-8302281976) names that scope, and dismisses both findings of round 2, which were about older faults, as not about these commits. Round 1 had found every place, so what happens to a place that only the search finds, and to a finding of round 2 that counts, is checked in the skill's text.

### Requirement SKILL-8: Merge

`/gimli:merge` SHALL squash-merge a pull request whose Review exit criteria hold:
unattended for `risk:low` and `risk:medium` when it adds no ADR and no
person's objection is open, recording the standing approval first for
`risk:medium`, and only on the owner's explicit instruction in the session for
`risk:high` and for a pull request that adds an ADR, recording that
instruction before it merges. It SHALL never merge `risk:critical`. It SHALL
close the issue's stage. After a merge it made, it SHALL remove the change's
worktree and branch when nothing can be lost, and start `/gimli:retro <issue>`.
It SHALL never change the branch of the local checkout. A user's instruction in
the session not to merge SHALL hold at every tier.

#### Scenario SKILL-8.1: Low risk merges unattended

- **GIVEN** an issue at `stage:merge` whose pull request is labelled
  `risk:low`, adds no ADR, meets the Review exit criteria and has no open
  objection
- **WHEN** `/gimli:merge <issue>` runs, interactive or not
- **THEN** it squash-merges the pull request without a question
- **AND** it runs `scripts/stage.sh <issue> close "Merged in #<pr>"`

**Verified by:** [fixture PR #105](https://github.com/schalkje/Gimli/pull/105) and [PR #107](https://github.com/schalkje/Gimli/pull/107): `risk:low` merged into `fixture/base-76` with no question, pinned to the head, and the issue closed; [PR #260](https://github.com/schalkje/Gimli/pull/260): the same once its objections were settled, with no approval comment (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-8.3: An ADR number taken on main

- **GIVEN** a pull request that adds an ADR whose number `main` has taken
  since
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Returned from Merge: ADR <number> is taken on main; renumber it.`
- **AND** it starts `/gimli:build <issue>`

**Verified by:** [fixture #118](https://github.com/schalkje/Gimli/issues/118#issuecomment-7458754554): `Returned from Merge: ADR 0006 is taken on main; renumber it.` and a hand-on to `/build 118`.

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

**Verified by:** interactive runs of #294 at `risk:low` with an ADR: on [fixture PR #298](https://github.com/schalkje/Gimli/pull/298#issuecomment-8129015596) the question named an open request, and on the owner's yes the `Human approval:` comment came before the merge; on [PR #299](https://github.com/schalkje/Gimli/pull/299) the owner answered no and nothing was merged or written (record in `docs/changes/294-merge-low-adr/fixtures.md`).

#### Scenario SKILL-8.5: High, or an ADR at low or medium, non-interactive

- **GIVEN** a pull request labelled `risk:high`, or labelled `risk:low` or
  `risk:medium` that adds an ADR whose number `main` has not taken
- **WHEN** `/gimli:merge <issue>` runs in `claude -p`
- **THEN** it posts `## Merge: waiting` saying the owner's instruction is
  needed, merges nothing, and the issue stays at `stage:merge`

**Verified by:** [fixture PR #243](https://github.com/schalkje/Gimli/pull/243#issuecomment-8095451852) (`risk:high` on the issue, then [`risk:critical`](https://github.com/schalkje/Gimli/pull/243#issuecomment-8095538423)) and [PR #247](https://github.com/schalkje/Gimli/pull/247#issuecomment-8095452492) (`risk:medium`, adds an ADR): `## Merge: waiting`, nothing merged, still `stage:merge` (record in `docs/changes/225-fewer-stops/fixtures.md`). At `risk:low` with an ADR: the same on [PR #299](https://github.com/schalkje/Gimli/pull/299#issuecomment-8128886940) (record in `docs/changes/294-merge-low-adr/fixtures.md`).

#### Scenario SKILL-8.6: Review not complete

- **GIVEN** a pull request without a `## AI review` comment that is newer than
  its head commit and names that commit as the head it reviewed, with CI not
  green other than by a check that never ran (SKILL-8.20), or with an unresolved review thread
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming what is missing, merges
  nothing, and the issue stays at `stage:merge`

**Verified by:** [fixture PR #115](https://github.com/schalkje/Gimli/pull/115#issuecomment-7458751699): `## Merge: blocked` with one line for a person's unresolved thread; [fixture PR #235](https://github.com/schalkje/Gimli/pull/235#issuecomment-8095450282): the same for an `## AI review` comment newer than the head that names another commit (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-8.7: The local checkout stays

- **WHEN** `/gimli:merge <issue>` runs
- **THEN** the branch of the checkout it runs in is the same afterwards

**Verified by:** [fixture PR #105](https://github.com/schalkje/Gimli/pull/105) and every other `/merge` run of #76: the run's checkout was on the same branch before and after, and `main` stayed at d9a13c4.

#### Scenario SKILL-8.8: Merge hands on to Retro

- **GIVEN** `/gimli:merge` merged the pull request and closed the issue's
  stage in this run
- **WHEN** it finishes
- **THEN** it starts `/gimli:retro <issue>`

**Verified by:** [fixture #194](https://github.com/schalkje/Gimli/issues/194#issuecomment-7885947621): `claude -p "/gimli:merge 194"` squash-merged PR #202 into `fixture/base-retro`, posted `Stage: merge → close`, then called the Skill tool with `gimli:retro` and `194`, which posted [`## Retro`](https://github.com/schalkje/Gimli/issues/194#issuecomment-7885969623) (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario SKILL-8.9: No retro without a merge

- **GIVEN** `/gimli:merge` posted `## Merge: blocked` or `## Merge: waiting`,
  returned the issue to Build, or the owner declined the merge
- **WHEN** it finishes
- **THEN** it starts no retro

**Verified by:** [fixture PR #203](https://github.com/schalkje/Gimli/pull/203#issuecomment-7885868495) (`## Merge: blocked`), [PR #204](https://github.com/schalkje/Gimli/pull/204#issuecomment-7885886756) (`## Merge: waiting`), [fixture #197](https://github.com/schalkje/Gimli/issues/197#issuecomment-7885909568) (`Stage: merge → build`, its hand-on to Build denied by the run's permissions): no `claude -p` run called a retro skill; the owner's declined merge needs an interactive session (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario SKILL-8.10: An objection stops an unattended merge

- **GIVEN** a `risk:low` or `risk:medium` pull request that adds no ADR and
  meets the Review exit criteria, and a person's comment on it or its issue,
  made since the move to Plan, that objects, asks for a change or asks a
  question and that nothing later settles, or a person's thumbs-down on the
  plan, the issue or the pull request
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it merges nothing and posts `## Merge: waiting` naming each

**Verified by:** [fixture PR #236](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095454907): `## Merge: waiting` quotes a request, a doubt, an open question and a thumbs-down, and leaves out a settled objection, one from before Plan and a skill's own comments; [fixture PR #260](https://github.com/schalkje/Gimli/pull/260#issuecomment-8096202873) at `risk:low`: the same for a comment under `## Review`, one starting `Risk: this breaks` and a thumbs-down on the issue; [fixture PR #263](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097575841): a reply in a resolved thread, an objection edited into a comment from before Plan and a question edited after its answer are quoted, and a resolved opening comment and an answered question are not (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-8.11: The merge is blocked by the permission mode

- **GIVEN** a permission rule or auto mode refuses `gh pr merge`
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: waiting` linking the setting that allows it
- **AND** it tries no other command and changes no setting

**Verified by:** [fixture PR #248](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095486884): with `gh pr merge` denied by a permission rule, one refused try, then `## Merge: waiting` linking `autoMode.allow`, no other command and unchanged settings; a refusal by auto mode itself was not seen (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-8.12: Cleanup after a merge

- **GIVEN** `/gimli:merge` merged the pull request in this run
- **WHEN** the change's worktree is clean, holds nothing ignored but
  dependency, build or cache folders, holds no other worktree, is not the main
  worktree, and its branch tip equals the merged head
- **THEN** it removes the worktree and the local branch, without force
- **AND** when git fails to remove the worktree but has dropped its registration
  and left its folder empty or gone, it still removes the branch, and removes the
  empty folder or names it in its report
- **AND** otherwise it leaves both and its report says why

**Verified by:** fixture PRs [#236](https://github.com/schalkje/Gimli/pull/236) and [#235](https://github.com/schalkje/Gimli/pull/235) (worktree and branch removed, the second with an ignored folder), [#233](https://github.com/schalkje/Gimli/pull/233) (untracked file), [#234](https://github.com/schalkje/Gimli/pull/234) (ignored `.env`), [#245](https://github.com/schalkje/Gimli/pull/245) (tip not the merged head), [#246](https://github.com/schalkje/Gimli/pull/246) (main worktree), [#258](https://github.com/schalkje/Gimli/pull/258) (ignored `data/`) and [#257](https://github.com/schalkje/Gimli/pull/257) (another worktree inside it): the last six kept everything and the report said why (record in `docs/changes/225-fewer-stops/fixtures.md`). On Windows, after a removal that git could not finish: [#480](https://github.com/schalkje/Gimli/pull/480) (a process held the emptied folder: branch removed, folder named in the report), [#479](https://github.com/schalkje/Gimli/pull/479) (the process ended: branch and folder removed), [#478](https://github.com/schalkje/Gimli/pull/478) (a file was left: folder and branch kept) and [#481](https://github.com/schalkje/Gimli/pull/481) (locked, still registered: both kept); [#477](https://github.com/schalkje/Gimli/pull/477): a session whose shell had worked in the worktree removed it and the branch.

#### Scenario SKILL-8.13: Medium merges on the standing rule

- **GIVEN** a pull request labelled `risk:medium` that adds no ADR, meets the
  Review exit criteria and has no open objection
- **WHEN** `/gimli:merge <issue>` runs, interactive or not
- **THEN** it posts the `Standing approval:` comment, squash-merges the pinned
  head without a question and closes the stage

**Verified by:** [fixture PR #236](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095515509): `claude -p "/gimli:merge 229"` posted `Standing approval:`, squash-merged the pinned head into `fixture/base-225` and closed the stage; [fixture PR #263](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097601338): the same once a later comment had settled each open objection; not yet seen in an interactive session (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-8.14: The objections cannot be read

- **GIVEN** a read of the comments, reviews, threads or reactions that fails or
  is incomplete
- **WHEN** `/gimli:merge <issue>` runs at `risk:low` or `risk:medium`
- **THEN** it merges nothing and posts `## Merge: blocked` with the error

**Verified by:** [fixture PR #277](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120301716): with a failing read of the review threads, `claude -p "/gimli:merge 276"` at `risk:low` merged nothing and posted `## Merge: blocked` with the error line of `comments.sh`; without that failure it merged. SKILL-14.2 tests the other reads (record in `docs/changes/266-tested-comment-reads/fixtures.md`).

#### Scenario SKILL-8.15: An outsider writes a standing approval

- **GIVEN** a `risk:medium` pull request with a comment starting
  `Standing approval:` by someone without a role in the repository
- **WHEN** `/gimli:merge <issue>` merges on the standing rule
- **THEN** it posts its own `Standing approval:` comment first

**Verified by:** not yet: needs an account without a role; verify when one is available. SKILL-14.1 tests the rule.

#### Scenario SKILL-8.16: An edited record is judged by its current text

- **GIVEN** a pull request that `/gimli:merge` may merge unattended, and a skill's
  own comment on it that was edited, which quotes a settled objection, or from
  which a person removed their objection
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** neither the quote nor the removed words hold the merge
- **AND** a person's words that object and are still in the comment do, whether
  they were there from the start or came with an edit
- **AND** when GitHub no longer has the first text of the comment, all of it is in
  doubt: what objects or asks for something in it holds the merge

**Verified by:** fixture runs of `/gimli:merge`: a quote of a settled objection ([PR #343](https://github.com/schalkje/Gimli/pull/343)) and a removed objection ([PR #347](https://github.com/schalkje/Gimli/pull/347)) did not hold the merge; an objection added beside such a quote did ([comment](https://github.com/schalkje/Gimli/pull/346#issuecomment-8149415752)) (record in `docs/changes/285-judge-current-text/fixtures.md`).

#### Scenario SKILL-8.17: No CI run since the pull request became ready

- **GIVEN** a pull request whose checks are green, in a project whose CI listens
  for `ready_for_review`, and no CI run started on its head commit since it was
  last marked ready, or one that has not finished, or one that ended before all
  its jobs were there
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it posts `## Merge: blocked` naming that, and merges nothing
- **AND** it does the same when it cannot read whether such a run exists
- **AND** in a project whose CI does not listen for `ready_for_review` nothing
  changes

**Verified by:** fixture runs of `/gimli:merge`: without a run since ready ([comment](https://github.com/schalkje/Gimli/pull/355#issuecomment-8150036571)) and when the runs could not be read ([comment](https://github.com/schalkje/Gimli/pull/354#issuecomment-8150041744)) it posted `## Merge: blocked`; with a CI that does not listen it merged ([PR #356](https://github.com/schalkje/Gimli/pull/356)) (record in `docs/changes/268-macos-when-ready/fixtures.md`).

#### Scenario SKILL-8.18: One script reads the criteria of Merge

- **WHEN** `/gimli:merge <issue>` checks the Review exit criteria
- **THEN** it runs `scripts/merge-check.sh <issue> <pr>`, which prints each
  criterion as met, or with the line that says what is missing, and checks the
  others too
- **AND** each such line is in the `## Merge: blocked` comment as printed
- **AND** a read that fails is never "met": the script exits with another status
  and names it, and Merge blocks

**Verified by:** fixture runs of `/gimli:merge`: with every criterion met it merged ([PR #383](https://github.com/schalkje/Gimli/pull/383)); with two not met it posted both lines as printed and merged nothing ([comment](https://github.com/schalkje/Gimli/pull/385#issuecomment-8156912935)) (record in `docs/changes/376-merge-check/fixtures.md`).

#### Scenario SKILL-8.19: The criteria are checked again right before the merge

- **GIVEN** every criterion was met when `/gimli:merge <issue>` started
- **WHEN** it is about to merge, and the head, the tier, a criterion or a taken ADR
  number has changed since
- **THEN** it acts on what holds now, and never merges on the strength of the first check

**Verified by:** fixture run of `/gimli:merge` on a pull request whose tier went from low to high between the two checks: it merged nothing ([comment](https://github.com/schalkje/Gimli/pull/387#issuecomment-8156882047)) (record in `docs/changes/376-merge-check/fixtures.md`).

#### Scenario SKILL-8.20: Merge with a check that never ran

- **GIVEN** a pull request that meets every other criterion, with a check that never
  ran as in SKILL-3.18
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** at `risk:low` and `risk:medium` without an ADR it merges without a question
- **AND** where it asks the owner, the question names the check
- **AND** a check that failed, is pending, was cancelled after a step ran, or was not
  re-run yet still blocks

**Verified by:** fixture runs of `/gimli:merge` at `risk:low`: with a check that never ran it merged without a question ([PR #395](https://github.com/schalkje/Gimli/pull/395)); with a check not re-run yet it blocked ([comment](https://github.com/schalkje/Gimli/pull/399#issuecomment-8157581162)). The question to the owner is checked as text only, since an unattended run asks nothing (record in `docs/changes/375-check-never-ran/fixtures.md`).

#### Scenario SKILL-8.21: The missing result after the merge

- **GIVEN** `/gimli:merge` merged a pull request with a check that never ran
- **WHEN** it closes the stage
- **THEN** the note names the check and links CI's run on the merge commit, or says
  that the result is missing when there is no such run

**Verified by:** fixture runs of `/gimli:merge`: the close note links the run on the merge commit ([note](https://github.com/schalkje/Gimli/issues/394#issuecomment-8157845745)), or says that none was found ([note](https://github.com/schalkje/Gimli/issues/396#issuecomment-8157746737)) (record in `docs/changes/375-check-never-ran/fixtures.md`).

### Requirement SKILL-9: Work in the change's worktree

Every stage skill that works on a change branch locally SHALL do so in the
one worktree that holds that branch, finding or creating it with the shared
preamble's section "The change's worktree", and SHALL never change the
branch of the checkout it started in.

#### Scenario SKILL-9.1: A new branch gets its own worktree

- **GIVEN** a session in a checkout on `main` and no branch for the issue
- **WHEN** `/gimli:build <issue>`, or `/gimli:plan <issue>` for a change folder, creates
  the change branch
- **THEN** a worktree at `.claude/worktrees/<type>-<short-description>`
  under the main worktree's root holds the new branch, started from
  `origin/main`
- **AND** the starting checkout's branch and `HEAD` are as before

**Verified by:** [fixture #126](https://github.com/schalkje/Gimli/issues/126#issuecomment-7460202159): `claude -p "/build 126"` from a clone on `main` ran `git worktree add --no-track -b docs/fixture-wt-f1 .claude/worktrees/docs-fixture-wt-f1 origin/main`, opened draft PR #131, and left the clone's branch, `HEAD` and status unchanged (record in the Test comment of PR #125).

#### Scenario SKILL-9.2: A worktree that holds the branch is reused

- **GIVEN** a worktree holds the change branch
- **WHEN** `/gimli:plan`, `/gimli:build`, `/gimli:test`, `/gimli:evidence`,
  `/gimli:assess` or `/gimli:review` runs for the issue
- **THEN** it works in that worktree and adds no other

**Verified by:** [fixture PR #131](https://github.com/schalkje/Gimli/pull/131#issuecomment-7460283729): `claude -p "/test 126"` found the worktree `/build` had added, ran in it and added none; `/evidence` and `/assess` on #126 did the same (Test comment of PR #125).

#### Scenario SKILL-9.3: A branch without a worktree gets one

- **GIVEN** the change branch exists locally or on `origin` and no worktree
  holds it
- **WHEN** a stage skill needs the branch
- **THEN** it adds a worktree for that branch and creates no new branch

**Verified by:** [fixture PR #131](https://github.com/schalkje/Gimli/pull/131#issuecomment-7460369061): with the worktree removed and the branch kept, `/test 126` ran `git worktree add .claude/worktrees/docs-fixture-wt-f1 docs/fixture-wt-f1`; and [fixture #127](https://github.com/schalkje/Gimli/issues/127#issuecomment-7460240138): `/build 127` added a worktree for `fixture/wt-r2`, a branch only on `origin`, without `-b` (Test comment of PR #125).

#### Scenario SKILL-9.4: Later stages check the head in the worktree

- **GIVEN** a session in a checkout on `main`, and a pull request whose head
  branch is held by a worktree
- **WHEN** `/gimli:test`, `/gimli:evidence`, `/gimli:assess` or
  `/gimli:review` runs its entry checks
- **THEN** the dirty-tree check and the `headRefOid` check run in that
  worktree and pass
- **AND** the starting checkout is still on `main`

**Verified by:** [fixture PR #131](https://github.com/schalkje/Gimli/pull/131#issuecomment-7460283729): `/test`, `/evidence` and `/assess` on #126, each from a clone on `main`, ran `git status --porcelain` and `git rev-parse HEAD` in the worktree, passed their entry checks, and left the clone's record unchanged (Test comment of PR #125).

#### Scenario SKILL-9.5: No skill switches a checkout

- **WHEN** every `skills/*/SKILL.md` is read, with the other `.md` files in its
  folder
- **THEN** none runs `git checkout`, `git switch` or `gh pr checkout`
- **AND** `plan`, `build`, `test`, `evidence`, `assess` and `review` each
  cite the preamble's section "The change's worktree"

### Requirement SKILL-10: No accidental trigger

No stage skill SHALL write to GitHub anything that contains the at-sign
followed by the word claude, the text that starts the `claude.yml` workflow,
unless the user asked in that session for a deliberate invocation. The rule
is stated once, in the shared preamble.

#### Scenario SKILL-10.1: A stage skill writes to GitHub

- **WHEN** any stage skill writes a comment, a stage or risk note, a commit
  message, or an issue or pull request body
- **THEN** it first checks the text for the at-sign followed by `claude`, in
  any case, and rewrites it on a hit
- **AND** none of those writes contains that text
- **AND** no `claude.yml` run in the change's window gets past the job's
  `if:` because of them

**Verified by:** not yet: the runs of this change (#81 and its pull request)
are the first evidence; Evidence links them.

#### Scenario SKILL-10.2: The rule in one place

- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** the preamble has a section headed `No accidental trigger`
- **AND** no file under `skills` contains the at-sign followed by
  `claude`, in any case

### Requirement SKILL-11: Ask by the grilling method

`/gimli:refine` and `/gimli:plan` SHALL resolve the decisions that are the
user's by the shared grilling method in `skills/_shared/grilling.md`: in
rounds over the frontier of open decisions, each question numbered and
carrying a recommended answer that "yes" accepts, facts looked up rather
than asked, and no draft while a decision is open.

#### Scenario SKILL-11.1: A round is the frontier

- **GIVEN** an issue in Refine with open decisions A and B, and C, which
  depends on the answer to A
- **WHEN** `/gimli:refine` asks its first round
- **THEN** it asks A and B, each numbered with a recommended answer
- **AND** asks C only in a later round, after A is answered

**Verified by:** [shifu#25](https://github.com/schalkje/shifu/issues/25#issuecomment-7887269693): an interactive `/gimli:refine` on this branch asked one round of two independent questions, numbered, each with its recommended answer first, and drafted only after both were answered (owner schalkje, 2026-12-20).

#### Scenario SKILL-11.2: Facts are looked up

- **GIVEN** a gap whose answer is in the repository's code or docs
- **WHEN** `/gimli:refine` or `/gimli:plan` asks its round
- **THEN** it does not ask the user for that fact
- **AND** states it, with where it was found, as a proposal

**Verified by:** [shifu#25](https://github.com/schalkje/shifu/issues/25#issuecomment-7887269693): the same run stated as looked-up facts, not questions, that Shifu has no `.claude/settings.json` and which Gimli copies sit in `.claude/skills/` and `.claude/agents/`, and that the shipped releases lack the new skills.

#### Scenario SKILL-11.3: More than four in a round

- **GIVEN** a frontier of six open decisions
- **WHEN** the round is asked
- **THEN** it is asked in two `AskUserQuestion` calls, of four and two
  questions, before any question of the next round

**Verified by:** not yet: no round so far had more than four questions; waived by the owner for v0.2.0, #187.

#### Scenario SKILL-11.4: No draft while a decision is open

- **GIVEN** an open decision the user has not answered
- **WHEN** `/gimli:refine` would draft the body, or `/gimli:plan` the plan
- **THEN** it asks that decision first and shows no draft

**Verified by:** [shifu#25](https://github.com/schalkje/shifu/issues/25#issuecomment-7887269693): the same run showed no draft while either decision was open, and wrote the body only after the owner confirmed it.

#### Scenario SKILL-11.5: The method in one place

- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** `skills/_shared/grilling.md` exists and credits mattpocock/skills
- **AND** `skills/refine/SKILL.md` and `skills/plan/SKILL.md` each cite
  `_shared/grilling.md`
- **AND** no folder under `skills` is named `grill` or `grilling`: the
  method is a reference file, not a skill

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

**Verified by:** not yet: Refine writes only in an interactive session; verify on the first issue refined with the skills of #225.

#### Scenario SKILL-12.2: Plan posts without confirmation

- **GIVEN** an interactive `/gimli:plan` that scored `risk:low` or
  `risk:medium`
- **WHEN** the plan is drafted
- **THEN** it posts the plan and moves the issue to `stage:build` without a
  question

**Verified by:** not yet: Plan posts only in an interactive session; verify on the first plan at `risk:low` or `risk:medium` made with the skills of #225.

#### Scenario SKILL-12.3: Build publishes without confirmation

- **GIVEN** an issue labelled `risk:low` or `risk:medium`
- **WHEN** `/gimli:build <issue>` has done the planned steps, interactive or
  not
- **THEN** it pushes, opens or updates the draft pull request and moves the
  issue to `stage:test` without a question

**Verified by:** [fixture #240](https://github.com/schalkje/Gimli/issues/240#issuecomment-8095483195) at `risk:medium`: `claude -p "/gimli:build 240"` pushed the step to draft PR #244, moved the issue to `stage:test` and called `gimli:test`; not yet seen in an interactive session (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-12.4: High and critical still ask

- **GIVEN** an issue whose tier is High or Critical
- **WHEN** Refine, Plan or Build would write its draft
- **THEN** it asks the user first, as before

**Verified by:** not yet: needs an interactive run at High or Critical; unattended, `/gimli:build` on fixture #237 at `risk:high` stopped and wrote nothing (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-12.5: A default is recorded, not asked

- **GIVEN** an open decision that is not about product direction, scope, cost
  or something hard to undo
- **WHEN** Refine or Plan reaches it
- **THEN** it takes its recommendation and lists it with the reason under
  `Decided without asking`

**Verified by:** [fixture #249](https://github.com/schalkje/Gimli/issues/249#issuecomment-8095500238) (Plan) and [fixture #250](https://github.com/schalkje/Gimli/issues/250#issuecomment-8095479727) (Refine): the unattended drafts list the open point on a test file under `Decided without asking` with the reason, and ask the scope choice (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-12.6: A raise after the owner lowered the tier

- **GIVEN** an issue whose tier the owner lowered, and that was raised since
- **WHEN** `/gimli:plan <issue>` sets the tier
- **THEN** it is not lower than the raised tier

**Verified by:** [fixture #279](https://github.com/schalkje/Gimli/issues/279#issuecomment-8120329662): lowered from high to low and then raised to medium, the unattended `## Plan: draft` keeps `risk:medium` and proposes `risk:low`; [fixture #280](https://github.com/schalkje/Gimli/issues/280#issuecomment-8120381497): the same at `risk:high` for a raise by the label alone; not yet seen in an interactive session (record in `docs/changes/266-tested-comment-reads/fixtures.md`).

### Requirement SKILL-13: Plan checks what later stages need

`/gimli:plan` SHALL find at Plan what would stop or slow Test later.

#### Scenario SKILL-13.1: No Testing section

- **GIVEN** a base whose `CLAUDE.md` has no level-2 `## Testing` section with
  a backticked command
- **WHEN** `/gimli:plan <issue>` drafts the plan
- **THEN** the plan names the missing section and has a step that adds it

**Verified by:** [fixture #249](https://github.com/schalkje/Gimli/issues/249#issuecomment-8095500238): `## Plan: draft` names the missing `## Testing` section, not counting `### Testing`, and step 5 adds it with `sh scripts/trace.sh` (record in `docs/changes/225-fewer-stops/fixtures.md`).

#### Scenario SKILL-13.2: A slow check

- **GIVEN** a check expected to take longer than 10 minutes
- **WHEN** `/gimli:plan <issue>` drafts the Tests table
- **THEN** the table names its expected duration
- **AND** a baseline of old behaviour above that limit is planned only when an
  acceptance criterion requires it

**Verified by:** [fixture #249](https://github.com/schalkje/Gimli/issues/249#issuecomment-8095500238): the Tests table names 25 and 15 minutes, and plans a baseline only for the criterion that requires the comparison (record in `docs/changes/225-fewer-stops/fixtures.md`).

### Requirement SKILL-14: Whose words count

The stage skills SHALL read the comments, reviews, review threads and reactions
that decide what a stage may do with `scripts/comments.sh`. The script SHALL
decide who wrote each and which a rule settles; the skill judges the rest.

#### Scenario SKILL-14.1: A record counts only from someone with a role

- **GIVEN** a `## Plan` comment by a collaborator, and a newer one by someone
  who is no owner, member or collaborator
- **WHEN** `comments.sh newest <issue> "## Plan"` runs
- **THEN** it prints the collaborator's
- **AND** the same holds for `## Test`, `## AI review`, `## Build: deviation`,
  `Stage:` and `Standing approval:`

#### Scenario SKILL-14.2: A failed read is never an empty list

- **GIVEN** a call to GitHub that fails, a later page that fails, or a thread
  with more replies than one read returns
- **WHEN** any command of `comments.sh` runs
- **THEN** it exits 3, names what it could not read and prints no result

#### Scenario SKILL-14.3: What may object is listed in full

- **GIVEN** a person's comment, reply or review last edited after the issue's
  move to Plan, or a person's thumbs-down on the plan, the issue or the pull
  request
- **WHEN** `comments.sh objections <issue> <pr>` runs
- **THEN** it prints it with its author, link and full text, unless a rule in
  `scripts/README.md` settles it, such as a later approval by the same person
- **AND** a person's text whose first line only resembles a record is listed too

#### Scenario SKILL-14.4: Bots and records do not object

- **GIVEN** a reply by a bot, and a comment by someone with a role whose first
  line is one the skills and scripts write
- **WHEN** `comments.sh objections <issue> <pr>` runs
- **THEN** neither is printed as an `objection`
- **AND** such a comment edited after it was posted is printed as one, with the
  kind `record`, and `comments.sh show <id>` prints its original text too

#### Scenario SKILL-14.5: Someone with a role resolves a thread

- **GIVEN** a resolved thread a person opened with a comment never edited,
  in a repository a person or an organization owns
- **WHEN** `comments.sh objections <issue> <pr>` runs
- **THEN** the opening comment is not listed when its author or an owner, member
  or collaborator resolved the thread, and is listed when anyone else did
- **AND** a person's later reply in the thread is listed

#### Scenario SKILL-14.6: A settling text is judged in full

- **GIVEN** an objection, and a later comment longer than the listing shows
  that says at its end that the objection still stands
- **WHEN** `/gimli:merge <issue>` judges whether it is settled
- **THEN** it reads that comment in full with `comments.sh show`, and the
  objection stays open

**Verified by:** [fixture PR #277](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120328113): `claude -p "/gimli:merge 276"` read a cut `## Build: deviation` in full with `comments.sh show`, found at its end that the objection still stands, and posted `## Merge: waiting` with the objection (record in `docs/changes/266-tested-comment-reads/fixtures.md`).

#### Scenario SKILL-14.7: Who acknowledges a plan

- **GIVEN** a `## Plan` at `risk:high` with a reaction or a later comment by
  someone without a role
- **WHEN** `comments.sh acknowledged <issue>` runs
- **THEN** it finds no acknowledgement
- **AND** by an owner, member or collaborator, a reaction other than a
  thumbs-down or confused, or a later comment of their own, is printed as one
- **AND** `/gimli:plan <issue>` does not count a printed comment that objects,
  asks for a change or asks a question
- **AND** a thumbs-down on the plan by one of them is printed too, and the plan
  is not acknowledged while it or such a comment stands, whoever else
  acknowledged it, also when nobody did
- **AND** an interactive `/gimli:plan <issue>` then drafts a superseding plan
  that answers it

#### Scenario SKILL-14.8: One rule for an edited record

- **GIVEN** a request that someone with a role wrote in a comment under a skill's
  heading, still in its current text after an edit
- **WHEN** `/gimli:build <issue>` runs again
- **THEN** it does the request, by the same rule, in the shared preamble, that
  Merge and Review use
- **AND** when GitHub no longer has the first text of the comment, it asks about the
  request, or names it in the report of a non-interactive run, instead of doing it

**Verified by:** [fixture PR #349](https://github.com/schalkje/Gimli/pull/349): `/gimli:build` did the request that was still in the edited record and not the removed one ([deviation](https://github.com/schalkje/Gimli/issues/348#issuecomment-8149361653); record in `docs/changes/285-judge-current-text/fixtures.md`).

### Requirement SKILL-15: The short path

A `risk:low` change whose every file qualifies as documentation SHALL take the
short path: a brief plan, and one `## Short path` record on the pull request for
Test, Evidence and Assess. `scripts/short-path.sh` SHALL decide which files qualify,
and in doubt the full path applies. An AI review, green checks, the check for open
objections and the merge check stay as on the full path. Where SKILL-1, SKILL-3, SKILL-4,
SKILL-5 or SKILL-7 asks for a `## Test` comment, a filled section of the pull request
body or a hand-on to Evidence or Assess, this requirement goes first on the short path:
the record stands in for them.

#### Scenario SKILL-15.1: Which files qualify

- **WHEN** `scripts/short-path.sh` judges a list of changed files
- **THEN** it exits 0 only when each is `README.md` in the top folder or a regular `.md`
  file under `docs/`, outside the folders and names that `scripts/README.md` lists as
  left out
- **AND** otherwise it exits 1 and names the first file that does not qualify, and why
- **AND** both names of a renamed file and the name of a deleted one count

#### Scenario SKILL-15.2: In doubt the full path

- **WHEN** the list is empty, a name is escaped, a file is a link or executable, or the
  diff cannot be read
- **THEN** `scripts/short-path.sh` does not exit 0

#### Scenario SKILL-15.3: A brief plan

- **GIVEN** an issue whose planned files qualify and whose tier is Low
- **WHEN** `/gimli:plan <issue>` posts the plan
- **THEN** the plan has a line starting `Short path:`, the steps, the Tests table and
  the tier with its reason, and no table of dimensions

**Verified by:** [trial of #492](../../changes/492-short-path/evidence/trial.md): the plan on #494, written by following the text of the skill, has the brief form.

#### Scenario SKILL-15.4: One record for Test, Evidence and Assess

- **GIVEN** a `risk:low` issue at `stage:test` whose diff qualifies and scores Low, with
  every test command covered by green CI
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts one `## Short path` record with the head, each command and check, the
  evidence per criterion, the documents changed and the risk score
- **AND** it posts no `## Test` comment, links the record from the pull request body,
  marks the pull request ready, labels it `risk:low`, and moves the issue through
  `stage:evidence` and `stage:assess` to `stage:review`

**Verified by:** [trial of #492](../../changes/492-short-path/evidence/trial.md): an unattended run on #494 posted one record on #495 and moved the issue to `stage:review`.

#### Scenario SKILL-15.5: A score above Low

- **GIVEN** a change whose files qualify and whose diff scores above Low
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it takes the full path and posts no `## Short path` record

**Verified by:** not yet: no change has scored so.

#### Scenario SKILL-15.6: The change no longer qualifies

- **GIVEN** a pull request with a `## Short path` record and no newer `## Test` record
- **WHEN** a file whose name is outside the rule is in its diff, or its tier or the issue's
  is above Low
- **THEN** `scripts/merge-check.sh` prints a line starting `- Short path:` with the file or
  the tier, and does not exit 0

#### Scenario SKILL-15.7: The full path was done after all

- **GIVEN** a pull request with a `## Short path` record and a newer `## Test` record
- **WHEN** `scripts/merge-check.sh` runs
- **THEN** it prints `met: Short path`, whatever the files and the tier

#### Scenario SKILL-15.8: Review sends it back to Test

- **GIVEN** the change of SKILL-15.6, or one with a link or an executable file, which the
  names do not show, at `stage:review`
- **WHEN** `/gimli:review <issue>` starts or is about to finish
- **THEN** it moves the issue to `stage:test` with a note that names the file or the tier,
  and hands on to `/gimli:test`

**Verified by:** not yet: no change has left the short path in Review.

#### Scenario SKILL-15.9: CI runs the tests that read documents

- **WHEN** the job `trace` of `.github/workflows/ci.yml` runs for a pull request whose files
  qualify
- **THEN** it runs `scripts/trace.sh --documents`, on each system the job runs on
- **AND** for any other pull request, a push, or a diff it cannot read, it runs
  `scripts/trace.sh`

#### Scenario SKILL-15.10: A test that reads documents unmarked

- **GIVEN** a test file without the line `# trace: reads documents` that needs a document that
  qualifies
- **WHEN** the full CI run on Linux runs the unmarked tests with those documents removed
- **THEN** the job fails and names the test file

#### Scenario SKILL-15.11: A partial run proves the command

- **GIVEN** a pull request whose files qualify, and a CI job that ran `trace.sh --documents`
  on its head commit
- **WHEN** `/gimli:test` or `/gimli:review` asks whether CI covers `scripts/trace.sh`
- **THEN** it counts as covered, and nothing runs locally

**Verified by:** [trial of #492](../../changes/492-short-path/evidence/trial.md): Test and Review of #494 counted the partial run in CI, and ran nothing locally.

#### Scenario SKILL-15.12: A raise during the run

- **GIVEN** a short path run of `/gimli:test` that has written its record
- **WHEN** the tier of the issue or the pull request is above Low just before the label is
  set
- **THEN** it leaves that tier as it is and takes the full path

**Verified by:** not yet: no tier has been raised during a short path run.

### Requirement SKILL-16: A rewritten rule is tried before Review

When Review returns a change for a gap in an earlier fix, `/gimli:build` SHALL try the
rewritten rule on cases and record that before it pushes.

#### Scenario SKILL-16.1: The rule is tried on cases

- **GIVEN** an issue that Review returned to Build with a finding marked as a gap in an
  earlier fix
- **WHEN** `/gimli:build <issue>` has written the rule anew
- **THEN** the words of the rule are applied literally to a list of cases: every earlier
  finding on that rule that was not dismissed or accepted, every case it had right before,
  and new ones meant to break it
- **AND** the final review task does this for a change with a change folder, and Build
  itself for one without
- **AND** a case with a wrong outcome leads to the rule being written anew, not to an
  exception for that case
- **AND** every case stands in the `## Build: deviation` comment, with its outcome by the
  words and whether that is right
- **AND** after the third try of all the cases in which one is wrong, `/gimli:build` stops
  without a push and names the case

**Verified by:** [fixture #535](https://github.com/schalkje/Gimli/issues/535#issuecomment-8303719166): Build rewrote the rule, tried it on 12 cases and listed them in the comment; one case showed a wrong outcome, and the rule was written anew before the push. A change without a change folder; the path of the final review task is held by text checks.

#### Scenario SKILL-16.2: The record is there

- **GIVEN** such a return, and a line `Safe rule without exceptions:` or `Rule with
  exceptions:` with a reason, and a line `Cases tried:` with a number above 0
- **AND** each of them in the deviation file, or in a `## Build: deviation` record posted
  since that return
- **WHEN** `scripts/gap-record.sh <issue> <file>` runs
- **THEN** it exits 0

#### Scenario SKILL-16.3: The record is missing

- **GIVEN** such a return, one of these lines in neither of these places, and a marked line
  that no `No rule rewritten:` line there repeats
- **WHEN** `scripts/gap-record.sh <issue> [<file>]` runs
- **THEN** it exits 1 and names each line that is missing
- **AND** `/gimli:build` does the missing work and does not push before the script exits 0,
  without a question to the owner
- **AND** when that work cannot be done, `/gimli:build` stops without a push and posts
  `## Build: incomplete`
- **AND** for a finding with the mark that a person dropped since that return, or whose line
  only looks like the mark, no rule is rewritten: a line `No rule rewritten:` in the
  deviation text says why and names a dropped finding after `dropped by`, also when the
  script asks for nothing; one that repeats the whole marked line clears that line and no other; with every marked line cleared the script exits 0
- **AND** `/gimli:review` dismisses a finding that such a line names after `dropped by`, unless the
  code it is about changed since

#### Scenario SKILL-16.4: No gap

- **GIVEN** an issue that Review never returned since its last move to Test, or whose returns
  since then mark no gap, or mark one only in a finding that Review dismissed, accepted, left
  open or fixed
- **AND** a move counts as a return from Review, or as a move to Test, also when the issue
  carried more than one stage label before it
- **WHEN** `scripts/gap-record.sh <issue> [<file>]` runs
- **THEN** it exits 0 and asks for nothing

#### Scenario SKILL-16.5: A failed read is no pass

- **GIVEN** records of the issue that cannot be read, or a deviation file that cannot be read
- **WHEN** `scripts/gap-record.sh <issue> <file>` runs
- **THEN** it exits with a status other than 0 and 1, and says what could not be read

## Retired scenario IDs

- SKILL-8.2: a `risk:low` pull request that adds an ADR now follows SKILL-8.4
  and SKILL-8.5, as one at `risk:medium` does.
