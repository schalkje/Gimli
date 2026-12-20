# Retro

Part of the [Gimli specs](../README.md).

- **Prefix:** `RETRO`
- **Implemented by:** the retro skill
  [`skills/retro/SKILL.md`](../../../skills/retro/SKILL.md) with
  [`skills/retro/reference.md`](../../../skills/retro/reference.md), and for
  RETRO-6 [`skills/refine/SKILL.md`](../../../skills/refine/SKILL.md); checked
  in part by [`scripts/tests/skills_test.sh`](../../../scripts/tests/skills_test.sh)
  (RETRO-7.1).
- **Decisions:** [ADR 0011](../../adr/0011-retro-after-merge.md) and
  [ADR 0001](../../adr/0001-progressive-disclosure.md).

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
- **AND** each proposal names the comment or commit it comes from

#### Scenario RETRO-1.2: Transcripts are summarised

- **GIVEN** transcripts under `~/.claude/projects/` that mention the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** proposals drawn from them describe what happened in its own words
- **AND** nothing it writes quotes a secret, a token, an email address or
  other personal data from them

#### Scenario RETRO-1.3: No transcripts

- **GIVEN** no transcript on the machine mentions the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it works from the GitHub record and says that no transcript was
  found

#### Scenario RETRO-1.4: Not merged

- **GIVEN** an open issue, or one closed without a merged pull request
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it says so and writes nothing

### Requirement RETRO-2: Ranked proposals

`/gimli:retro` SHALL present its proposals ranked by severity, each in one
category (navigation, automated checks, codify, review rules, steering,
time and visibility, tool economy, information access, or process) and
marked `local` or `upstream`.

#### Scenario RETRO-2.1: Ranked and marked

- **WHEN** `/gimli:retro <issue>` finds proposals
- **THEN** it lists them most severe first, each with its category and its
  mark

#### Scenario RETRO-2.2: Nothing to propose

- **WHEN** `/gimli:retro <issue>` finds no proposal
- **THEN** its `## Retro` comment says so and it files nothing

#### Scenario RETRO-2.3: A codify proposal

- **GIVEN** a step the record shows worked out by reasoning in more than one
  run, such as the same `gh` and `jq` pipeline rebuilt each time
- **WHEN** `/gimli:retro` proposes to codify it
- **THEN** the proposal names the step, how often it recurred, and the
  script, check or snippet it proposes and where it would live

### Requirement RETRO-3: Unattended, propose only

A non-interactive `/gimli:retro` SHALL post one `## Retro` comment on the
issue, behind the duplicate guard, and SHALL create no issue.

#### Scenario RETRO-3.1: One comment, no issue

- **GIVEN** a non-interactive session
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** it posts one comment headed `## Retro` with its proposals
- **AND** creates no issue

#### Scenario RETRO-3.2: Repeated run

- **GIVEN** a `## Retro` comment with nothing newer on the issue
- **WHEN** a non-interactive `/gimli:retro <issue>` runs again
- **THEN** it posts nothing and quotes the guard's `skip:` line

### Requirement RETRO-4: Interactive, file confirmed lessons

An interactive `/gimli:retro` SHALL file each proposal the user confirms as a
work item labelled `lesson`, in the current repository for a `local`
proposal and in schalkje/Gimli for an `upstream` one, and SHALL record every
proposal and filed issue in its `## Retro` comment.

#### Scenario RETRO-4.1: A confirmed local lesson

- **WHEN** the user confirms a `local` proposal
- **THEN** an issue is created in the current repository with the `lesson`
  label, every work item template heading, and a link to the source issue

#### Scenario RETRO-4.2: A confirmed upstream lesson

- **GIVEN** a repository other than schalkje/Gimli
- **WHEN** the user confirms an `upstream` proposal
- **THEN** an issue is created in schalkje/Gimli with the `lesson` label and
  a link to the source issue

#### Scenario RETRO-4.3: A declined proposal

- **WHEN** the user declines a proposal
- **THEN** no issue is created for it
- **AND** the `## Retro` comment lists it as declined

#### Scenario RETRO-4.4: In Gimli's own repository

- **GIVEN** the current repository is schalkje/Gimli
- **WHEN** the user confirms an `upstream` proposal
- **THEN** one issue is created, in schalkje/Gimli

### Requirement RETRO-5: A range of changes

`/gimli:retro range` SHALL review the issues merged since the last range
retro and report the patterns that recur across them.

#### Scenario RETRO-5.1: The default range

- **GIVEN** a `## Retro: range` comment on issue N
- **WHEN** `/gimli:retro range` runs
- **THEN** it reviews the issues closed by a merged pull request after N
- **AND** without any such comment, the last ten

#### Scenario RETRO-5.2: A recurring pattern

- **WHEN** a finding recurs in two or more issues of the range
- **THEN** the proposal names each issue it recurs in
- **AND** the run posts `## Retro: range` on the newest issue, naming the
  range

#### Scenario RETRO-5.3: An empty range

- **GIVEN** no issue merged since the last range retro
- **WHEN** `/gimli:retro range` runs
- **THEN** it says so and writes nothing

### Requirement RETRO-6: A lesson is a candidate

`/gimli:refine` on an issue labelled `lesson` SHALL first ask whether the
lesson elevates the framework, and SHALL close a declined lesson with the
reason.

#### Scenario RETRO-6.1: Accepted

- **GIVEN** an issue labelled `lesson` at `stage:refine`
- **WHEN** the user accepts the lesson in `/gimli:refine`
- **THEN** Refine continues as for any issue
- **AND** its stage note records the acceptance

#### Scenario RETRO-6.2: Declined

- **WHEN** the user declines the lesson, with a reason
- **THEN** the issue is closed as not planned with a comment giving the
  reason, and its stage is closed with `stage.sh`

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

#### Scenario RETRO-8.2: Without transcripts

- **GIVEN** no transcript mentions the issue
- **WHEN** `/gimli:retro <issue>` runs
- **THEN** the time section is built from the GitHub timestamps and says it
  is coarse

#### Scenario RETRO-8.3: A slow or silent step

- **WHEN** the time report shows a tool call or a silent stretch that
  dominates the run
- **THEN** a `time and visibility` proposal names that step, how often it
  recurred, and a fix: fewer calls, a background run, caching, a script, or
  a progress line or status update before it

### Requirement RETRO-9: Steering against current best practices

`/gimli:retro` SHALL judge the skills it reviews against the skill authoring
best practices as published when it runs, and SHALL cite the page it read in
each `steering` proposal; Gimli SHALL keep no copy of that guidance.

#### Scenario RETRO-9.1: The guidance is read at run time

- **WHEN** `/gimli:retro` makes a `steering` proposal
- **THEN** the proposal cites the best practices page it read in that run
  and the point of guidance the skill departs from

#### Scenario RETRO-9.2: The guidance cannot be read

- **GIVEN** the best practices page cannot be fetched
- **WHEN** `/gimli:retro` runs
- **THEN** it makes no `steering` proposal from memory and says the page
  could not be read

## Retired scenario IDs

None.
