# Delta: stage-skills

Part of the [change folder for #266](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-7.11: Review answers a request in Claude's thread

- **GIVEN** an unresolved thread Claude started, in which a person asked for a
  change that this run made
- **WHEN** `/gimli:review <issue>` checks the review threads
- **THEN** it replies in that thread with the first line `## Review: answered`
  and the commit, and resolves the thread
- **AND** no person has to write there for Review to finish

#### Scenario SKILL-7.12: Another bot replies in a thread

- **GIVEN** an unresolved thread Claude started, whose finding is handled, with
  a reply by another bot
- **WHEN** `/gimli:review <issue>` checks the review threads
- **THEN** the reply is no open objection and the thread is resolved

#### Scenario SKILL-8.14: The objections cannot be read

- **GIVEN** a read of the comments, reviews, threads or reactions that fails or
  is incomplete
- **WHEN** `/gimli:merge <issue>` runs at `risk:low` or `risk:medium`
- **THEN** it merges nothing and posts `## Merge: blocked` with the error

#### Scenario SKILL-8.15: An outsider writes a standing approval

- **GIVEN** a `risk:medium` pull request with a comment starting
  `Standing approval:` by someone without a role in the repository
- **WHEN** `/gimli:merge <issue>` merges on the standing rule
- **THEN** it posts its own `Standing approval:` comment first

#### Scenario SKILL-12.6: A raise after the owner lowered the tier

- **GIVEN** an issue whose tier the owner lowered, and that was raised since
- **WHEN** `/gimli:plan <issue>` sets the tier
- **THEN** it is not lower than the raised tier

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

## MODIFIED

#### Scenario SKILL-1.7: Plan finds the acknowledgement

- **GIVEN** an issue at `stage:plan` whose `risk:high` plan has a reaction by an
  owner, member or collaborator, or a later comment by one that is not a line
  the skills and scripts write
- **WHEN** `/gimli:plan <issue>` runs in an interactive session
- **THEN** it runs `scripts/stage.sh <issue> build` with the note
  `Plan acknowledged by <login> (<reaction or comment>, <date>).`
- **AND** it starts `/gimli:build <issue>` without drafting a new plan

## REMOVED

None.

## Retired by this change

None.
