# Task routing

Part of the [Gimli specs](../README.md).

- **Prefix:** `ROUTE`
- **Implemented by:** [`scripts/route.sh`](../../../scripts/route.sh), tested
  by [`scripts/tests/route_test.sh`](../../../scripts/tests/route_test.sh);
  [`scripts/tasks.sh`](../../../scripts/tasks.sh), tested by
  [`scripts/tests/tasks_test.sh`](../../../scripts/tests/tasks_test.sh);
  [`scripts/task-commit.sh`](../../../scripts/task-commit.sh), tested by
  [`scripts/tests/task_commit_test.sh`](../../../scripts/tests/task_commit_test.sh);
  [`skills/build/SKILL.md`](../../../skills/build/SKILL.md) and
  [`delegating.md`](../../../skills/build/delegating.md)
  for delegation; the agents in `agents/`, described in
  [Agents](../../architecture/agents.md).
- **Decisions:** [Gimli's ADR 0004](../../adr/0004-task-routing.md),
  [Gimli's ADR 0008](../../adr/0008-one-change-one-worktree.md) and
  [Gimli's ADR 0009](../../adr/0009-parallel-streams-in-build.md).

Build hands each task of a [change folder](../../changes/README.md) to an
agent whose model and effort fit the task's kind and complexity, and keeps
the commits itself. The task fields are defined in
[`docs/changes/README.md`](../../changes/README.md#tasksmd).

## Requirements

### Requirement ROUTE-1: Route a task by kind and complexity

Given a task's kind and complexity, the system SHALL print the agent, model
and effort from this table, as one line `<agent> <model> <effort>`. The agent
is `gimli:<kind>`; each cell gives the model and the effort, chosen
independently.

| Kind | low | medium | high |
|---|---|---|---|
| design | sonnet medium | sonnet high | opus high |
| spec | sonnet medium | sonnet high | opus high |
| test-design | sonnet medium | sonnet high | opus high |
| implement | sonnet low | sonnet medium | opus high |
| test-unit | haiku low | sonnet low | sonnet medium |
| test-e2e | sonnet low | sonnet medium | opus high |
| docs | haiku low | sonnet medium | opus high |
| review | sonnet high | opus medium | opus high |

For `docs`, the levels mean: `low` is a mechanical change the task states
exactly, such as a version number, a named parameter, spelling, or a README
line for a described change; `medium` is deciding what to write, explaining
new behaviour, updating architecture documents, or keeping several files in
step; `high` is recording decisions and their trade-offs, or resolving
documents that conflict.

The table is the default routing policy. Complexity chooses the model and
effort; the issue's risk tier chooses the assurance (review and human
approval), not a stronger model.

#### Scenario ROUTE-1.1: High complexity

- **WHEN** `scripts/route.sh implement high` runs
- **THEN** it prints `gimli:implement opus high` and exits with status 0

#### Scenario ROUTE-1.2: Low complexity

- **WHEN** `scripts/route.sh docs low` runs
- **THEN** it prints `gimli:docs haiku low` and exits with status 0

#### Scenario ROUTE-1.3: Effort independent of model

- **WHEN** `scripts/route.sh review low` runs
- **THEN** it prints `gimli:review sonnet high` and exits with status 0

#### Scenario ROUTE-1.4: Every cell

- **WHEN** `scripts/route.sh` runs for each kind and complexity pair in the
  table
- **THEN** each prints the agent and the model and effort in that cell

### Requirement ROUTE-2: Reject invalid input

The system SHALL exit with status 2, print nothing on standard output, and
name the valid values when its input is invalid.

#### Scenario ROUTE-2.1: Unknown kind

- **WHEN** `scripts/route.sh deploy low` runs
- **THEN** it names the valid kinds and exits with status 2

#### Scenario ROUTE-2.2: Unknown complexity

- **WHEN** `scripts/route.sh implement extreme` runs
- **THEN** it names the valid complexity levels and exits with status 2

#### Scenario ROUTE-2.3: Wrong number of arguments

- **WHEN** `scripts/route.sh` runs with no arguments, one, or more than two,
  other than `--next` followed by two
- **THEN** it prints its usage and exits with status 2

### Requirement ROUTE-3: Delegate the tasks of a change folder

When Build works through a change folder's `tasks.md`, it SHALL hand each
task to the agent, model and effort `route.sh` gives, starting the tasks
`scripts/tasks.sh` names (ROUTE-5), at the same time when it names several
(ROUTE-6), and make each commit itself.

#### Scenario ROUTE-3.1: Task handed to its agent

- **GIVEN** a `todo` task of kind `implement` and complexity `high` whose
  dependencies are `done`
- **WHEN** Build takes it
- **THEN** it calls the agent `gimli:implement` with model `opus` and effort
  `high`
- **AND** gives it the task's section of `tasks.md`, its Owns list, the
  Decisions of `design.md`, the spec sections for the scenarios it covers,
  the folder's `test-design.md` when the task depends on a `test-design` task,
  directly or through other tasks, the architecture principles, and the
  absolute path of the change's worktree to work in

**Verified by:** [fixture #127](https://github.com/schalkje/Gimli/issues/127#issuecomment-7460240138): `claude -p "/build 127"` handed T2 (`implement`, `high`) to `gimli-implement` with `opus` and `high`, and every agent prompt named the worktree to work in (Test comment of PR #125). Earlier evidence, before the change: [fixture run on #60](https://github.com/schalkje/Gimli/pull/62), summarised under AC5 in [PR #59](https://github.com/schalkje/Gimli/pull/59): Build handed five tasks to the agent, model and effort `route.sh` gave. The test design for an indirect dependency: the [retro of shifu #20](https://github.com/schalkje/shifu/issues/20#issuecomment-8094989781), where the orchestrator first left it out of a packet and then added it; the rule in this form is not yet verified by a run.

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
  it, naming a stream worktree by its path. "As Build last left them" changes only by Build's own commits, pushes
  and stream worktrees, never by reading the refs again. Other branches,
  tags and the stash, which parallel sessions move, are not checked.

**Verified by:** [fixture #175](https://github.com/schalkje/Gimli/issues/175#issuecomment-7714209602): the change branch moved after Build's step 5 check and before its commit, and the check right before the commit stopped Build with no commit on top; [fixture #173](https://github.com/schalkje/Gimli/issues/173#issuecomment-7714208969): a stream worktree's HEAD moved in the same window and Build stopped, naming the worktree; [fixture #177](https://github.com/schalkje/Gimli/issues/177#issuecomment-7714210305): the remote copy moved in that window and Build stopped and pushed nothing; [fixture #167](https://github.com/schalkje/Gimli/issues/167#issuecomment-7714207058): a stream worktree switched to a branch at the same commit stopped Build, naming its path; [fixture #169](https://github.com/schalkje/Gimli/issues/169#issuecomment-7714207763): Build's own commits, stream worktrees and push never stopped it, nor did a branch created in a stream worktree without switching (Test comment of PR #166). The check of a commit's parent ("in the parent of that commit") is not verified by a run: no harness can move a ref between Build's check and its `git commit`; the review task of #165 read the skill for it. Earlier evidence: [fixture #141](https://github.com/schalkje/Gimli/issues/141#issuecomment-7669569348): while two agents ran, other branches, a tag and the stash moved and Build committed every task; [fixture #145](https://github.com/schalkje/Gimli/issues/145#issuecomment-7669610141), [fixture #147](https://github.com/schalkje/Gimli/issues/147#issuecomment-7669616574), [fixture #149](https://github.com/schalkje/Gimli/issues/149#issuecomment-7669638935) and [fixture #151](https://github.com/schalkje/Gimli/issues/151#issuecomment-7669633475): a commit on the change branch, on a stream worktree's HEAD, on the remote branch, and a switch of the change worktree each made Build stop with `## Build: incomplete` and publish nothing; [fixture #137](https://github.com/schalkje/Gimli/issues/137#issuecomment-7669556731): a one-stream build committed as before (Test comment of PR #136). Earlier evidence, before this change: [fixture #127](https://github.com/schalkje/Gimli/issues/127#issuecomment-7460240138): while `/build 127`'s first agent was held, another worktree's branch got a commit, a new branch was pushed to `origin` and the start checkout's `main` got a commit, and Build went on to commit all three tasks with their `Routed:` lines; [fixture #128](https://github.com/schalkje/Gimli/issues/128#issuecomment-7460265593): a commit on the change branch during the hold made Build stop with `## Build: incomplete` and publish nothing (Test comment of PR #125); [fixture run on #60](https://github.com/schalkje/Gimli/pull/62), summarised under AC5 in [PR #59](https://github.com/schalkje/Gimli/pull/59): each task committed with its `Routed:` line, no ref moved.

#### Scenario ROUTE-3.3: File outside the task

- **GIVEN** an agent changed a file that is not in its task's Owns list
- **WHEN** Build checks the changed files in the worktree the task ran in
- **THEN** Build reverts the change and returns the task to the agent once
  with the Owns list
- **AND** if the agent changes such a file again, Build reverts it or keeps
  it, and records either as a deviation; a reverted second change is a
  failed attempt (ROUTE-8)
- **AND** it never commits such a change without a deviation

**Verified by:** [fixture #143](https://github.com/schalkje/Gimli/issues/143#issuecomment-7669623124): T2's stray files in its stream worktree were reverted and the task returned once with its Owns list; a second stray was reverted and counted as a failed attempt; no stray reached a commit (Test comment of PR #136). Enforcing the rule instead is #64.

#### Scenario ROUTE-3.4: Process left running

- **GIVEN** an agent with Bash has finished a task
- **WHEN** Build checks the agent's work
- **THEN** Build checks that every PID in the report's `Processes started:`
  line is no longer running
- **AND** a PID still running under the reported command is stopped by its
  process tree and recorded as a deviation, or, if Build cannot stop it,
  named to the owner with its PID and command
- **AND** a PID running under another command is left alone, since the
  number may have been reused, and recorded as a deviation
- **AND** a report without a `Processes started:` line is recorded as a
  deviation
- **AND** Build stops no process by image name and none outside that PID's
  process tree

**Verified by:** not yet: no Build run has had an agent leave a process running.

### Requirement ROUTE-4: No routing without a change folder

When a change has no change folder, Build SHALL do the work itself, without
delegating.

#### Scenario ROUTE-4.1: Comment plan

- **GIVEN** an issue whose `## Plan` comment links no change folder
- **WHEN** `/gimli:build` runs
- **THEN** it implements the plan's Steps in the main session and calls no
  `gimli:*` agent

**Verified by:** [fixture run on #61](https://github.com/schalkje/Gimli/pull/63), summarised under AC6 in [PR #59](https://github.com/schalkje/Gimli/pull/59): a comment plan built in the main session, with no `gimli-*` agent.

### Requirement ROUTE-5: Choose the tasks to start

Given a change folder's `tasks.md` and the IDs of the tasks running,
`scripts/tasks.sh ready <tasks.md> [<running ID>...]` SHALL print one line
`start T<n>` per task to start and one line `wait T<n> T<m> <path>` per task
held back only because task `T<m>` owns `<path>` too, both lowest ID first,
and exit with status 0. A task starts when its status is `todo`, it is not
running, every task it depends on is `done`, no running or already chosen
task is in its stream, no running or already chosen task owns one of its
files, and fewer than 3 tasks would be running. Two Owns entries overlap
when they are equal or one holds the other, ignoring case: a folder, ending
in `/`, holds what starts with it, and any entry holds what starts with it
and `/`; `none` overlaps nothing.

#### Scenario ROUTE-5.1: Contract first

- **GIVEN** T1 in stream A with no dependencies, and T2 in stream B and T3
  in stream C that depend on T1, all `todo`
- **WHEN** `tasks.sh ready tasks.md` runs
- **THEN** it prints `start T1` only and exits with status 0

#### Scenario ROUTE-5.2: Fan-out

- **GIVEN** the tasks of ROUTE-5.1 with T1 `done`
- **WHEN** `tasks.sh ready tasks.md` runs
- **THEN** it prints `start T2` and `start T3`, in that order

#### Scenario ROUTE-5.3: One task per stream

- **GIVEN** T2 and T4 in stream B, both `todo` with their dependencies
  `done`, and T2 running
- **WHEN** `tasks.sh ready tasks.md T2` runs
- **THEN** it prints no line for T4 or T2

#### Scenario ROUTE-5.4: Owns overlap

- **GIVEN** T2 in stream B and T3 in stream C, both ready, and both owning
  `docs/a.md`
- **WHEN** `tasks.sh ready tasks.md` runs
- **THEN** it prints `start T2` and `wait T3 T2 docs/a.md`

#### Scenario ROUTE-5.5: The limit

- **GIVEN** four ready tasks in four streams, none overlapping
- **WHEN** `tasks.sh ready tasks.md` runs, and again with one of them
  running
- **THEN** the first prints `start` for the three lowest IDs, and the second
  for the two lowest of the other three

#### Scenario ROUTE-5.6: One stream

- **GIVEN** a `tasks.md` whose tasks are all in stream A
- **WHEN** `tasks.sh ready tasks.md` runs after each task in turn is set to
  `done`
- **THEN** each run prints `start` for exactly the next `todo` task whose
  dependencies are `done`, lowest ID first, the order Build follows today

#### Scenario ROUTE-5.7: Invalid input

- **WHEN** `tasks.sh` runs with invalid input:
  - no arguments
  - a file that does not exist
  - a task with no Stream, Depends on, Owns or Status line, or with one of
    its field lines written twice
  - a task whose Depends on is empty
  - a Stream that is not one capital letter (`A` to `Z`)
  - a task that depends on an ID that is not a task
  - an Owns value that is neither `none` nor a path in backticks
  - an Owns line with an odd number of backticks, or with text outside its
    backticks other than commas and spaces
  - an Owns path that starts with `/`, `./` or `../`, holds `//`, `/./`,
    `/../` or a backslash, or starts or ends with a space
  - two tasks with the same ID
  - a task heading not written `### T<n>: <title>`, such as one without
    its colon, at another level or indented
  - a line right after a field line that is neither blank, another field
    line nor a heading
- **THEN** it prints nothing on standard output, names the problem, and
  exits with status 2
- **AND** lines inside a fenced code block (from a line starting with
  three backticks to the next such line) are not read, so an example task
  there is not a task

### Requirement ROUTE-6: Run tasks of different streams at once

When `tasks.sh` names more than one task to start, or one while another is
running, Build SHALL run each in its own stream worktree, a detached
checkout of the change branch's tip, at the same time as the others, and
commit each task on the change branch with its own `Routed:` line. A task
that runs alone runs in the change worktree, as before. While tasks run in
stream worktrees, a file in the change worktree belongs to the running task
that owns it.

#### Scenario ROUTE-6.1: Streams overlap in time

- **GIVEN** a change folder with a contract task T1 and two streams that
  depend on it
- **WHEN** `/gimli:build` runs
- **THEN** T1 runs and is committed before the streams start
- **AND** the first tasks of both streams run at the same time, each in its
  own stream worktree
- **AND** each is committed on the change branch in its own commit with its
  own `Routed:` line

**Verified by:** [fixture #141](https://github.com/schalkje/Gimli/issues/141#issuecomment-7669569348): T2 and T3 ran at the same time in `--b` and `--c`, each Agent call started before the other's report, and both were committed with their `Routed:` lines (Test comment of PR #136).

#### Scenario ROUTE-6.2: A stray edit while another stream runs

- **GIVEN** two tasks running in stream worktrees
- **WHEN** one agent changes a file outside its task's Owns list
- **THEN** Build reverts that change and returns the task to its agent, as
  ROUTE-3.3 says
- **AND** the change is in neither task's commit

**Verified by:** [fixture #143](https://github.com/schalkje/Gimli/issues/143#issuecomment-7669623124): stray files in T2's stream worktree were reverted while T3 ran, T2 was returned once, then a second stray was reverted and counted as T2's failed attempt; no stray reached a commit (Test comment of PR #136).

#### Scenario ROUTE-6.3: No stream worktree left behind

- **WHEN** Build finishes, stops or defers a task that ran in a stream
  worktree
- **THEN** that stream worktree is removed, `git worktree list` names no
  stream worktree this Build run added when Build reports, and no branch was
  created for it

**Verified by:** [fixture #141](https://github.com/schalkje/Gimli/issues/141#issuecomment-7669569348), [fixture #145](https://github.com/schalkje/Gimli/issues/145#issuecomment-7669610141) and [fixture #161](https://github.com/schalkje/Gimli/issues/161#issuecomment-7671828908): no stream worktree was left after a published build or a stop (Test comment of PR #136).

#### Scenario ROUTE-6.4: One stream builds as before

- **GIVEN** a change folder whose tasks are all in one stream, none of which
  fails (a failing task is retried and escalated as ROUTE-8 says)
- **WHEN** `/gimli:build` runs
- **THEN** every task runs in the change worktree, and the commits, comments
  and stage moves are those Build made before this requirement

**Verified by:** [fixture #137](https://github.com/schalkje/Gimli/issues/137#issuecomment-7669556731) against the reference run [fixture #139](https://github.com/schalkje/Gimli/issues/139#issuecomment-7669558314) with the skill on `main`: a one-stream build added no stream worktree and committed in the same order (Test comment of PR #136).

#### Scenario ROUTE-6.5: An agent writes in the change worktree

- **GIVEN** tasks running in stream worktrees
- **WHEN** a path changes in the change worktree that one running task owns
- **THEN** Build restores or deletes it there and does not stop
- **AND** that task's attempt has failed, so Build returns it naming the path
  and retries and escalates as ROUTE-8 says
- **AND** a path in the change worktree that no running task owns stops Build
  as ROUTE-3.2 says

**Verified by:** [fixture #161](https://github.com/schalkje/Gimli/issues/161#issuecomment-7671827694): T2's own files written into the change worktree during its first and second attempts were restored and deleted by path, Build did not stop, and T2 was escalated to `gimli-implement sonnet medium`; [fixture #163](https://github.com/schalkje/Gimli/issues/163#issuecomment-7671865490): a file no running task owns made Build stop with `## Build: incomplete` and publish nothing (Test comment of PR #136).

#### Scenario ROUTE-6.6: A stream worktree path in use

- **GIVEN** a stream worktree path that `git worktree list` already names,
  or at which something exists on disk
- **WHEN** Build makes the stream worktree for a task
- **THEN** Build removes the entry and adds the stream worktree there only
  when the entry is a detached worktree
- **AND** when the entry holds a branch, or the path is a folder that is no
  worktree, Build leaves it as it is, adds the stream worktree at the lowest
  free `-<n>` path from `-2`, and records a deviation naming both paths

**Verified by:** [fixture #169](https://github.com/schalkje/Gimli/issues/169#issuecomment-7714207763): a detached leftover at a stream path was removed and reused, while a worktree on a branch and two plain folders at stream paths were left byte-for-byte as they were, and Build took the lowest free `-<n>` paths with a deviation naming both paths (Test comment of PR #166).

### Requirement ROUTE-7: Name a stronger route

`scripts/route.sh --next <kind> <complexity>` SHALL print the route of the
next complexity level in the routing table, `low` to `medium` and `medium`
to `high`; from `high` it SHALL print `gimli:<kind> opus high` when the
high cell is not `opus high`, and otherwise print nothing and exit with
status 1.

#### Scenario ROUTE-7.1: Next level

- **WHEN** `scripts/route.sh --next implement low` runs
- **THEN** it prints `gimli:implement sonnet medium` and exits with status 0

#### Scenario ROUTE-7.2: From high to opus

- **WHEN** `scripts/route.sh --next test-unit high` runs
- **THEN** it prints `gimli:test-unit opus high` and exits with status 0

#### Scenario ROUTE-7.3: Nothing stronger

- **WHEN** `scripts/route.sh --next implement high` runs
- **THEN** it prints nothing and exits with status 1

#### Scenario ROUTE-7.4: Invalid input

- **WHEN** `scripts/route.sh --next deploy low` or
  `scripts/route.sh --next implement extreme` runs
- **THEN** it names the valid values and exits with status 2, as ROUTE-2
  says

### Requirement ROUTE-8: Escalate a task that fails

Build SHALL return a task whose attempt failed to the same route once, and
after a second failed attempt to the route `route.sh --next` gives, once. A
failed attempt is a report that the task is not done, a check Build runs
from the report failing, a second change outside the Owns list that Build
reverts, or a report that names no check on an `implement`, `test-unit` or
`test-e2e` task whose Covers field lists a scenario.

#### Scenario ROUTE-8.1: Escalated after two failures

- **GIVEN** a task whose agent fails it twice on its routed model
- **WHEN** Build handles the second failure
- **THEN** it returns the task to the route `route.sh --next` gives
- **AND** if that attempt succeeds, the commit has `Routed:` with the
  stronger route and `Escalated-from:` with the routed one
- **AND** a `## Build: deviation` comment records the escalation

**Verified by:** [fixture #159](https://github.com/schalkje/Gimli/issues/159#issuecomment-7669701496): after two failed attempts in a stream worktree Build ran `route.sh --next` and the escalated route committed the task with `Escalated-from:` (Test comment of PR #136).

#### Scenario ROUTE-8.2: Fails after escalation

- **GIVEN** a task whose escalated attempt fails, or that has no stronger
  route
- **WHEN** Build handles the failure
- **THEN** it defers the task and the tasks that depend on it, with the
  agent's changes reverted and a deviation entry each

**Verified by:** [fixture #155](https://github.com/schalkje/Gimli/issues/155#issuecomment-7669565211): a task that failed after escalation was deferred with its change reverted and its dependant deferred too, and a task with no next route was deferred after two failures (Test comment of PR #136).

## Retired scenario IDs

None.
