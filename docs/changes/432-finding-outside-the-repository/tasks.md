# Tasks: Accept a finding that only another repository can fix

Part of the [change folder for #432](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T5 | The cases, the skills and their text checks, the final review |
| B | T2 | The spec |
| C | T4 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/432-finding-outside-the-repository/test-design.md`
- **Covers:** SKILL-7.3, SKILL-7.18, SKILL-7.19
- **Status:** done

Write the exact text rows for `scripts/tests/fixtures/text/SKILL-7.18.txt` and
`SKILL-7.19.txt`, with the sentences the skill gets, and the two fixture runs of the
Test stage, interactive and not, with the lines their comments must have. The fixture
is a pull request whose review finds an important problem in a file that a line at its
top says another repository writes.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.3, SKILL-7.18, SKILL-7.19
- **Status:** done

Apply the delta. Keep the `Verified by` paragraph of SKILL-7.3.

### T3: Change the Review and Merge skills

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/review/SKILL.md`, `skills/review/outside.md`, `skills/merge/SKILL.md`, `scripts/tests/fixtures/text/SKILL-7.18.txt`, `scripts/tests/fixtures/text/SKILL-7.19.txt`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-7.3, SKILL-7.18, SKILL-7.19
- **Status:** done

Write `outside.md` from the decisions of `design.md`, in the order the skill does
them. In `SKILL.md` step 4 a finding of that kind is handled by it before the four
cases; steps 0, 6, 10 and 11 name the new outcome, note line and blocked line where
the action is taken. `SKILL.md` stays below 500 lines: shorten other text without a
change of meaning where needed. In the Merge skill, step 6 names accepted findings in
its question.

### T4: Update the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `docs/ai-review.md`
- **Covers:** none
- **Status:** done

In the lifecycle, Review: the activity and the exit criteria name the accepted finding,
who accepts it and what a run without a person does. In `docs/ai-review.md`, a short
section on a finding in a file that Gimli's setup writes: what happens, and why a hand
edit does not help.

### T5: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** SKILL-7.3, SKILL-7.18, SKILL-7.19
- **Status:** todo

Read the whole diff against the issue's criteria, the delta and `design.md`. Look for
a way to accept a finding without the owner, or one that is not outside, and for places
that still name only the three outcomes.
