# Delta: task-routing

Part of the [change folder for #102](../../design.md). Changes the
[task routing spec](../../../../specs/task-routing/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

None.

## MODIFIED

#### Scenario ROUTE-3.1: Task handed to its agent

- **GIVEN** a `todo` task of kind `implement` and complexity `high` whose
  dependencies are `done`
- **WHEN** Build takes it
- **THEN** it calls the agent `gimli-implement` with model `opus` and effort
  `high`
- **AND** gives it the task's section of `tasks.md`, its Owns list, the
  Decisions of `design.md`, the spec sections for the scenarios it covers,
  the architecture principles, and the absolute path of the change's
  worktree to work in

#### Scenario ROUTE-3.2: Build commits

- **GIVEN** an agent has finished a task and changed only files in its Owns
  list
- **WHEN** Build continues
- **THEN** Build sets the task's status to `done` and commits the change
- **AND** the commit message has a line `Routed: <agent> <model> <effort>`
  with what `route.sh` gave
- **AND** the change branch, the branch's remote copy and the `HEAD` of the
  change's worktree are as before the agent ran; if not, Build stops
  without publishing and reports it. Other branches, tags and the
  stash, which parallel sessions move, are not checked.

## REMOVED

None.

## Retired by this change

None.
