# 0008. One change, one worktree

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-06
- **Issue:** #102

## Context

Stage skills check out a change's branch to work on it. When two sessions run
at once in one checkout, one session's checkout moves the other's `HEAD`. On
2026-12-06 a session running `/build` for schalkje/shifu#10 switched the shared
checkout to its branch while another session was merging schalkje/shifu#11. The
merge took the shared checkout's `HEAD` as the pull request head, and GitHub
rejected it ("Head branch was modified"); it was retried with the pull
request's `headRefOid`. The incident is schalkje/shifu#14, fixed in
schalkje/shifu#15, and raised for Gimli as issue #102.

Gimli's [vision](../../README.md) has several changes in flight at once, so
parallel sessions are normal, not a misuse.

## Decision

Every stage skill that works on a change branch locally does so in the one
worktree that holds it: `.claude/worktrees/<branch with / replaced by ->` under
the main worktree's root, found or added by section 5, "The change's worktree",
of [`preamble.md`](../../.claude/skills/_shared/preamble.md). No skill checks
out or switches a branch in any checkout. `/merge` needs no local branch at
all. The rules are SKILL-8.7 and SKILL-9 in the
[stage skills spec](../specs/stage-skills/spec.md), the latter checked by SKILL-9.5 in
[`skills_test.sh`](../../scripts/tests/skills_test.sh).

## Considered options

- **Claude Code's `EnterWorktree` tool.** Rejected as the required mechanism:
  it ties the skills to one harness and its own branch naming, and
  non-interactive runs need the same steps. Plain `git worktree` works
  everywhere.
- **Keeping local `main` current with `git fetch origin main:main`**, Shifu's
  interim rule. Rejected: git refuses it while `main` is checked out in any
  worktree ("fatal: refusing to fetch into branch 'refs/heads/main' checked
  out at ..."), which is the shared checkout's usual state. Skills use
  `origin/main` after `git fetch origin`; a checkout on `main` is updated with
  `git pull --ff-only` in that checkout.
- **Build's ref check over every local branch, tag and the stash.** Rejected as
  it was: refs, tags and the stash are shared by all worktrees, so a parallel
  session would stop Build. The check is narrowed to the change branch, its
  remote copy and the worktree's `HEAD` (ROUTE-3.2). The accepted cost: an
  agent that creates another branch or moves a tag is no longer caught by this
  check. Agents are told never to, and the Owns check still catches file
  changes.
- **The user enters the worktree before running `/plan` and `/build`**, Shifu's
  rule. Rejected: the skills would depend on each session doing it by hand.

## Consequences

- There is one worktree per change, and `.gitignore` ignores
  `.claude/worktrees/`.
- Worktrees are removed by hand after the merge, only once the branch tip equals
  the merged pull request's head (`git worktree remove <path>`, then
  `git branch -D <branch>`). `/merge` names the worktree in its report.
  Automating the cleanup is later work.
- Each worktree needs its own dependency install in projects that have one, and
  CPU-sensitive suites may need to run one at a time.
- The rules for people are in
  [`lifecycle.md`](../lifecycle.md), "Parallel sessions and worktrees".
