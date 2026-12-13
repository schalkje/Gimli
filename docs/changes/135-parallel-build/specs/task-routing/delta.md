# Delta: task-routing

Part of the [change folder for #135](../../design.md). Changes the
[task-routing spec](../../../../specs/task-routing/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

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
- **WHEN** `/build` runs
- **THEN** T1 runs and is committed before the streams start
- **AND** the first tasks of both streams run at the same time, each in its
  own stream worktree
- **AND** each is committed on the change branch in its own commit with its
  own `Routed:` line

#### Scenario ROUTE-6.2: A stray edit while another stream runs

- **GIVEN** two tasks running in stream worktrees
- **WHEN** one agent changes a file outside its task's Owns list
- **THEN** Build reverts that change and returns the task to its agent, as
  ROUTE-3.3 says
- **AND** the change is in neither task's commit

#### Scenario ROUTE-6.3: No stream worktree left behind

- **WHEN** Build finishes, stops or defers a task that ran in a stream
  worktree
- **THEN** that stream worktree is removed, `git worktree list` names no
  stream worktree when Build reports, and no branch was created for it

#### Scenario ROUTE-6.4: One stream builds as before

- **GIVEN** a change folder whose tasks are all in one stream, none of which
  fails (a failing task is retried and escalated as ROUTE-8 says)
- **WHEN** `/build` runs
- **THEN** every task runs in the change worktree, and the commits, comments
  and stage moves are those Build made before this requirement

#### Scenario ROUTE-6.5: An agent writes in the change worktree

- **GIVEN** tasks running in stream worktrees
- **WHEN** a path changes in the change worktree that one running task owns
- **THEN** Build restores or deletes it there and does not stop
- **AND** that task's attempt has failed, so Build returns it naming the path
  and retries and escalates as ROUTE-8 says
- **AND** a path in the change worktree that no running task owns stops Build
  as ROUTE-3.2 says

### Requirement ROUTE-7: Name a stronger route

`scripts/route.sh --next <kind> <complexity>` SHALL print the route of the
next complexity level in the routing table, `low` to `medium` and `medium`
to `high`; from `high` it SHALL print `gimli-<kind> opus high` when the
high cell is not `opus high`, and otherwise print nothing and exit with
status 1.

#### Scenario ROUTE-7.1: Next level

- **WHEN** `scripts/route.sh --next implement low` runs
- **THEN** it prints `gimli-implement sonnet medium` and exits with status 0

#### Scenario ROUTE-7.2: From high to opus

- **WHEN** `scripts/route.sh --next test-unit high` runs
- **THEN** it prints `gimli-test-unit opus high` and exits with status 0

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

#### Scenario ROUTE-8.2: Fails after escalation

- **GIVEN** a task whose escalated attempt fails, or that has no stronger
  route
- **WHEN** Build handles the failure
- **THEN** it defers the task and the tasks that depend on it, with the
  agent's changes reverted and a deviation entry each

## MODIFIED

#### Scenario ROUTE-2.3: Wrong number of arguments

- **WHEN** `scripts/route.sh` runs with no arguments, one, or more than two,
  other than `--next` followed by two
- **THEN** it prints its usage and exits with status 2

### Requirement ROUTE-3: Delegate the tasks of a change folder

When Build works through a change folder's `tasks.md`, it SHALL hand each
task to the agent, model and effort `route.sh` gives, starting the tasks
`scripts/tasks.sh` names (ROUTE-5), at the same time when it names several
(ROUTE-6), and make each commit itself.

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
  last left them; if not, Build starts nothing more, commits nothing more,
  removes the stream worktrees, and stops without publishing and reports
  it. Other branches, tags and the stash, which parallel sessions move, are
  not checked.

#### Scenario ROUTE-3.3: File outside the task

- **GIVEN** an agent changed a file that is not in its task's Owns list
- **WHEN** Build checks the changed files in the worktree the task ran in
- **THEN** Build reverts the change and returns the task to the agent once
  with the Owns list
- **AND** if the agent changes such a file again, Build reverts it or keeps
  it, and records either as a deviation; a reverted second change is a
  failed attempt (ROUTE-8)
- **AND** it never commits such a change without a deviation

## REMOVED

None.

## Retired by this change

None.
