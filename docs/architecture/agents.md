# Agents

Part of the [architecture](README.md).

The agents in [`agents/`](../../agents/), named `gimli:<kind>` once the
plugin loads them, do the tasks of a
[change folder](../changes/README.md) for `/gimli:build`. Which agent, model and
effort a task gets is the [task routing spec](../specs/task-routing/spec.md);
why it works this way is [Gimli's ADR 0004](../adr/0004-task-routing.md). This page
says what the agents are and what each one is given.

## Roster

One agent per task kind. Its frontmatter `model` and `effort` are the
medium-complexity cell of the routing table, so an agent run without routing
behaves like a medium task; `/gimli:build` passes the cell's model and effort on
every call.

| Agent | Kind | Default | Tools | Changes files |
|---|---|---|---|---|
| [`gimli:design`](../../agents/design.md) | `design` | sonnet, high | Read, Grep, Glob, Edit, Write | Yes |
| [`gimli:spec`](../../agents/spec.md) | `spec` | sonnet, high | Read, Grep, Glob, Edit, Write | Yes |
| [`gimli:implement`](../../agents/implement.md) | `implement` | sonnet, medium | Read, Grep, Glob, Edit, Write, Bash, TaskStop | Yes |
| [`gimli:test-design`](../../agents/test-design.md) | `test-design` | sonnet, high | Read, Grep, Glob, Edit, Write | Yes |
| [`gimli:test-unit`](../../agents/test-unit.md) | `test-unit` | sonnet, low | Read, Grep, Glob, Edit, Write, Bash, TaskStop | Yes |
| [`gimli:test-e2e`](../../agents/test-e2e.md) | `test-e2e` | sonnet, medium | Read, Grep, Glob, Edit, Write, Bash, TaskStop | Yes |
| [`gimli:docs`](../../agents/docs.md) | `docs` | sonnet, medium | Read, Grep, Glob, Edit, Write | Yes |
| [`gimli:review`](../../agents/review.md) | `review` | opus, medium | Read, Grep, Glob, Bash, TaskStop | No |

Agents that write code or tests get Bash to run their checks, and `TaskStop` to stop
a background command of their own; agents that
write documents do not need it; the review agent reads and runs checks but
changes nothing.

## Context packet

An agent starts with only what its task needs, the rule of
[Gimli's ADR 0001](../adr/0001-progressive-disclosure.md) applied to agents. Less
context also lets a cheaper model do the task. `/gimli:build` gives each agent:

| Part | From |
|---|---|
| The task's own section | `tasks.md`: title, fields and description |
| The files it may change | the task's Owns list |
| The design decisions | the Decisions section of `design.md` |
| What it implements or tests | the spec or delta sections for the scenario IDs in the task's Covers field |
| The cases to test | the folder's `test-design.md`, when the task depends on a `test-design` task, directly or through other tasks |
| The rewritten rule to try | on a return for a gap in an earlier fix, the final `review` task gets the list of cases of step 2 of section 8 of the [shared preamble](../../skills/_shared/preamble.md), with every earlier finding, each wrong case of a run that stopped, the cases of earlier calls with their outcome, the places where the rule now stands, and the request to try it on cases ([`delegating.md`](../../skills/build/delegating.md), step 3) |
| Where it works | the absolute path of the change's worktree, or of the task's stream worktree when tasks run together; the agent works and runs commands only there |
| What it is reviewed against | the Principles section of the working repository's `docs/architecture/README.md`, when it has one; in Gimli's repository, the [architecture overview](README.md#principles) |

Anything else, such as a file the task names or an existing pattern to
follow, the agent reads when it needs it.

## How Build uses an agent

1. `scripts/route.sh <kind> <complexity>` gives the agent, model and effort.
2. Build calls the agent with the context packet, that model and that effort.
   `scripts/tasks.sh` chooses which tasks run together, at most three, one
   per stream ([ROUTE-5](../specs/task-routing/spec.md)). A task that runs
   alone works in the change's worktree; tasks that run together each work
   in a stream worktree and come back as a patch Build applies
   ([ROUTE-6](../specs/task-routing/spec.md); [Gimli's ADR 0009](../adr/0009-parallel-streams-in-build.md)).
   Tasks that need the same single thing, such as a suite with a fixed port, own
   one same path, so they run one after the other ([Long commands](#long-commands)).
3. The agent changes files and reports back. It never commits, pushes,
   changes a label or posts a comment.
4. Build compares the changed files with the task's Owns list. A change to a
   file outside it is reverted and the task returned to the agent once, with
   the list; if it happens again, Build reverts or keeps it and records a
   `## Build: deviation` either way. It is never committed silently.
   While tasks run in stream worktrees, Build also checks the change
   worktree's status when it handles each report and before each patch. A
   file there that a running task owns is that task's: Build restores or
   deletes it and counts that task's attempt as failed. A file that no running
   task owns stops Build ([task routing spec](../specs/task-routing/spec.md),
   ROUTE-6.5).
   Build checks the change branch, its remote copy, the worktree's HEAD and
   each stream worktree's HEAD when it handles a report, and right before and
   right after each of its own commits. If one of them moved, or a stream
   worktree is no longer detached, Build stops without publishing, removes
   the stream worktrees and reports it instead of repairing it. The record
   changes only by Build's own commits, pushes and stream worktrees. Other
   branches, tags and the stash are shared by every worktree and moved by
   parallel sessions, so the check ignores them
   ([task routing spec](../specs/task-routing/spec.md), ROUTE-3.2).
   Build removes an existing entry at a stream worktree path only when it is
   a detached worktree. A worktree on a branch there, or a folder that is no
   worktree, belongs to someone else: Build leaves it and uses the next free
   `-<n>` path ([task routing spec](../specs/task-routing/spec.md), ROUTE-6.6).
   The check sees tracked and untracked files in the change's worktree, not
   gitignored files or files outside it. A task the agent cannot finish is
   fixed by Build as a deviation, with a `Fixed-by: build` line in its commit,
   or deferred with the agent's changes reverted.
5. Build checks each process in the report's `Processes started:` line
   ([Processes](#processes); [scenario ROUTE-3.4](../specs/task-routing/spec.md#scenario-route-34-process-left-running)).
   For each PID it runs `tasklist /FI "PID eq <pid>"` on Windows or
   `kill -0 <pid>` elsewhere. For a PID still running it reads the command
   line: `powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter 'ProcessId=<pid>').CommandLine"`
   on Windows, `ps -o args= -p <pid>` elsewhere.
   - If it is the reported command, the process is the session's own: Build
     stops it by its process tree (as in [Processes](#processes)) and
     records a `## Build: deviation` naming it. If Build cannot stop it, it
     names the process to the owner with the PID and command.
   - If it differs, the number may have been reused, possibly by another
     process with the same image, such as the owner's own `node.exe`. Build
     leaves it alone and records the mismatch.

   A report without the line is recorded as a deviation; it does not fail
   the task. Build never stops a process by name or outside that process
   tree. The check is these commands, not a script: there is no parsing worth testing.
6. Build sets the task's status and commits, with a line
   `Routed: <agent> <model> <effort>` in the message.
7. A task that fails is tried once more on the same route, then once on the
   next one from `scripts/route.sh --next`, then deferred. The commit of an
   escalated task has an `Escalated-from:` line
   ([ROUTE-8](../specs/task-routing/spec.md)).

The Owns check is what lets Build run tasks of different streams side by
side without conflicts.

## Deterministic before a model

An agent never does what a script or tool does reliably: running tests,
formatting, checking links, changing labels or merging. An agent with Bash
runs the tool, reads the result, and fixes what the result shows; one without
Bash names in its report the checks Build should run. Files a check
generates are removed again unless the task owns them.

## Long commands

An agent that runs a command that may take minutes, such as a test suite:

- starts it in the background (the Bash tool's `run_in_background`) and goes on
  with other work, or stops, until it is told that the command has ended. It
  changes no file that the running command reads, or runs the command again after
  its last change;
- never waits for it with a foreground `sleep` or a blocking loop, which goes on
  after the command has ended and shows nobody any progress;
- reports only after the command has ended, with its result. A command that ended
  by itself is no entry under `Processes started:`; a process it left behind is;
- stops a background command of its own that hangs with the `TaskStop` tool and the
  task ID that Bash gave, and says so in its report.

The one exception is an agent that nothing can wake: one that Build called in the
foreground, or one in a non-interactive session (`claude -p`), which ends when
every agent has stopped and kills their background commands. Build says so in the
prompt, and the agent runs the command in the foreground with the Bash tool's
longest timeout: it still goes on as soon as the command ends. A command that
outlasts that timeout is not stopped: the Bash tool moves it to the background and
gives its task ID. The agent starts no second copy. It waits with foreground commands
of at most a minute each, until it is told that the command has ended or its output
shows it, and only then reports, because the command is stopped when the agent
reports. One that hangs it stops, as above.

An agent that stops to wait gives Build a notice that says so. That notice is not
the report: the task still runs. When an agent gives no report at all, Build stops
the agent with `TaskStop`, which stops its background commands too. So Build never has
to find out which process was the agent's.

Tasks of different streams may need the same single thing, such as an end-to-end
suite with a fixed port. They all have one same path in their Owns list, the
suite's configuration or script, so `scripts/tasks.sh` runs them one after the
other ([ROUTE-5.4](../specs/task-routing/spec.md#scenario-route-54-owns-overlap)).
Build adds the path where the plan left it out. A path that a task owns only to
take its turn is no file that its agent may change; a stray change to it in the
change's worktree is still that task's
([ROUTE-6.5](../specs/task-routing/spec.md#scenario-route-65-an-agent-writes-in-the-change-worktree)).

Why: in Shifu ([schalkje/shifu#58](https://github.com/schalkje/shifu/issues/58))
agents waited three to nine minutes in loops of fixed sleeps, and two agents
waited for each other's browsers
([issue #405](https://github.com/schalkje/Gimli/issues/405)).

## Processes

An agent with Bash may start a process, such as a server for an end-to-end
test. This section is the whole rule; the agents and skills that run commands
point here. It applies equally to the main session when Build or Test run
commands themselves.

Why: in Shifu ([schalkje/shifu#2](https://github.com/schalkje/shifu/issues/2))
an agent tried `taskkill` on every `node.exe` to stop the one server it had
started, which would have killed the owner's tools and other sessions' servers
([issue #75](https://github.com/schalkje/Gimli/issues/75)).

**Stop only what you started.**

- Stop a process by its PID or process tree. On Windows use
  `taskkill /T /F /PID <pid>`, because `npx` and `npm run` start child
  processes. Elsewhere start the server in its own process group (`setsid`)
  and stop the group with `kill -- -<pid>`, but only when
  `ps -o pgid= -p <pid>` prints that same PID; otherwise the group is a shell
  you did not start, so stop the PID alone with `kill <pid>`.
- Never stop a process by image name or with a blanket kill: not
  `taskkill /IM`, `killall`, `pkill` or `Stop-Process -Name`.
- Leave nothing running when you report. A process you cannot stop goes in
  your report with its PID; do not escalate.
- A background server uses a fixed, task-specific port where the tool allows
  it, so it can be found again.
- A tool that starts and stops its own server, such as Playwright's
  `webServer`, leaves nothing to stop.

**Report the processes.** Every agent with Bash ends its report with a line
`Processes started:`, followed by one line per process it started:
`- <pid> <command line> stopped` or `running`. With none, the line is
`Processes started: none`. One entry per line, because a command line
contains spaces and quotes.

- The PID is the root of the tree you started, such as the `cmd`, `npx` or
  `node` process, on Windows as a Windows PID. Find it by its fixed port
  with `netstat -ano` (or `lsof -i :<port>`), and walk up the parents to the
  root you started. In Git Bash `$!` is an MSYS PID, and
  `/proc/<pid>/winpid` may name the `bash.exe` that wraps the command, not
  the server. A `bash.exe` whose command line is the session's shell is
  never an entry: every shell of every session has that command line, so
  Build could not tell yours from another session's.
- The command is the process's command line as the system reports it, not as
  the agent typed it, so Build can compare the two exactly. Read it with the
  commands in [step 5 of How Build uses an agent](#how-build-uses-an-agent).
