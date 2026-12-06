# Design: stage skills work in the change's worktree

Part of the [change folders](../README.md).

- **Issue:** #102, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #102, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md) and
  [task-routing](specs/task-routing/delta.md).

## Approach

The [shared preamble](../../../.claude/skills/_shared/preamble.md) gets a
section, "The change's worktree", that finds or creates the one worktree
that holds a change's branch and moves the run into it. Every skill that
works on the change branch locally (`/plan` for a change folder, `/build`,
`/test`, `/evidence`, `/assess`, `/review`) replaces its own "check out the
branch" step with a call to that section. `/refine` and `/merge` need no
local branch and stay as they are; `/merge` already pins to `headRefOid`
and never changes the checkout ([SKILL-8.7](../../specs/stage-skills/spec.md#scenario-skill-87-the-local-checkout-stays)).

The behaviour is specified as requirement SKILL-9 in the
[stage skills spec](../../specs/stage-skills/spec.md). Build's ref check
and context packet change with it, so ROUTE-3.1 and ROUTE-3.2 in the
[task routing spec](../../specs/task-routing/spec.md) are modified. The rule
for people and sessions goes in a new section of
[`lifecycle.md`](../../lifecycle.md), and the decision in ADR 0008.

## Decisions

1. **One section in the preamble.** The worktree procedure is written once,
   in `_shared/preamble.md` section "The change's worktree", and each skill
   cites it with the branch it needs. Six skills repeating the steps would
   drift apart.
2. **Find, then add.** Given branch `<branch>`, the section:
   - runs `git fetch origin`;
   - finds the worktree whose `branch` line in `git worktree list --porcelain`
     is `refs/heads/<branch>`, and uses it;
   - otherwise, if `<branch>` exists locally or on `origin`, runs
     `git worktree add <path> <branch>` (git creates a tracking branch from
     `origin/<branch>` when there is no local one);
   - otherwise, runs `git worktree add --no-track -b <branch> <path> origin/main`,
     so `origin/main` does not become the branch's upstream.
   Then, in the worktree, `git pull --ff-only` when the branch has an
   upstream; a failure means the branch diverged: stop and say so.
3. **Where worktrees live.** `<path>` is
   `.claude/worktrees/<branch with / replaced by ->` under the main
   worktree's root, the parent of
   `git rev-parse --path-format=absolute --git-common-dir`. That is the
   folder Claude Code's own worktree tool uses, it is the same from any
   worktree, and `feature/x` and `fix/x` do not collide. `.gitignore`
   ignores `.claude/worktrees/`, so the main checkout stays clean.
4. **Moving the run.** After the section, every command of the skill runs in
   the worktree: `cd <path>` in the shell, absolute paths under `<path>` for
   file tools. Plain `git worktree`, not Claude Code's `EnterWorktree` tool,
   so the skills work in non-interactive runs and in any harness. A session
   already in `<path>` does nothing.
5. **Checks move with the run.** The dirty-tree refusal and the
   `git rev-parse HEAD` = `headRefOid` check run in the change's worktree.
   The starting checkout's state no longer matters to a skill.
6. **No skill switches a checkout.** No `SKILL.md` runs `git checkout`,
   `git switch` or `gh pr checkout`. `skills_test.sh` checks it (SKILL-9.5).
7. **Local `main` is not updated.** Skills branch from and compare with
   `origin/main` after `git fetch origin`, as they already do.
   `git fetch origin main:main` is refused while `main` is checked out in
   any worktree, which is the shared checkout's usual state, so the
   lifecycle rule says to update a checkout on `main` with
   `git pull --ff-only` in that checkout, and never from another worktree.
   This replaces the issue's "update `main` with
   `git fetch origin main:main`" (tested with git 2.52: `fatal: refusing to
   fetch into branch 'refs/heads/main' checked out at ...`).
8. **Build's ref check narrows to the change's refs.** Today Build stops
   when any local branch, tag or the stash moves while an agent runs. Refs
   are shared by all worktrees, so a parallel session committing on its own
   branch would stop Build. The check now covers the change branch, its
   remote copy and the worktree's `HEAD` (ROUTE-3.2, modified).
9. **Agents get the worktree.** The context packet names the worktree's
   absolute path, and agents work and run commands there (ROUTE-3.1,
   modified).
10. **Cleanup stays manual.** After merge, the worktree and branch are
    removed by hand, only once the branch tip equals the merged pull
    request's `headRefOid` (`git worktree remove <path>`,
    `git branch -D <branch>`). `/merge` reports the path. Automating it is
    out of scope.
11. **An ADR.** "One change, one worktree" constrains how every later change
    is made, so it is ADR 0008.

## Where it lands

This section is the plan's Documentation entry.

- `.claude/skills/_shared/preamble.md`: new section "The change's worktree"
  (decisions 1 to 5).
- `.claude/skills/plan/SKILL.md`: step 5.1 and 5.2 use the section; the
  dirty check runs in the worktree.
- `.claude/skills/build/SKILL.md`: step 2 uses the section in every branch
  case; step 3's ref check and context packet change (decisions 8, 9).
- `.claude/skills/test/SKILL.md`, `evidence/SKILL.md`, `assess/SKILL.md`,
  `review/SKILL.md`: the entry check's checkout uses the section.
- `.claude/skills/merge/SKILL.md`: the report names the change's worktree
  to remove once merged (decision 10).
- `docs/specs/stage-skills/spec.md`: requirement SKILL-9.
- `docs/specs/task-routing/spec.md`: ROUTE-3.1, ROUTE-3.2 modified.
- `docs/lifecycle.md`: new section "Parallel sessions and worktrees"; the
  Build activity says the branch is created in its own worktree.
- `docs/architecture/agents.md`: the context packet table gains the
  worktree; "How Build uses an agent" step 4 names the narrowed refs.
- `docs/adr/0008-one-change-one-worktree.md` (new), and its row in the ADR
  index.
- `CLAUDE.md`: a Working style line pointing to the lifecycle section.
- `.gitignore` (new): `.claude/worktrees/`.
- `scripts/tests/skills_test.sh`: the SKILL-9.5 check.
- `docs/changes/README.md`: the index row for this folder.

## Risks

- **A skill keeps a stale step.** A checkout step left in one skill puts
  that skill back in the shared checkout. SKILL-9.5 fails on any
  `git checkout`, `git switch` or `gh pr checkout` in a `SKILL.md`, and T9
  reviews each skill against the section.
- **The session does not stay in the worktree.** A Bash `cd` may not carry
  over in every harness. Decision 4 asks for absolute paths as well, and the
  runs in the Test stage record `git worktree list` and the starting
  checkout's branch before and after.
- **Narrower ref check misses an agent that creates a branch.** Agents are
  told never to commit or switch; the Owns check still catches file
  changes. Accepted, and recorded in ADR 0008.
- **Windows paths.** `git worktree list --porcelain` prints forward-slash
  paths on Windows; comparing the branch line, not the path, avoids path
  comparisons.
