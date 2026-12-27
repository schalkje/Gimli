# Delta: stage-skills

Part of the [change folder for #294](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

None.

## MODIFIED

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

#### Scenario SKILL-8.4: High, or an ADR at low or medium, interactive

- **GIVEN** a pull request that meets the Review exit criteria and is labelled
  `risk:high`, or is labelled `risk:low` or `risk:medium` and adds an ADR
  whose number `main` has not taken, in an interactive session
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it asks the owner whether to merge, naming each comment and
  thumbs-down of a person that may still object
- **AND** on the owner's instruction it posts
  `Human approval: <owner> instructed the merge on <date>.`, then
  squash-merges and closes the stage
- **AND** without it, it merges nothing and the issue stays at `stage:merge`

#### Scenario SKILL-8.5: High, or an ADR at low or medium, non-interactive

- **GIVEN** a pull request labelled `risk:high`, or labelled `risk:low` or
  `risk:medium` that adds an ADR whose number `main` has not taken
- **WHEN** `/gimli:merge <issue>` runs in `claude -p`
- **THEN** it posts `## Merge: waiting` saying the owner's instruction is
  needed, merges nothing, and the issue stays at `stage:merge`

#### Scenario SKILL-8.10: An objection stops an unattended merge

- **GIVEN** a `risk:low` or `risk:medium` pull request that adds no ADR and
  meets the Review exit criteria, and a person's comment on it or its issue,
  made since the move to Plan, that objects, asks for a change or asks a
  question and that nothing later settles, or a person's thumbs-down on the
  plan, the issue or the pull request
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** it merges nothing and posts `## Merge: waiting` naming each

## REMOVED

#### Scenario SKILL-8.2: An ADR waits for the owner

Reason: a `risk:low` pull request that adds an ADR now follows SKILL-8.4 and
SKILL-8.5, as one at `risk:medium` does.

## Retired by this change

- SKILL-8.2
