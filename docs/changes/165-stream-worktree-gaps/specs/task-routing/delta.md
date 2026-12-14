# Delta: task-routing

Part of the [change folder for #165](../../design.md). Changes the
[task-routing spec](../../../../specs/task-routing/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario ROUTE-6.6: A stream worktree path in use

- **GIVEN** a stream worktree path that `git worktree list` already names
- **WHEN** Build makes the stream worktree for a task
- **THEN** Build removes the entry and adds the stream worktree there only
  when the entry is a detached worktree
- **AND** when the entry holds a branch, or the path is a folder that is no
  worktree, Build leaves it as it is, adds the stream worktree at the lowest
  free `-<n>` path from `-2`, and records a deviation naming both paths

**Verified by:** not yet: verified by a fixture run in the Test stage of #165.

## MODIFIED

#### Scenario ROUTE-3.2: Build commits

- **GIVEN** an agent has finished a task and changed only files in its Owns
  list
- **WHEN** Build continues
- **THEN** Build sets the task's status to `done` and commits the change on
  the change branch
- **AND** the commit message has a line `Routed: <agent> <model> <effort>`
  with what `route.sh` gave
- **AND** the change branch, the branch's remote copy, the `HEAD` of the
  change's worktree and the `HEAD` of every stream worktree are as Build
  last left them, and every stream worktree is still detached, when Build
  handles a report, right before each of its own commits, and in the parent
  of that commit; if not, Build starts nothing more, commits nothing more,
  removes the stream worktrees, and stops without publishing and reports
  it. "As Build last left them" changes only by Build's own commits, pushes
  and stream worktrees, never by reading the refs again. Other branches,
  tags and the stash, which parallel sessions move, are not checked.

**Verified by:** keeps the links it has on `main` as earlier evidence, and
adds `not yet: verified by a fixture run in the Test stage of #165.`

## REMOVED

None.

## Retired by this change

None.
