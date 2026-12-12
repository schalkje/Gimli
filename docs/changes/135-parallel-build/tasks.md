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
