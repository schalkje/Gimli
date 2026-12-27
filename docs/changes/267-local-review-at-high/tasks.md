# Tasks: Always add a local review at high risk

Part of the [change folder for #267](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3 | The cases, the skill and its text checks |
| B | T2 | The spec |
| C | T4 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/267-local-review-at-high/test-design.md`
- **Covers:** SKILL-7.1, SKILL-7.14
- **Status:** done

Write the text checks as exact rows for `stops_table` in
`scripts/tests/skills_test.sh`, and the fixture run of the Test stage at
`risk:high` whose workflow review finds nothing, with the exact lines its
`## AI review` comment must have.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.1, SKILL-7.14
- **Status:** done

Apply the delta to the stage skills spec. Keep the evidence of SKILL-7.1.

### T3: Change the Review skill

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/review/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-7.1, SKILL-7.14
- **Status:** todo

In step 4 add a paragraph "High and critical": at `risk:high` and
`risk:critical`, when round 1 is the workflow's review, the next round is the
local review of the whole diff, whatever round 1 found; it is not narrowed to the
commits since the previous round, and the loop does not end before it. It counts
towards the cap. Let case 2 and the sentence on the scope of later rounds refer to
it, so the rule stands in one place. In step 11, the comment names both reviews
and the scope of the local one. Low and medium stay as they are. Add the rows of
`test-design.md` to `stops_table`.

### T4: Update the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `docs/ai-review.md`
- **Covers:** none
- **Status:** done

In the lifecycle, Review: the tier table rows of `risk:high` and `risk:critical`
and the activity say that the workflow's review is followed by a local review of
the whole diff, also when it found nothing. In `docs/ai-review.md`, section "When
the workflow's review does not count", say the same, with the reason: on #226 the
workflow found nothing in 2,470 added lines, and the local review of the same
commit found seven important problems.
