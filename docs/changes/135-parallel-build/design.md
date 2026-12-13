# Design: Build runs the streams of a change folder in parallel

Part of the [change folders](../README.md).

- **Issue:** #135, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #135, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [task-routing](specs/task-routing/delta.md).

## Approach

Build keeps its role as the orchestrator
([agents](../../architecture/agents.md#how-build-uses-an-agent)), but stops
waiting for one agent before starting the next. Which tasks may start is
decided by a new script, `scripts/tasks.sh`, so the rule (dependencies done,
one task per stream, no Owns overlap, a limit) is deterministic and unit
tested, as the principle
[Deterministic before a model](../../architecture/agents.md#deterministic-before-a-model)
asks. Build starts each task it names as a background agent, and handles
each report as it arrives: the Owns check, the processes check, bringing the
change into the change worktree, and the commit, all as today.

A task that runs while another runs gets its own **stream worktree**: a
detached checkout of the change branch's tip, made when the task starts and
removed when Build has committed or deferred it. The agent works only there,
so today's per-worktree Owns check applies unchanged and one agent's test
run never sees another's half-written files. A task that runs alone works
in the change worktree exactly as today, so a change with one stream builds
as before.

Escalation is the second half. `scripts/route.sh --next <kind>
<complexity>` gives the next stronger route, and Build uses it after a task
has failed twice on its routed model, in serial and parallel Build alike.

The behaviour is specified as new requirements ROUTE-5 to ROUTE-8 in the
[task routing spec](../../specs/task-routing/spec.md), with ROUTE-2.3,
ROUTE-3, ROUTE-3.2 and ROUTE-3.3 modified. The decision is recorded in a new
ADR.

## Decisions

1. **A script chooses the tasks.** `scripts/tasks.sh ready <tasks.md>
   [<running task ID>...]` reads `tasks.md` and prints one line per task to
   start, `start T<n>`, lowest ID first, and one line per task held back by
   an overlap, `wait T<n> T<m> <path>`. A task starts when its status is
   `todo`, it is not running, every dependency is `done`, no running or
   already chosen task is in its stream, and no running or chosen task owns
   one of its files. Owns entries match when equal, or when one is a folder
   (ending in `/`) that holds the other; `none` overlaps nothing. Build
   records each `wait` line as a `## Build: deviation`, once per pair.
2. **The limit.** At most 3 agents run at once. The limit is `MAX_AGENTS=3`
   in `tasks.sh`, the one place it is set; `tasks.sh` prints at most
   `3 - <running>` start lines.
3. **When a task gets a stream worktree.** A task runs in the change
   worktree when it is the only task running; at that moment the change
   worktree is clean, as today. When `tasks.sh` names more than one task, or
   names one while another is running, each such task gets a stream
   worktree. A task running alone in the change worktree never gains a
   neighbour: tasks only start when Build handles a finished one.
4. **Stream worktrees are detached and local.** Build makes one with
   `git worktree add --detach <path> <change branch>` at
   `.claude/worktrees/<change worktree name>--<stream letter, lowercase>`,
   beside the change worktree. It holds no branch, so there is no stream
   branch to push, merge or clean up, and ADR 0008's rule that one branch
   has one worktree still holds. Build removes it with
   `git worktree remove --force <path>` once the task is committed or
   deferred, and runs `git worktree prune` before it reports.
5. **Bringing a task's work over.** In the stream worktree Build stages the
   task's files (`git add -A -- <owned paths>`) and writes
   `git diff --cached --binary` to the scratchpad, then applies it in the
   change worktree with `git apply --index`. Owns lists of tasks that run
   together do not overlap, so the patch applies cleanly onto the newer tip;
   if it does not, Build stops with `## Build: incomplete` rather than
   overwrite anything. Then it sets the task's status in `tasks.md` and
   commits, as today. Only Build writes `tasks.md`.
6. **Background agents.** Build starts each task with the Agent tool in the
   background, all the tasks `tasks.sh` names in one message, and handles
   each completion on its own: checks, apply, commit, then `tasks.sh ready`
   again with the tasks still running. It never waits with a foreground
   `sleep`.
7. **The ref check spans the parallel window.** Before starting agents and
   after each of its own commits, Build records the change branch, its
   remote copy, the change worktree's `HEAD` and each stream worktree's
   `HEAD`. At each completion it compares them with what it recorded. Any
   difference stops Build: it starts nothing more, waits for the agents
   still running, commits nothing more, removes every stream worktree, and
   posts `## Build: incomplete` naming the ref and the tasks whose work was
   discarded; those stay `todo`.
8. **What counts as a failed attempt.** The agent reports the task not
   done; a check Build runs from the report fails; Build reverts a second
   change outside the Owns list (ROUTE-3.3); or the report names no check
   for Build to run on a task of kind `implement`, `test-unit` or `test-e2e`
   whose Covers field lists a scenario. A failed Agent call, such as a model
   the platform rejects, is not an attempt: the task is deferred, as today.
9. **Retry, escalate, defer.** After the first failed attempt Build returns
   the task to the same route with the failure. After the second it runs
   `route.sh --next` and returns the task to that route once, in the same
   worktree. After a failed escalated attempt, or when there is no stronger
   route, the task is deferred as today (its changes reverted, dependants
   deferred). Build may still fix a small failure itself instead, with
   `Fixed-by: build`, as today; then it does not retry.
10. **The escalation order.** `route.sh --next <kind> <complexity>` prints
    the cell of the next complexity level (`low` to `medium`, `medium` to
    `high`); from `high` it prints `gimli-<kind> opus high` when the high
    cell is weaker, and when the high cell is already `opus high` it prints
    nothing and exits 1. The table stays the one table; escalation is a step
    along its row.
11. **The record.** An escalated task's commit has `Routed:` with the route
    that finished it and `Escalated-from: <agent> <model> <effort>` with the
    routed one. Every escalation, and every deferral after one, is an entry
    in the `## Build: deviation` comment.
12. **An ADR, extending ADR 0008.** ADR 0009 records stream worktrees inside
    a change, the options weighed at Refine (a shared change worktree,
    parallel only without shared state), and escalation. Because stream
    worktrees hold no branch, ADR 0008 stays true and is not edited:
    `docs/adr/README.md` allows no rewrite of an accepted ADR, and 0009 does
    not supersede it. This is narrower than "amends ADR 0008" in the issue's
    AC7; see the plan.
13. **A file in the change worktree belongs to the running task that owns
    it.** While tasks run in stream worktrees, Build reads the change
    worktree's status when it handles each report and before each patch,
    in a command of its own so its output is not mistaken for a stream
    worktree's. A path there that a running task owns is that task's,
    because the Owns lists of running tasks never overlap (ROUTE-5): Build
    restores or deletes it in the change worktree, does not stop, and
    counts that task's attempt as failed (ROUTE-8), naming the path when it
    returns the task. A path that no running task owns cannot be credited
    to a task, and Build stops (ROUTE-3.2). Added after Test: in fixture
    runs F3 and F7b an agent wrote its own file into the change worktree
    although its prompt named only its stream worktree, and Build stopped
    (ROUTE-6.5).

14. **`tasks.sh` rejects what it would misread.** A task ID that appears in
    two headings, and an indented line right after a field line (a wrapped
    Depends on or Owns value), make `tasks.sh` exit 2 naming the task, as
    the other invalid input of ROUTE-5.7 does: a field's value stays on one
    line. Joining continuation lines was rejected: one rule for every field
    is simpler to state and test, and every `tasks.md` in the repository
    already keeps fields on one line. `tasks.sh` is committed executable, as
    the other scripts are. In `/build`, a path of the task in the change
    worktree is a failed attempt like any other and goes through retry,
    escalation and deferral (ROUTE-8), and a task that ran in the change
    worktree has its kept paths staged by path with `tasks.md` in step 9.
    Added after Review (#136, second round).

15. **What the third Review round found.** `tasks.sh` also rejects an Owns
    line with an odd number of backticks, and a line right after a field
    line that is not blank, another field line or a heading, so no Owns
    path is dropped silently (ROUTE-5.7). In `/build`: a stream task with
    nothing staged has no patch, and goes straight to step 9; a stop for a
    path no running task owns is among the stops a non-interactive
    `risk:low` run records with `## Build: incomplete`; a stream worktree
    is made at `.claude/worktrees/<change worktree name>--<letter>` under
    the main worktree's root, as decision 4 says, and one left by an
    earlier run is removed and pruned before it is added again; and a
    change branch without `scripts/tasks.sh` or `route.sh --next` stops
    Build before any task, telling the user to merge `main` into the
    branch. Added after Review (#136, third round).

16. **`tasks.sh` checks the rest of the task format.** A Stream must be one
    capital letter (`A` to `Z`), so two streams never share the lowercase
    stream worktree path; a task needs a Depends on and an Owns line, as it
    needs Stream and Status, so a deleted line is not read as `none`; a
    `### T<digits>` heading must have its colon; and lines inside a fenced
    code block (from a line starting with three backticks to the next) are
    not read, so an example task in a description is not a task. Each
    breach exits 2 naming the task (ROUTE-5.7). Every `tasks.md` in the
    repository already meets these rules. Added after Review (#136, fourth
    round), on the owner's instruction to return a third time.

17. **No field is read twice and no path is read two ways.** A field line
    written twice in one task, an empty Depends on, text outside the
    backticks of an Owns line other than commas and spaces, an Owns path not
    written plainly (`./`, `//`, a backslash, a space at either end) and a
    task heading in any other form than `### T<n>:` all exit 2. Owns entries
    are compared ignoring case, and any entry holds the paths that start
    with it and `/`, so `docs` and `docs/a.md` overlap: a doubtful pair
    waits rather than runs. Found by the review task of the fourth round
    (T32) and fixed by Build in its commit.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/task-routing/spec.md`: ROUTE-5 to ROUTE-8 added; ROUTE-2.3,
  ROUTE-3, ROUTE-3.2 and ROUTE-3.3 modified; `tasks.sh` and ADR 0009 in the
  header.
- `scripts/tasks.sh` (new): decision 1 and 2.
- `scripts/tests/tasks_test.sh` (new): the ROUTE-5 scenarios.
- `scripts/route.sh`: `--next`, decision 10.
- `scripts/tests/route_test.sh`: the ROUTE-7 cases and the modified
  ROUTE-2.3.
- `.claude/skills/build/SKILL.md`: step 3 runs tasks with `tasks.sh`, stream
  worktrees, background agents, the widened ref check, retry and
  escalation (decisions 3 to 9, 11).
- `docs/architecture/agents.md`: "How Build uses an agent" without "one task
  at a time", with stream worktrees and escalation; the context packet's
  worktree may be a stream worktree.
- `docs/changes/README.md`: the Stream and Owns field rules say Build now
  runs streams in parallel and checks the overlap; the `tasks.md` intro.
- `docs/lifecycle.md`: the Build activity and "Parallel sessions and
  worktrees" name the temporary stream worktrees.
- `scripts/README.md`: a `tasks.sh` section, `route.sh --next`, and
  `tasks_test.sh` in the tests list.
- `CLAUDE.md`: the layout line for `scripts/` names the tasks helper.
- `docs/adr/0009-parallel-streams-in-build.md` (new) and the ADR index in
  `docs/adr/README.md`.

## Risks

- **Background agents in a non-interactive run.** Build relies on the Agent
  tool notifying it of each completion in `claude -p`. The fixture runs of
  ROUTE-6 prove it; if they cannot, Build falls back to starting the chosen
  tasks in one message and waiting for all of them, which still runs them
  in parallel, and the deviation says so.
- **A patch that does not apply.** Only possible if Owns lists lie; decision
  5 stops Build instead of overwriting, and ROUTE-3.3 already reverts writes
  outside Owns before the patch is made.
- **Dependencies in a fresh worktree.** A stream worktree has no gitignored
  files, such as `node_modules`. Gimli has no install step; a project like
  Shifu needs one per worktree (`docs/lifecycle.md` already says so). The
  context packet says the worktree is fresh; an install step is not part of
  this change.
- **Cost.** Up to three agents at once, and escalated retries. The limit and
  one escalation step bound it.
- **Build of this change runs serially.** This change is built by today's
  Build; parallel Build is first used on the fixtures in Test.
