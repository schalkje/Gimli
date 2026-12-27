# Tasks: Say when CI runs a listed test command in another form

Part of the [change folder for #291](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3 | The cases, the skills and their text checks |
| B | T2 | The spec |
| C | T4 | The installing guide |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/291-same-command-in-ci/test-design.md`
- **Covers:** SKILL-3.15, SKILL-3.16
- **Status:** todo

Write the text checks as exact rows for `stops_table` in
`scripts/tests/skills_test.sh`, for the preamble and the Test skill, and the two
fixture runs of the Test stage, each with its `CLAUDE.md`, its workflow file and
the exact lines the `## Test` comment must and must not have. The form of the note
is in the delta.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-3.15, SKILL-3.16
- **Status:** todo

Apply the delta to the stage skills spec.

### T3: Let Test write the note

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-3.15, SKILL-3.16
- **Status:** todo

In section 7 of the preamble, after "What follows", add a paragraph "The same
tests in another form": when a command lacks sign (a) only because a CI step runs
it in another folder, with other arguments or in another wording, Test notes it,
in the form of the delta. Say what gives no note: a step that runs another suite
or another script, and a command that lacks the sign for another reason, such as
a hidden exit status. In the Test skill, add the line to the `## Test` comment of
step 7 and to the report of step 9, and say that it blocks nothing. Add the rows
of `test-design.md` to `stops_table`.

### T4: Update the installing guide

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/installing.md`
- **Covers:** none
- **Status:** todo

Where the guide describes `## Testing`, say: write each command exactly as the CI
step runs it, from the root of the repository, because Test skips a command only
when CI runs the same one; otherwise the same tests run twice, and the `## Test`
comment has a note about it.
