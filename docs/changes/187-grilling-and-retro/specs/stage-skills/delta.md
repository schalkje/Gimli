# Delta: stage-skills

Part of the [change folder for #187](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-8.8: Merge hands on to Retro

- **GIVEN** `/gimli:merge` merged the pull request and closed the issue's
  stage in this run
- **WHEN** it finishes
- **THEN** it starts `/gimli:retro <issue>`

#### Scenario SKILL-8.9: No retro without a merge

- **GIVEN** `/gimli:merge` posted `## Merge: blocked` or `## Merge: waiting`,
  returned the issue to Build, or the owner declined the merge
- **WHEN** it finishes
- **THEN** it starts no retro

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

#### Scenario SKILL-11.2: Facts are looked up

- **GIVEN** a gap whose answer is in the repository's code or docs
- **WHEN** `/gimli:refine` or `/gimli:plan` asks its round
- **THEN** it does not ask the user for that fact
- **AND** states it, with where it was found, as a proposal

#### Scenario SKILL-11.3: More than four in a round

- **GIVEN** a frontier of six open decisions
- **WHEN** the round is asked
- **THEN** it is asked in two `AskUserQuestion` calls, of four and two
  questions, before any question of the next round

#### Scenario SKILL-11.4: No draft while a decision is open

- **GIVEN** an open decision the user has not answered
- **WHEN** `/gimli:refine` would draft the body, or `/gimli:plan` the plan
- **THEN** it asks that decision first and shows no draft

#### Scenario SKILL-11.5: The method in one place

- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** `skills/_shared/grilling.md` exists and credits mattpocock/skills
- **AND** `skills/refine/SKILL.md` and `skills/plan/SKILL.md` each cite
  `_shared/grilling.md`
- **AND** no folder under `skills` is named `grill` or `grilling`: the
  method is a reference file, not a skill

## MODIFIED

### Requirement SKILL-8: Merge

`/gimli:merge` SHALL squash-merge a pull request whose Review exit criteria hold,
unattended for `risk:low` and only on the owner's explicit instruction in the
session for `risk:medium` and higher, recording that instruction before it
merges, and SHALL close the issue's stage. After a merge it made, it SHALL
start `/gimli:retro <issue>`. It SHALL never change the branch of the local
checkout.

## REMOVED

None.

## Retired by this change

None.
