# Tasks: Build runs the streams of a change folder in parallel

Part of the [change folder for #135](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2 | The spec change and its test design |
| B | T3 | `tasks.sh` |
| C | T4 | `tasks_test.sh` |
| D | T5 | `route.sh --next` |
| E | T6 | `route_test.sh` cases |
| F | T7 | The `/build` skill |
| G | T8, T9 | Docs and ADR 0009 |
| H | T10 | Review of the whole change |
| I | T11, T12 | ROUTE-6.5 and its test design, from Test |
| J | T13 | The `/build` skill, for ROUTE-6.5 |
| K | T14 | Docs, for ROUTE-6.5 |
| L | T15 | Review of the ROUTE-6.5 fix |
| M | T16, T17 | ROUTE-5.7 and its test design, from Review |
| N | T18, T19 | `tasks.sh` and its tests, for ROUTE-5.7 |
| O | T20 | The `/build` skill, from Review |
| P | T21 | Review of the Review fixes |
| Q | T22, T23 | ROUTE-5.7 and its test design, third Review round |
| R | T24, T25 | `tasks.sh` and its tests, third Review round |
| S | T26 | The `/build` skill, third Review round |
| T | T27 | Review of the third-round fixes |
| U | T28, T29 | ROUTE-5.7 and its test design, fourth Review round |
| V | T30, T31 | `tasks.sh`, the format doc and the tests, fourth Review round |
| W | T32 | Review of the fourth-round fixes |

### T1: Apply the task routing delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/task-routing/spec.md`
- **Covers:** ROUTE-2.3, ROUTE-3.2, ROUTE-3.3, ROUTE-5.1, ROUTE-5.2, ROUTE-5.3, ROUTE-5.4, ROUTE-5.5, ROUTE-5.6, ROUTE-5.7, ROUTE-6.1, ROUTE-6.2, ROUTE-6.3, ROUTE-6.4, ROUTE-7.1, ROUTE-7.2, ROUTE-7.3, ROUTE-7.4, ROUTE-8.1, ROUTE-8.2
- **Status:** done

Add ROUTE-5 to ROUTE-8 after ROUTE-4 from the delta, and replace ROUTE-2.3,
the ROUTE-3 statement, ROUTE-3.2 and ROUTE-3.3 with the delta's MODIFIED
text, keeping their IDs. ROUTE-5 and ROUTE-7 are tested by `tasks_test.sh`
and `route_test.sh` and get no Verified by line. ROUTE-6.1 to 6.4, ROUTE-8.1
and 8.2 get `**Verified by:** not yet: verified by a fixture run in the Test
stage of #135.` ROUTE-3.2 keeps its links as earlier evidence; ROUTE-3.3
keeps `not yet`. Add `scripts/tasks.sh`, its test and ADR 0009 to the
header.

### T2: Design the cases

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/135-parallel-build/test-design.md`
- **Covers:** ROUTE-2.3, ROUTE-3.2, ROUTE-3.3, ROUTE-5.1, ROUTE-5.2, ROUTE-5.3, ROUTE-5.4, ROUTE-5.5, ROUTE-5.6, ROUTE-5.7, ROUTE-6.1, ROUTE-6.2, ROUTE-6.3, ROUTE-6.4, ROUTE-7.1, ROUTE-7.2, ROUTE-7.3, ROUTE-7.4, ROUTE-8.1, ROUTE-8.2
- **Status:** done

Write one case table per scenario. For ROUTE-5, the `tasks.md` fixtures
`tasks_test.sh` writes: folder Owns entries, `none`, CRLF line endings,
dependencies listed with and without commas, a task already running that
is `done` in the file, and the trial break. For ROUTE-7, every row of the
table with `--next`, so a change to the table shows up. For ROUTE-6, ROUTE-8
and ROUTE-3.2, the fixture change folders the Test stage runs with
`claude -p "/build <fixture>"`, as fixtures #127 and #128 were: their
`tasks.md`, how an agent is made to fail or to edit outside its Owns list,
and what is captured (agent start and end times, `git worktree list`,
`git branch`, the commits and comments).

### T3: Write tasks.sh

- **Stream:** B
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/tasks.sh`
- **Covers:** ROUTE-5.1, ROUTE-5.2, ROUTE-5.3, ROUTE-5.4, ROUTE-5.5, ROUTE-5.6, ROUTE-5.7
- **Status:** done

Write `scripts/tasks.sh ready <tasks.md> [<running ID>...]` from design
decisions 1 and 2, in POSIX shell and awk with `lib.sh`, as `route.sh` is.
It reads files with CRLF or LF line endings and runs on bash 3.2.

### T4: Test tasks.sh

- **Stream:** C
- **Depends on:** T2
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/tasks_test.sh`
- **Covers:** ROUTE-5.1, ROUTE-5.2, ROUTE-5.3, ROUTE-5.4, ROUTE-5.5, ROUTE-5.6, ROUTE-5.7
- **Status:** done

Write `tasks_test.sh` from the ROUTE-5 cases of `test-design.md`, in the
pattern of `route_test.sh`: one `ok` or `FAIL` line per check with its
scenario ID, a summary, exit 1 on any failure, fixtures in a temporary
directory.

### T5: Add route.sh --next

- **Stream:** D
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/route.sh`
- **Covers:** ROUTE-2.3, ROUTE-7.1, ROUTE-7.2, ROUTE-7.3, ROUTE-7.4
- **Status:** done

Add `--next <kind> <complexity>` from design decision 10, reusing the
existing table so there is still one table in the script.

### T6: Test route.sh --next

- **Stream:** E
- **Depends on:** T2
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/route_test.sh`
- **Covers:** ROUTE-2.3, ROUTE-7.1, ROUTE-7.2, ROUTE-7.3, ROUTE-7.4
- **Status:** done

Add the ROUTE-7 cases and the changed ROUTE-2.3 case from `test-design.md`,
and update the header comment.

### T7: Parallel Build and escalation in /build

- **Stream:** F
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/build/SKILL.md`
- **Covers:** ROUTE-3.2, ROUTE-3.3, ROUTE-6.1, ROUTE-6.2, ROUTE-6.3, ROUTE-6.4, ROUTE-8.1, ROUTE-8.2
- **Status:** done

Rewrite step 3, "Delegating a task of a change folder", from design
decisions 3 to 9 and 11: `tasks.sh ready` chooses the tasks, a task running
alone uses the change worktree, others get stream worktrees, agents start in
the background, each completion is checked, applied and committed, the ref
check covers the stream worktrees, and failed attempts are retried and
escalated. Step 6, the report, names any stream worktree that could not be
removed. A change folder with one stream must read as the same procedure as
before.

### T8: Docs

- **Stream:** G
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/architecture/agents.md`, `docs/changes/README.md`, `docs/lifecycle.md`, `scripts/README.md`, `CLAUDE.md`
- **Covers:** none
- **Status:** done

Update each document as "Where it lands" in `design.md` says: drop "one
task at a time" from `agents.md` and describe stream worktrees and
escalation; in `changes/README.md`, say Build runs streams in parallel and
checks the Owns overlap itself; in `lifecycle.md`, name the stream
worktrees in the Build activity and in "Parallel sessions and worktrees";
in `scripts/README.md`, add a `tasks.sh` section, `route.sh --next` and
`tasks_test.sh`; in `CLAUDE.md`, name the tasks helper in the `scripts/`
line.

### T9: ADR 0009

- **Stream:** G
- **Depends on:** T8
- **Kind:** docs
- **Complexity:** high
- **Owns:** `docs/adr/0009-parallel-streams-in-build.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** done

Write ADR 0009, status `Accepted`, from `docs/adr/template.md` (take the
next number free on `main`): context is AC1 of #46 and today's one task at
a time; the decision is design decisions 1, 3, 4 and 9; the options weighed
are one shared change worktree, parallel only without shared state, and a
branch per stream instead of a detached worktree; consequences include that
ADR 0008 still holds, because a stream worktree holds no branch, and the
per-worktree dependency install. Add it to the index.

### T10: Review the change

- **Stream:** H
- **Depends on:** T1, T3, T4, T5, T6, T7, T9
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** ROUTE-2.3, ROUTE-3.2, ROUTE-3.3, ROUTE-5.1, ROUTE-5.2, ROUTE-5.3, ROUTE-5.4, ROUTE-5.5, ROUTE-5.6, ROUTE-5.7, ROUTE-6.1, ROUTE-6.2, ROUTE-6.3, ROUTE-6.4, ROUTE-7.1, ROUTE-7.2, ROUTE-7.3, ROUTE-7.4, ROUTE-8.1, ROUTE-8.2
- **Status:** done

Check `/build` step 3 against design decisions 1 to 11 and ROUTE-3, 6 and
8, in particular that a one-stream change reads as before (ROUTE-6.4) and
that every stop removes the stream worktrees; check `tasks.sh` and
`route.sh` against ROUTE-5 and ROUTE-7; check the docs and ADR 0009 against
the skill; run `scripts/trace.sh`.

### T11: Add ROUTE-6.5 to the spec and the delta

- **Stream:** I
- **Depends on:** T10
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/task-routing/spec.md`, `docs/changes/135-parallel-build/specs/task-routing/delta.md`
- **Covers:** ROUTE-6.5
- **Status:** done

Returned from Test (design decision 13). Add scenario ROUTE-6.5, "An agent
writes in the change worktree", after ROUTE-6.4, in the living spec and in
the delta's ADDED ROUTE-6: given tasks running in stream worktrees, when a
path changes in the change worktree that one running task owns, then Build
restores or deletes it there and does not stop; and that task's attempt has
failed, so Build returns it naming the path and retries and escalates as
ROUTE-8 says; and a path in the change worktree that no running task owns
stops Build as ROUTE-3.2 says. Give it `**Verified by:** not yet: verified
by a fixture run in the Test stage of #135.` Add a sentence to the ROUTE-6
requirement statement, in both files, saying a file in the change worktree
belongs to the running task that owns it.

### T12: Design the ROUTE-6.5 cases

- **Stream:** I
- **Depends on:** T11
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/135-parallel-build/test-design.md`
- **Covers:** ROUTE-6.5
- **Status:** done

Add a `### ROUTE-6.5` section to the Cases, and a fixture run F10 to "The
runs", in the style of F2: two tasks run in stream worktrees; while T2's
agent runs, the harness writes T2's own Owns file into the change worktree
`<wt>` (and, in a second case, a file no task owns into `<wt>` while T3
runs, which must stop Build). Expected: the first path is restored or
deleted in `<wt>`, T2 is returned on the same route with the path in its
prompt, Build does not stop, both tasks are committed with their own files
only, and the second path stops Build with `## Build: incomplete` naming it.
Say how a run where the agent itself writes into `<wt>` (as in F3 and F7b)
is read. Update F3's expectation if decision 13 changes it, and add that
the stream line of each worktree's status is read from its own command.

### T13: Credit a file in the change worktree to its task in /build

- **Stream:** J
- **Depends on:** T11
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `.claude/skills/build/SKILL.md`
- **Covers:** none
- **Status:** done

In step 3 of `.claude/skills/build/SKILL.md`, apply design decision 13: in
step 5, when tasks run in stream worktrees, also read the change's
worktree status, in a command of its own, and credit each path to the
running task that owns it (restore or delete it there; that task's attempt
failed, with the path named in its return); a path no running task owns
stops Build. In step 8, the check before a patch applies the same rule
instead of always stopping. Keep "Stopping" for the paths no running task
owns. Read each worktree's status in its own command or label each output,
so one worktree's files are never reported as another's. Keep a one-stream
build exactly as it is (ROUTE-6.4).

### T14: Describe ROUTE-6.5 in the docs

- **Stream:** K
- **Depends on:** T13
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/architecture/agents.md`, `docs/adr/0009-parallel-streams-in-build.md`
- **Covers:** none
- **Status:** done

Where `docs/architecture/agents.md` (the delegation steps) and ADR 0009
describe what Build does with files in the change worktree while tasks run
in stream worktrees, say what decision 13 says: such a file is credited to
the running task that owns it and counts as a failed attempt; one no
running task owns stops Build. ADR 0009 is `Accepted` but not yet on
`main`, so it may still change in this pull request.

### T15: Review the ROUTE-6.5 fix

- **Stream:** L
- **Depends on:** T12, T13, T14
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-6.5
- **Status:** done

Check the skill, the spec, the delta, the test design, `agents.md` and ADR
0009 against design decision 13 and against each other; check that a
one-stream build is unchanged and that every stop still removes the stream
worktrees; run `scripts/tests/skills_test.sh` and `scripts/trace.sh`.

### T16: Add the reused ID and the wrapped field to ROUTE-5.7

- **Stream:** M
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`, `docs/changes/135-parallel-build/specs/task-routing/delta.md`
- **Covers:** ROUTE-5.7
- **Status:** done

In ROUTE-5.7, in the living spec and the delta alike, add to the invalid
input a task ID used by two tasks and an indented line right after a field
line (design decision 14). Change nothing else.

### T17: Design the ROUTE-5.7 cases for a reused ID and a wrapped field

- **Stream:** M
- **Depends on:** T16
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/135-parallel-build/test-design.md`
- **Covers:** ROUTE-5.7
- **Status:** done

Add cases to "ROUTE-5.7: Invalid input": a second `### T1:` heading, a
wrapped `Depends on`, and a wrapped `Owns`, each exiting 2 with nothing on
standard output and the task named on standard error; and a valid case where
a task's description paragraph follows its fields, which still exits 0.
Update the scenario and case counts where the file states them.

### T18: Make tasks.sh reject a reused ID and a wrapped field

- **Stream:** N
- **Depends on:** T17
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/tasks.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Apply design decision 14 in `scripts/tasks.sh`, as the T17 cases say. Build
commits the file as executable (mode 100755).

### T19: Test the ROUTE-5.7 cases for a reused ID and a wrapped field

- **Stream:** N
- **Depends on:** T17, T18
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/tasks_test.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Add the T17 cases to `scripts/tests/tasks_test.sh` and run it. Build commits
the file as executable, as `route_test.sh` is.

### T20: Fix steps 7 and 9 of /build

- **Stream:** O
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `.claude/skills/build/SKILL.md`
- **Covers:** none
- **Status:** done

Apply the `/build` part of design decision 14: in step 7, a path of the task
in the change's worktree is a failed attempt that goes through "Retry,
escalation and deferral", never fixed by Build, so it cannot be returned
forever; in step 9, a task that ran in the change's worktree has its kept
paths staged by path (`git add -A -- <paths>`) with `tasks.md`, and the
cached check also fails on a kept path missing from the index.

### T21: Review the Review fixes

- **Stream:** P
- **Depends on:** T16, T17, T18, T19, T20
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-5.7
- **Status:** done

Check T16 to T20 against design decision 14 and each other; check every
`tasks.md` under `docs/changes/` that is not merged still passes
`tasks.sh`; run `scripts/tests/tasks_test.sh`, `scripts/tests/skills_test.sh`
and `scripts/trace.sh`.

### T22: Add unbalanced backticks and an unindented continuation to ROUTE-5.7

- **Stream:** Q
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`, `docs/changes/135-parallel-build/specs/task-routing/delta.md`
- **Covers:** ROUTE-5.7
- **Status:** done

In ROUTE-5.7, in the living spec and the delta alike, add to the invalid
input an Owns line with an odd number of backticks, and a line right after
a field line that is not blank, another field line or a heading (design
decision 15). The indented-line clause of decision 14 becomes part of this
broader rule. Change nothing else.

### T23: Design the ROUTE-5.7 cases for decision 15

- **Stream:** Q
- **Depends on:** T22
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/135-parallel-build/test-design.md`
- **Covers:** ROUTE-5.7
- **Status:** done

Add ROUTE-5.7 cases for an Owns line with an odd number of backticks and
for an unindented text line right after a field line, each exiting 2 with
the task named; keep s, t, u and v valid under the broader rule, and update
the ambiguity entry.

### T24: Make tasks.sh apply decision 15

- **Stream:** R
- **Depends on:** T23
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/tasks.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Apply design decision 15 in `scripts/tasks.sh`, as the T23 cases say.

### T25: Test the ROUTE-5.7 cases for decision 15

- **Stream:** R
- **Depends on:** T23, T24
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/tasks_test.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Add the T23 cases to `scripts/tests/tasks_test.sh` and run it.

### T26: Apply decision 15 in /build

- **Stream:** S
- **Depends on:** none
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `.claude/skills/build/SKILL.md`
- **Covers:** none
- **Status:** done

Apply the `/build` part of design decision 15: the empty patch, the
non-interactive allowlist, the stream worktree path and a stale one, and a
change branch that lacks the scripts.

### T27: Review the third-round fixes

- **Stream:** T
- **Depends on:** T22, T23, T24, T25, T26
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-5.7
- **Status:** done

Check T22 to T26 against design decision 15 and each other; check every
`tasks.md` under `docs/changes/` still passes `tasks.sh` as before; run
`scripts/tests/tasks_test.sh`, `scripts/tests/skills_test.sh` and
`scripts/trace.sh`.

### T28: Add the format checks of decision 16 to ROUTE-5.7

- **Stream:** U
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`, `docs/changes/135-parallel-build/specs/task-routing/delta.md`
- **Covers:** ROUTE-5.7
- **Status:** done

In ROUTE-5.7, in the living spec and the delta alike, add to the invalid
input: a Stream that is not one capital letter, a task with no Depends on or
no Owns line, and a `### T<digits>` heading without its colon; and say that
lines inside a fenced code block are not read (design decision 16).

### T29: Design the ROUTE-5.7 cases for decision 16

- **Stream:** U
- **Depends on:** T28
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/135-parallel-build/test-design.md`
- **Covers:** ROUTE-5.7
- **Status:** done

Add ROUTE-5.7 cases for each check of decision 16, with exact messages, and
a valid case where a fenced block in a description holds an example task.

### T30: Make tasks.sh apply decision 16

- **Stream:** V
- **Depends on:** T29
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/tasks.sh`, `docs/changes/README.md`
- **Covers:** ROUTE-5.7
- **Status:** done

Apply design decision 16 in `scripts/tasks.sh`, as the T29 cases say, and
state the rules in the field table of `docs/changes/README.md`.

### T31: Test the ROUTE-5.7 cases for decision 16

- **Stream:** V
- **Depends on:** T29, T30
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/tasks_test.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Add the T29 cases to `scripts/tests/tasks_test.sh` and run it.

### T32: Review the fourth-round fixes

- **Stream:** W
- **Depends on:** T28, T29, T30, T31
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-5.7
- **Status:** todo

Check T28 to T31 against design decision 16 and each other, and the
`tasks.sh` format rules as a whole for any other input it would misread;
check every `tasks.md` under `docs/changes/` still passes as before; run
`scripts/tests/tasks_test.sh` and `scripts/trace.sh`.
