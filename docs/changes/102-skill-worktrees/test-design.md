# Test design: stage skills work in the change's worktree

Part of the [change folder for #102](design.md).

The cases the tests of a change must cover, written before the tests so that
whoever writes them, and whoever writes the code, work from the same list.
T3 replaces the starting points below with full case tables.

## Shared fixtures and conventions

- SKILL-9.5 fixtures are skill folders built in a temporary directory by
  `skills_test.sh`, as for SKILL-2.1 and 2.2.
- Runs for SKILL-9.1 to 9.4 and ROUTE-3 record, before and after:
  `git worktree list`, and in the starting checkout
  `git branch --show-current` and `git rev-parse HEAD`.
- Trial break: a fixture skill with `git checkout -b x origin/main` in a
  code block must make the SKILL-9.5 check fail.

## Cases

Starting points, one per scenario:

- SKILL-9.1: `/build` on a fixture issue with no branch, from the main
  checkout on `main`.
- SKILL-9.2: rerun `/build`, then `/test`, on the same issue; no second
  worktree.
- SKILL-9.3: remove the worktree, keep the branch; `/test` adds one for it.
- SKILL-9.4: `/test` to `/review` from the main checkout on `main`.
- SKILL-9.5: the fixtures named in T3.
- ROUTE-3.1, ROUTE-3.2: the Build run of #102 itself; another worktree's
  branch committing during an agent run does not stop Build.
