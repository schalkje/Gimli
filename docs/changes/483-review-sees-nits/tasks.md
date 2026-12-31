# Tasks: Review sees the nits of the local review

Part of the [change folder for #483](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T5 | The cases, the skill and its text checks, the final review |
| B | T2 | The spec |
| C | T4 | The document |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/483-review-sees-nits/test-design.md`
- **Covers:** SKILL-7.20
- **Status:** todo

Write the exact sentence that step 4 of the Review skill gets, and the exact rows of
the new file `scripts/tests/fixtures/text/SKILL-7.20.txt`: the call has
`--include-nits --max-findings all`, and the old form of the call and of its example is gone. Design the
fixture run of the Test stage, made with `scripts/tests/skill_trial.sh` or as in
`docs/changes/440-local-review-at-medium/test-design.md`: a pull request whose only
flaw is one planted nit in a line it adds, at `risk:low` without a counting workflow
review, so that round 1 is the local review. Say what the nit is, so that a review
at effort `medium` finds it and does not judge it important, and what the run must
show: the arguments of the `code-review` call, the line of the nit in `## AI review`,
no `No findings.`, and one round.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.20
- **Status:** done

Apply the delta to the stage skills spec. SKILL-7.20 goes after SKILL-7.19.

### T3: Ask for the nits in the Review skill

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `skills/review/SKILL.md`, `scripts/tests/fixtures/text/SKILL-7.20.txt`
- **Covers:** SKILL-7.20
- **Status:** todo

In step 4, "The local review", make the change of decision 1 of `design.md` in the
words of `test-design.md`, and write the text rows. `SKILL.md` has 499 lines and must
stay below 500, so the paragraph keeps its number of lines; rewrap no other paragraph.
Run `sh scripts/tests/skills_test.sh`.

### T4: Update the document on the AI review

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/ai-review.md`
- **Covers:** none
- **Status:** done

In "Behaviour worth knowing", the bullet "Local review", add that `/gimli:review`
calls it with `--include-nits --max-findings all`, needs Claude Code 2.1.339 or later for that, and why: `code-review` leaves nits out on newer models
unless it is asked for them, and a limit on findings could cut an important one. Findings on code from before the change stay
out. Link to
`specs/stage-skills/spec.md#scenario-skill-720-the-local-review-finds-only-a-nit`.

### T5: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4
- **Kind:** review
- **Complexity:** low
- **Owns:** none
- **Covers:** SKILL-7.20
- **Status:** todo

Read the whole diff against the criteria of the issue, the delta and `design.md`.
Search `skills/` and `docs/` for another place that says how `/gimli:review` calls the
local review.
