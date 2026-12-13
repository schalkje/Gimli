# 0009. Parallel streams in Build

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-12
- **Issue:** #135, from the roadmap in #46

## Context

Since [ADR 0003](0003-change-folders.md), a change folder's `tasks.md` puts
each task in a stream, and since [ADR 0004](0004-task-routing.md) Build hands
each task to an agent. Until now `/build` still ran one task at a time, in the
one worktree the change has ([ADR 0008](0008-one-change-one-worktree.md)),
whatever its stream. Acceptance criterion 1 of #46 asks that a large change can
be delivered as one pull request with parallel streams; Track A step 5 of #46
is that step.

Running agents at once raises three questions: which tasks may run together,
where each one works so that its changes, its Owns check and its test runs
stay its own, and what Build does when an agent fails a task. ADR 0004 left
escalation on failure as later work. Refine on #135 chose one worktree per
running stream and kept escalation in the same issue.

## Decision

1. **A script chooses the tasks.** `scripts/tasks.sh ready` names the tasks
   to start, from their status, dependencies, streams and Owns lists, and the
   tasks held back because a running or chosen task owns the same file. The
   rule is ROUTE-5 in the [task routing spec](../specs/task-routing/spec.md);
   Build records each held-back task as a deviation.
2. **A task running alone keeps the change worktree.** When `tasks.sh` names
   more than one task, or one while another runs, each gets a stream
   worktree. A task that runs alone runs in the change worktree, as before,
   and never gains a neighbour (ROUTE-6).
3. **Stream worktrees are detached and local.** Build adds each one with
   `git worktree add --detach` at the change branch's tip, under
   `.claude/worktrees/` in the main worktree's root, named after the change
   worktree and the stream letter. It holds no branch. Build applies the task's work to the change
   worktree as a patch, commits it there, and removes the stream worktree
   once the task is committed or deferred. Only Build writes `tasks.md` and
   commits on the change branch.
4. **Retry, escalate, defer.** After a first failed attempt Build returns the
   task to the same route; after a second, once to the route
   `scripts/route.sh --next` gives (ROUTE-7); after a failed escalated
   attempt, or when there is no stronger route, it defers the task. What a
   failed attempt is, is ROUTE-8. Only failures Build can observe count; an
   agent's own confidence never triggers escalation.
5. **A file in the change worktree belongs to the task that owns it.** While
   tasks run in stream worktrees, Build checks the change worktree's status
   when it handles each report and before each patch. A path there that a
   running task owns is that task's: Build restores or deletes it and counts
   that task's attempt as failed. A path that no running task owns stops Build
   (ROUTE-6.5 in the [task routing spec](../specs/task-routing/spec.md)).
   This credits a file by its Owns list, which the first option below
   rejects for a shared worktree. Here it covers only the rare file an
   agent writes outside its own worktree: the Owns lists of running tasks
   never overlap, so the owner is the one agent told to write that file,
   and the cost of a wrong guess is one extra attempt, not a wrong
   commit.

The limit on agents running at once, three, is `MAX_AGENTS` in
[`scripts/tasks.sh`](../../scripts/tasks.sh) (ROUTE-5). The steps are in
step 3 of the [`/build` skill](../../.claude/skills/build/SKILL.md), "Delegating a task
of a change folder", and in [Agents](../architecture/agents.md#how-build-uses-an-agent).

## Considered options

- **One shared change worktree, each change credited by Owns list.** Simplest,
  and ADR 0008 needs no thought. Rejected: a diff cannot say which agent
  changed a file, so a stray edit cannot be pinned on one agent, and one
  agent's test run sees another's half-written files.
- **Parallel only for tasks without shared test or build state.** Rejected: it
  needs a rule for "shared state" that no plan states.
- **A branch per stream instead of a detached worktree.** Rejected: each
  branch would need creating, merging back and deleting, and would have a
  worktree of its own, so ADR 0008's rule that one branch has one worktree
  would have to bend. A detached worktree and a patch give the same isolation
  with nothing to clean up but the worktree.

## Consequences

- ADR 0008 still holds and is not changed: a stream worktree holds no branch,
  so the change branch still has exactly one worktree, the change worktree.
  This ADR extends 0008; it does not supersede it. Read with it, 0008's "one
  worktree per change" and SKILL-9's "the one worktree that holds that
  branch" mean the change worktree; while tasks run together, Build adds
  temporary detached stream worktrees beside it, and the ref check 0008
  narrowed also covers their `HEAD` (ROUTE-3.2).
- A stream worktree has no gitignored files, such as `node_modules`. Gimli has
  no dependency install; a project such as Shifu needs one per worktree, as
  [`lifecycle.md`](../lifecycle.md), "Parallel sessions and worktrees",
  already says.
- Cost: up to three agents run at once, and a task that fails twice gets one
  attempt on a stronger route. A task whose route is already the strongest,
  such as an `implement` task at high complexity on `opus high`, cannot
  escalate and is deferred after its second failure.
- An escalated commit carries an `Escalated-from:` line beside `Routed:`
  (ROUTE-8.1), so later routing telemetry (#46, Track D) can count
  escalations.
- Streams, dependencies and Owns lists in `tasks.md` now decide what runs at
  the same time, so a plan's Owns lists must be accurate. Build checks
  overlaps itself through `tasks.sh` and still reverts changes outside a
  task's Owns list (ROUTE-3.3).
- Affected: the [task routing spec](../specs/task-routing/spec.md) (ROUTE-3,
  ROUTE-5 to ROUTE-8), the [`/build` skill](../../.claude/skills/build/SKILL.md),
  [Agents](../architecture/agents.md), [`lifecycle.md`](../lifecycle.md),
  [`scripts/tasks.sh`](../../scripts/tasks.sh) and
  [`scripts/route.sh`](../../scripts/route.sh).
