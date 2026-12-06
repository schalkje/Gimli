# Delta: stage-skills

Part of the [change folder for #102](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement SKILL-9: Work in the change's worktree

Every stage skill that works on a change branch locally SHALL do so in the
one worktree that holds that branch, finding or creating it with the shared
preamble's section "The change's worktree", and SHALL never change the
branch of the checkout it started in.

#### Scenario SKILL-9.1: A new branch gets its own worktree

- **GIVEN** a session in a checkout on `main` and no branch for the issue
- **WHEN** `/build <issue>`, or `/plan <issue>` for a change folder, creates
  the change branch
- **THEN** a worktree at `.claude/worktrees/<type>-<short-description>`
  under the main worktree's root holds the new branch, started from
  `origin/main`
- **AND** the starting checkout's branch and `HEAD` are as before

#### Scenario SKILL-9.2: A worktree that holds the branch is reused

- **GIVEN** a worktree holds the change branch
- **WHEN** `/plan`, `/build`, `/test`, `/evidence`, `/assess` or `/review`
  runs for the issue
- **THEN** it works in that worktree and adds no other

#### Scenario SKILL-9.3: A branch without a worktree gets one

- **GIVEN** the change branch exists locally or on `origin` and no worktree
  holds it
- **WHEN** a stage skill needs the branch
- **THEN** it adds a worktree for that branch and creates no new branch

#### Scenario SKILL-9.4: Later stages check the head in the worktree

- **GIVEN** a session in a checkout on `main`, and a pull request whose head
  branch is held by a worktree
- **WHEN** `/test`, `/evidence`, `/assess` or `/review` runs its entry checks
- **THEN** the dirty-tree check and the `headRefOid` check run in that
  worktree and pass
- **AND** the starting checkout is still on `main`

#### Scenario SKILL-9.5: No skill switches a checkout

- **WHEN** every `.claude/skills/*/SKILL.md` is read
- **THEN** none runs `git checkout`, `git switch` or `gh pr checkout`
- **AND** `plan`, `build`, `test`, `evidence`, `assess` and `review` each
  cite the preamble's section "The change's worktree"

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
