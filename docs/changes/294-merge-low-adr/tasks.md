# Tasks: Merge asks the owner about a low-risk pull request with an ADR

Part of the [change folder for #294](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4 | The cases, the skills and their text checks |
| B | T2 | The spec |
| C | T5 | The documents |
| D | T6 | Review of the whole |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/294-merge-low-adr/test-design.md`
- **Covers:** SKILL-8.4, SKILL-8.5
- **Status:** todo

Write the text checks as exact rows for `stops_table`, `says` and `never`, for
the Merge and Assess skills, and the fixture runs of the Test stage: at
`risk:low` with an ADR, interactive with yes and with no, and in `claude -p`.
Give the exact expected comment lines, stage and merge state of each.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-8.4, SKILL-8.5
- **Status:** todo

Apply the delta, and list SKILL-8.2 under Retired scenario IDs. Keep the
existing evidence in the `Verified by` lines and say what is not yet shown at
`risk:low`.

### T3: Change the Merge and Assess skills

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/merge/SKILL.md`, `skills/assess/SKILL.md`
- **Covers:** SKILL-8.4, SKILL-8.5
- **Status:** todo

In Merge, send `risk:low` with an ADR to step 6 in the table of step 3, remove
its paragraph, and state the one rule in the description, the introduction, the
allowed writes and the first line of step 6. In Assess, drop the exception in
the last paragraph.

### T4: Add the text checks

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-8.4, SKILL-8.5
- **Status:** todo

Add the rows of `test-design.md` to `stops_table`, and show with its trial break
that a row can fail.

### T5: Update the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/lifecycle.md`, `CLAUDE.md`, `templates/CLAUDE.gimli.md`, `README.md`, `docs/installing.md`
- **Covers:** none
- **Status:** done

State the one rule in the Review tier table, "Human approval" and Merge of the
lifecycle, and in the shared block, with the same text in `CLAUDE.md` and the
template. Name the exception for an ADR in the README and the installing guide.

### T6: Review the whole

- **Stream:** D
- **Depends on:** T2, T3, T4, T5
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check that the spec, the lifecycle, both skills, `CLAUDE.md` and the template
state the same rule, that no current text says such a pull request is merged by
hand, and that no path merges a pull request with an ADR without step 6.
