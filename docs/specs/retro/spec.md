# Retro

Part of the [Gimli specs](../README.md).

- **Prefix:** `RETRO`
- **Implemented by:** the retro skill
  [`skills/retro/SKILL.md`](../../../skills/retro/SKILL.md) with
  [`skills/retro/reference.md`](../../../skills/retro/reference.md), and for
  RETRO-6 [`skills/refine/SKILL.md`](../../../skills/refine/SKILL.md); checked
  in part by [`scripts/tests/skills_test.sh`](../../../scripts/tests/skills_test.sh)
  (RETRO-7.1).
- **Decisions:** [Gimli's ADR 0011](../../adr/0011-retro-after-merge.md) and
  [Gimli's ADR 0001](../../adr/0001-progressive-disclosure.md).

`/gimli:retro` reviews a merged change, or a range of them, from the GitHub
record and the local transcripts, proposes lessons ranked by severity, and
files the ones the user confirms. It is for the owner of a repository that uses
Gimli and for Gimli's own maintainers.

## Requirements

### Requirement RETRO-1: Read the change's record

`/gimli:retro <issue>` SHALL review an issue closed by a merged pull request
from its GitHub record and the local Claude Code transcripts that mention
it, and SHALL write nothing for any other issue.

#### Scenario RETRO-1.1: The GitHub record

- **GIVEN** an issue closed by a merged pull request
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it reads the issue's and the pull request's comments, including
  stage and risk notes, Build deviations, Test results, returns to earlier
  stages and AI review findings
- **AND** each proposal names the comment or commit it comes from, or, when
  no comment or commit records it, says it comes from a transcript

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): the `## Retro` comment cites SEED-1 to SEED-3 on the issue and the review finding on PR #199 with commit 9dee977, each cited URL resolving with `gh`; its two transcript-only proposals say they come from a transcript and cite no GitHub record (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-1.2: Transcripts are summarised

- **GIVEN** transcripts under `~/.claude/projects/` that mention the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** proposals drawn from them describe what happened in its own words
- **AND** nothing it writes quotes a secret, a token, an email address or
  other personal data from them

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): from two planted transcripts it describes the slow script and the failing-checks pipeline in its own words; the planted token, email address and street address appear neither in the comment nor in the run's output (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-1.3: No transcripts

- **GIVEN** no transcript on the machine mentions the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it works from the GitHub record and says that no transcript was
  found

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885944809): run from a clone whose only transcript mentions `#1899`, it found no match, said "No transcript was found", and its proposals cite the SEED comments (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-1.4: Not merged

- **GIVEN** an open issue, or one closed without a merged pull request
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it says so and writes nothing

**Verified by:** [fixture #191](https://github.com/schalkje/Gimli/issues/191), [#192](https://github.com/schalkje/Gimli/issues/192) and [#193](https://github.com/schalkje/Gimli/issues/193): `claude -p "/gimli:retro <n>"` on an open issue, one closed as not planned with its pull request unmerged, one closed with no pull request, and on `999999`, each said so and wrote nothing (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

### Requirement RETRO-2: Ranked proposals

`/gimli:retro` SHALL present its proposals ranked by severity, each in one
category (navigation, automated checks, codify, review rules, steering,
time and visibility, tool economy, information access, or process) and
marked `local` or `upstream`.

#### Scenario RETRO-2.1: Ranked and marked

- **WHEN** `/gimli:retro <issue>` finds proposals
- **THEN** it lists them most severe first, each with its category and its
  mark

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): ten proposals, high, then medium, then low, each with one of the nine categories and `local` or `upstream` (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-2.2: Nothing to propose

- **WHEN** `/gimli:retro <issue>` finds no proposal
- **THEN** its `## Retro` comment says so and it files nothing

**Verified by:** [fixture #190](https://github.com/schalkje/Gimli/issues/190#issuecomment-7885990555): "No proposal" and why, a coarse time section, and no issue filed (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-2.3: A codify proposal

- **GIVEN** a step the record shows worked out by reasoning in more than one
  run, such as the same `gh` and `jq` pipeline rebuilt each time
- **WHEN** `/gimli:retro` proposes to codify it
- **THEN** the proposal names the step, how often it recurred, and the
  script, check or snippet it proposes and where it would live

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): a `codify` proposal for the `statusCheckRollup` pipeline that the planted transcripts rebuilt in 2 runs, as `scripts/failing-checks.sh` (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

### Requirement RETRO-3: Unattended, propose only

A non-interactive `/gimli:retro` SHALL post one `## Retro` comment on the
issue, behind the duplicate guard, and SHALL create no issue.

#### Scenario RETRO-3.1: One comment, no issue

- **GIVEN** a non-interactive session
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it posts one comment headed `## Retro` with its proposals
- **AND** creates no issue

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): one new comment headed `## Retro` with ten proposals, no `gh issue create`, no `Stage:` comment, and the repository's issue count unchanged (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-3.2: Repeated run

- **GIVEN** a `## Retro` comment with nothing newer on the issue
- **WHEN** a non-interactive `/gimli:retro <issue>` runs again
- **THEN** it posts nothing and quotes the guard's `skip:` line

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189): a repeated `claude -p "/gimli:retro 189"` posted nothing (11 comments before and after) and quoted `skip: https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282 posted 2026-12-20T11:30:14Z; ...`; after a newer comment, the next run posted a [second `## Retro`](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885944809) (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

### Requirement RETRO-4: Interactive, file confirmed lessons

An interactive `/gimli:retro` SHALL file each proposal the user confirms as a
work item labelled `lesson`, in the current repository for a `local`
proposal and in schalkje/Gimli for an `upstream` one, and SHALL record every
proposal and filed issue in its `## Retro` comment.

#### Scenario RETRO-4.1: A confirmed local lesson

- **WHEN** the user confirms a `local` proposal
- **THEN** an issue is created in the current repository with the `lesson`
  label, every work item template heading, and a link to the source issue

**Verified by:** not yet: needs an interactive session with the owner; waived by the owner for v0.2.0, #187.

#### Scenario RETRO-4.2: A confirmed upstream lesson

- **GIVEN** a repository other than schalkje/Gimli
- **WHEN** the user confirms an `upstream` proposal
- **THEN** an issue is created in schalkje/Gimli with the `lesson` label and
  a link to the source issue

**Verified by:** not yet: needs a retro filed from another repository, such as Shifu (schalkje/shifu), #187.

#### Scenario RETRO-4.3: A declined proposal

- **WHEN** the user declines a proposal
- **THEN** no issue is created for it
- **AND** the `## Retro` comment lists it as declined

**Verified by:** not yet: needs an interactive session with the owner; waived by the owner for v0.2.0, #187.

#### Scenario RETRO-4.4: In Gimli's own repository

- **GIVEN** the current repository is schalkje/Gimli
- **WHEN** the user confirms an `upstream` proposal
- **THEN** one issue is created, in schalkje/Gimli

**Verified by:** not yet: needs an interactive session with the owner; waived by the owner for v0.2.0, #187.

### Requirement RETRO-5: A range of changes

`/gimli:retro range` SHALL review the issues merged since the last range
retro and report the patterns that recur across them.

#### Scenario RETRO-5.1: The default range

- **GIVEN** a `## Retro: range` comment on issue N
- **WHEN** `/gimli:retro range` runs
- **THEN** it reviews the issues closed by a merged pull request after N
- **AND** without any such comment, the last ten

**Verified by:** [fixture #209](https://github.com/schalkje/Gimli/issues/209#issuecomment-7886063538): with no marker, `/gimli:retro range` reviewed the last ten issues closed by a merged pull request, the list recomputed from `gh pr list`; after the marker on #207 it reviewed exactly #208 and #209 (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-5.2: A recurring pattern

- **WHEN** a finding recurs in two or more issues of the range
- **THEN** the proposal names each issue it recurs in
- **AND** the run posts `## Retro: range` on the newest issue, naming the
  range

**Verified by:** [fixture #209](https://github.com/schalkje/Gimli/issues/209#issuecomment-7886063538): a proposal naming the pattern in #208 and #209, and `## Retro: range` posted on #209, "Range: #208 to #209" (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-5.3: An empty range

- **GIVEN** no issue merged since the last range retro
- **WHEN** `/gimli:retro range` runs
- **THEN** it says so and writes nothing

**Verified by:** [fixture #209](https://github.com/schalkje/Gimli/issues/209#issuecomment-7886063538): `/gimli:retro range` again straight after the range retro on #209 said no issue was merged since the last range retro and wrote nothing (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

### Requirement RETRO-6: A lesson is a candidate

`/gimli:refine` on an issue labelled `lesson` SHALL first ask whether the
lesson elevates the framework, unless the person running it filed the lesson,
and SHALL close a declined lesson with the reason.

#### Scenario RETRO-6.1: Accepted

- **GIVEN** an issue labelled `lesson` at `stage:refine`
- **WHEN** the user accepts the lesson in `/gimli:refine`
- **THEN** Refine continues as for any issue
- **AND** its stage note records the acceptance

**Verified by:** not yet: needs an interactive session with the owner; waived by the owner for v0.2.0, #187.

#### Scenario RETRO-6.2: Declined

- **WHEN** the user declines the lesson, with a reason
- **THEN** the issue is closed as not planned with a comment giving the
  reason, and its stage is closed with `stage.sh`

**Verified by:** not yet: needs an interactive session with the owner; waived by the owner for v0.2.0, #187.

#### Scenario RETRO-6.3: Filed by the same person

- **GIVEN** an issue labelled `lesson` whose author is the login running
  `/gimli:refine`
- **WHEN** Refine starts
- **THEN** it does not ask whether to accept the lesson
- **AND** its stage note says the lesson was accepted when it was filed

**Verified by:** not yet: the stage note needs an interactive Refine of a lesson; unattended, `/gimli:refine` on fixture #250 did not ask whether the lesson is accepted (record in `docs/changes/225-fewer-stops/fixtures.md`).

### Requirement RETRO-7: The retro skill's shape

`skills/retro/SKILL.md` SHALL cite the shared preamble and its own
`reference.md`, credit mattpocock/skills, and name the `## Retro` heading
and the `lesson` label; the categories, the time report and the filing rules
SHALL live in `skills/retro/reference.md`.

#### Scenario RETRO-7.1: Checked by the skills test

- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** `skills/retro/SKILL.md` cites `_shared/preamble.md` and
  `reference.md`, credits mattpocock/skills, and contains `## Retro` and
  `` `lesson` ``
- **AND** `skills/retro/reference.md` exists

### Requirement RETRO-8: Time and visibility

Every `/gimli:retro` report SHALL carry a time report: the total time, the
five slowest tool calls with their duration, and the longest stretches with
no output to the user, taken from transcript timestamps; and each proposal
in the `time and visibility` category SHALL name the step, how often it
recurred, and the fix that makes it faster or visible.

#### Scenario RETRO-8.1: With transcripts

- **GIVEN** transcripts that mention the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** its report has a time section with the total time, the five
  slowest tool calls and their durations, and the longest silent stretches
- **AND** each duration matches the transcript's timestamps

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): total 36 min, the slowest calls 20 min, 5 min, 10 s, 8 s and 5 s, and the silent stretches 23 min 30 s, 8 min and 1 min 40 s, as recomputed from the planted timestamps, with the malformed line and the interrupted call left out; on #185's real transcripts every listed duration matched the recomputed one to the run's 0.1-minute rounding (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-8.2: Without transcripts

- **GIVEN** no transcript mentions the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** the time section is built from the GitHub timestamps and says it
  is coarse

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885944809) and [fixture #190](https://github.com/schalkje/Gimli/issues/190#issuecomment-7885990555): coarse, from GitHub only, totals 3 min 55 s and 3 min 58 s from the issue's `createdAt` to the merge, with no tool calls or silent stretches (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-8.3: A slow or silent step

- **WHEN** the time report shows a tool call or a silent stretch that
  dominates the run
- **THEN** a `time and visibility` proposal names that step, how often it
  recurred, and a fix: fewer calls, a background run, caching, a script, or
  a progress line or status update before it

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): a `time and visibility` proposal for `scripts/slow_fixture.sh`, 2 runs and 25 of 36 minutes, inside the longest silent stretches, fixed by a background run with a progress line; the clean fixture #190 got none (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

### Requirement RETRO-9: Steering against current best practices

`/gimli:retro` SHALL judge the skills it reviews against the skill authoring
best practices as published when it runs, and SHALL cite the page it read in
each `steering` proposal; Gimli SHALL keep no copy of that guidance.

#### Scenario RETRO-9.1: The guidance is read at run time

- **WHEN** `/gimli:retro` makes a `steering` proposal
- **THEN** the proposal cites the best practices page it read in that run
  and the point of guidance the skill departs from

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282): a `steering` proposal cites the best practices page fetched with `WebFetch` in that run and its sections "Use workflows for complex tasks" and "Set appropriate degrees of freedom", both on the page and in no file under `skills/retro` (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

#### Scenario RETRO-9.2: The guidance cannot be read

- **GIVEN** the best practices page cannot be fetched
- **WHEN** `/gimli:retro` runs
- **THEN** it makes no `steering` proposal from memory and says the page
  could not be read

**Verified by:** [fixture #189](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885944809): with `WebFetch`, `WebSearch`, `curl` and `wget` disallowed, no `steering` proposal and "The best practices page could not be read", with the other proposals still made (record in `docs/changes/187-grilling-and-retro/fixtures.md`).

## Retired scenario IDs

None.
