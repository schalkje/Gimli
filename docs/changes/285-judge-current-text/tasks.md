# Tasks: Judge an edited record by its current text

Part of the [change folder for #285](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T5 | The cases, the skills, their text checks and the final review |
| B | T2 | The spec |
| C | T4 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/285-judge-current-text/test-design.md`
- **Covers:** SKILL-8.16, SKILL-14.8
- **Status:** done

Write the text checks as exact rows for `stops_table`, `says` for the rule and
`never` for each old wording in Merge and Build, and the fixture runs of the Test
stage with the exact comments, edits and expected result: a `## Merge: waiting`
that quotes a settled objection and was edited; one from which an objection was
removed; one with a person's objection added beside such a quote; and for Build a
request written by hand in the first version of a record that was edited later.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-8.16, SKILL-14.8
- **Status:** done

Apply the delta to the stage skills spec.

### T3: State the rule once

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/preamble.md`, `skills/merge/SKILL.md`, `skills/build/SKILL.md`, `skills/review/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-8.16, SKILL-14.8
- **Status:** todo

Add section 10, "An edited record", to the preamble with the rule of the design.
In Merge step 5, replace the paragraph on `record` by a reference to it, and in
Build step 2 the sentences on `"kind":"record"`; look for a third wording in
Review. Then go through the three findings of the issue and the earlier ones on
the same text (#266), and name for each the words that answer it, as section 8
of the preamble asks. Add the rows of `test-design.md` to `stops_table`.

### T4: Update the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `scripts/README.md`
- **Covers:** none
- **Status:** done

In the lifecycle, "Open objection": an edited skill's comment is judged by the
text it has now. In `scripts/README.md`, section `comments.sh`: what the
`original` line of `show` is for.

### T5: Final review

- **Stream:** A
- **Depends on:** T2, T3, T4
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec, the design and the three findings of the
issue: that no reading of the rule lets a person's open objection through.
