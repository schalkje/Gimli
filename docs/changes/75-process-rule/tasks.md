# Tasks: Agents stop only the processes they started

Part of the [change folder for #75](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T5 | The spec scenario, its cases, and Build's check |
| B | T3, T4 | The rule in the architecture and the agents |
| C | T6 | Review and the manual check |

### T1: Add ROUTE-3.4 to the task routing spec

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** docs/specs/task-routing/spec.md
- **Covers:** ROUTE-3.4
- **Status:** done

Apply [the delta](specs/task-routing/delta.md) to the living spec: scenario
ROUTE-3.4 after ROUTE-3.3, with its Verified by line.

### T2: Test design for ROUTE-3.4

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** low
- **Owns:** docs/changes/75-process-rule/test-design.md
- **Covers:** ROUTE-3.4
- **Status:** done

Write `test-design.md` with the cases for ROUTE-3.4 that the manual check in
T6 runs: a process still running, one already stopped, a report without the
line, and a PID whose image no longer matches. No automated test: the check
is in a skill's procedure, so the cases are manual and the scenario keeps
its `not yet` Verified by line.

### T3: State the process rule in agents.md

- **Stream:** B
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** docs/architecture/agents.md
- **Covers:** none
- **Status:** done

Add a section "Processes" with the rule in Decisions 2 and 3 of
[design.md](design.md), and the process check (Decision 4) as a step of "How
Build uses an agent", after the Owns check.

### T4: Point the four Bash agents to the rule

- **Stream:** B
- **Depends on:** T3
- **Kind:** implement
- **Complexity:** low
- **Owns:** .claude/agents/gimli-implement.md, .claude/agents/gimli-test-unit.md, .claude/agents/gimli-test-e2e.md, .claude/agents/gimli-review.md
- **Covers:** none
- **Status:** done

Add one Rules line to each, the same in all four, pointing to the
"Processes" section of `docs/architecture/agents.md`, and add the
`Processes started:` line to each Report section.

### T5: The process check and rule in the Build and Test skills

- **Stream:** A
- **Depends on:** T2, T3
- **Kind:** implement
- **Complexity:** medium
- **Owns:** .claude/skills/build/SKILL.md, .claude/skills/test/SKILL.md
- **Covers:** ROUTE-3.4
- **Status:** todo

In Build's "Delegating a task of a change folder", add the process check of
Decision 4 after the Owns check in step 5, and a line stating the rule for
processes Build starts itself. In Test's step 3, add the rule for processes
Test starts itself, next to the existing rule for processes it did not start.

### T6: Review against the criteria and run the manual check

- **Stream:** C
- **Depends on:** T1, T2, T3, T4, T5
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** ROUTE-3.4
- **Status:** todo

Check the diff against AC1 to AC4 of #75 and [design.md](design.md), and run
`scripts/trace.sh`. On Windows, run the cases of `test-design.md`: start a
background server with `npx`, run Build's PID check and show it running,
stop it by its process tree, run the check again and show it gone, and show
that `node` processes the review did not start were not affected. Report the
commands and output, and your own `Processes started:` line.
