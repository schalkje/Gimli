# Tasks: Close the stream worktree and Owns gaps left by #136

Part of the [change folder for #165](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2 | The spec change and its test design |
| B | T3 | `tasks.sh` |
| C | T4 | `tasks_test.sh` |
| D | T5 | The `/build` skill |
| E | T6 | Docs |
| F | T7 | Review of the whole change |
| G | T8 | The Verified by lines, from Review |

### T1: Apply the task routing delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`
- **Covers:** ROUTE-3.2, ROUTE-6.6
- **Status:** done

Replace ROUTE-3.2 with the delta's MODIFIED text, keeping its ID and its
Verified by links, and add `not yet: verified by a fixture run in the Test
stage of #165.` to them. Add ROUTE-6.6 after ROUTE-6.5 with its `not yet`
Verified by line.

### T2: Design the cases

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/165-stream-worktree-gaps/test-design.md`
- **Covers:** ROUTE-3.2, ROUTE-5.7, ROUTE-6.6
- **Status:** done

Write the cases. For ROUTE-5.7, the changed case z of `tasks_test.sh`: an
Owns line with no value exits 2, prints nothing on standard output and names
the task; and one with only spaces after the colon. For ROUTE-3.2 and
ROUTE-6.6, the fixture runs of `/build`, reusing the conventions of
`135-parallel-build/test-design.md` ("Fixture runs"): a ref moved between
Build's step 5 check and its commit (AC2), a stream worktree's agent
switching to a new branch (AC3), and a worktree on a branch already at the
`--b` path beside a detached leftover at `--c` (AC4). Say how the harness
hits the AC2 window and what is captured, and name the trial break.

### T3: Reject an empty Owns value

- **Stream:** B
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/tasks.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Make an empty Owns value exit 2 with
`T<n> has an empty Owns; write none or paths in backticks`, as design
decision 1 says. Keep POSIX shell and awk, bash 3.2 safe.

### T4: Test an empty Owns value

- **Stream:** C
- **Depends on:** T2
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/tasks_test.sh`
- **Covers:** ROUTE-5.7
- **Status:** done

Change case z to expect exit 2, nothing on standard output and the task
named, and add the cases of `test-design.md` for ROUTE-5.7, in the existing
pattern of the file.

### T5: Tighten the ref record and the stream paths in /build

- **Stream:** D
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/build/SKILL.md`
- **Covers:** ROUTE-3.2, ROUTE-6.3, ROUTE-6.6
- **Status:** done

Change step 1, step 4, step 5, step 9, "Retry, escalation and deferral" and
"Stopping" as design decisions 2 to 5 say: the record changes only by
Build's own actions, a check right before and right after each of Build's
commits, a stream worktree on a branch stops Build naming its path, and only
a detached worktree at a stream path is removed. A change folder with one
stream must read as the same procedure as before.

### T6: Docs

- **Stream:** E
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/architecture/agents.md`
- **Covers:** none
- **Status:** done

In "How Build uses an agent", item 4, add that a stream worktree no longer
detached also stops Build, and that a stream path held by another worktree
is left alone, as "Where it lands" in `design.md` says.

### T7: Review the change

- **Stream:** F
- **Depends on:** T3, T4, T5, T6
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-3.2, ROUTE-5.7, ROUTE-6.6
- **Status:** done

Check the diff against `design.md`, the delta and the architecture
principles, and that the Build skill, the spec and `agents.md` say the same
thing. Run `scripts/trace.sh` and report its result.

### T8: Verified by lines for ROUTE-3.2 and ROUTE-6.6

- **Stream:** G
- **Depends on:** T7
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`
- **Covers:** ROUTE-3.2, ROUTE-6.6
- **Status:** done

Review returned the change: the Verified by lines of ROUTE-3.2 and ROUTE-6.6
still say `not yet` although the fixture runs in the Test stage verified
them. Replace them with the fixture links, keeping ROUTE-3.2's earlier
evidence and its parent-of-commit clause `not yet`, as test design case g
says.
