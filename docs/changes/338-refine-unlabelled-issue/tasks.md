# Tasks: let Refine start an open issue without a stage label

Part of the [change folder for #338](design.md). Statuses are `todo`, `done`
and `deferred`; Build updates a task's status in the same commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T4 | the cases, the skill and the final review |
| B | T3 | the spec and the lifecycle |

### T1: Test design

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/338-refine-unlabelled-issue/test-design.md`
- **Covers:** SKILL-2.4, SKILL-2.5
- **Status:** done

The text checks as rows for `stops_table` in `scripts/tests/skills_test.sh`, with the wording they look for, and the fixture runs of the Test stage: an issue without a label, a parent issue by each sign, an issue at another stage and a closed one.

### T2: The skill and its text checks

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/refine/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-2.4, SKILL-2.5
- **Status:** todo

Writes the exception into step 0 of Refine and adds the rows.

### T3: The spec and the lifecycle

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`, `docs/lifecycle.md`
- **Covers:** SKILL-2.4, SKILL-2.5
- **Status:** done

Applies the delta. In section Idea of the lifecycle, says that an older issue without the label gets it when `/gimli:refine` starts on it.

### T4: Final review

- **Stream:** A
- **Depends on:** T2, T3
- **Kind:** review
- **Complexity:** low
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec and the design: that no parent issue, closed issue or issue at another stage is moved.
