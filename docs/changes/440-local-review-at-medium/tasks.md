# Tasks: Always add a local review at medium risk

Part of the [change folder for #440](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T5 | The cases, the skill, the script and their tests, the final review |
| B | T2 | The spec |
| C | T4 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/440-local-review-at-medium/test-design.md`
- **Covers:** SKILL-7.1, SKILL-7.3, SKILL-7.17, SKILL-8.18
- **Status:** done

Start from `docs/changes/267-local-review-at-high/test-design.md`, which decided the
same for high. Write the exact rows for `scripts/tests/fixtures/text/`: the new file
`SKILL-7.17.txt`, and which rows of `SKILL-7.1.txt` and `SKILL-7.14.txt` change to
what, with the exact sentences the skill gets. Write the cases for
`scripts/tests/merge-check_test.sh`, in its own style: `risk:medium` without the line
of a local review of the whole diff is not met and says
`- AI review: no local review of the whole diff, which risk:medium needs`; with it,
met; `risk:low` without it, met; medium on the issue alone counts too. Name the
existing cases whose expectation changes, such as "b: risk:medium on both", and the
one for `scripts/tests/merge_fixture_test.sh`: the fixture's `## AI review` has the
line at medium too.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.1, SKILL-7.3, SKILL-7.17
- **Status:** done

Apply the delta to the stage skills spec. Keep the `Verified by` paragraphs of
SKILL-7.1 and SKILL-7.3 as they are. SKILL-7.17 goes after SKILL-7.16.

### T3: Change the Review skill and Merge's check

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/review/SKILL.md`, `scripts/merge-check.sh`, `scripts/tests/merge-check_test.sh`, `scripts/tests/merge_fixture.sh`, `scripts/tests/merge_fixture_test.sh`, `scripts/tests/fixtures/text/SKILL-7.1.txt`, `scripts/tests/fixtures/text/SKILL-7.14.txt`, `scripts/tests/fixtures/text/SKILL-7.17.txt`
- **Covers:** SKILL-7.1, SKILL-7.3, SKILL-7.17, SKILL-8.18
- **Status:** done

In step 4 of the Review skill the paragraph "High and critical" becomes "Medium and
above" and names `risk:medium`, `risk:high` and `risk:critical`; at `risk:low` no
round is added. Every other place that refers to it by name follows, and in step 11
the lines per round are for medium and above. `SKILL.md` stays below 500 lines. In
`merge-check.sh` the local review is asked for at medium too. `merge_fixture.sh`
writes the line at medium too. Write the tests of `test-design.md`.

### T4: Update the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/lifecycle.md`, `docs/ai-review.md`, `scripts/README.md`
- **Covers:** none
- **Status:** done

Say in each place that names the local review at `risk:high` and `risk:critical`
that it holds at `risk:medium` too, with a link to
`specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk`
beside the one to SKILL-7.14. In the lifecycle that is section 8, Review: the tier
table row of `risk:medium`, the activity, the exit criteria and the paragraph on
`/gimli:review` ("at `risk:high` and `risk:critical` always the local review too").
In `docs/ai-review.md`, section "When the workflow's review does not count", add the
reason: in Shifu the workflow's review of 2,866 added lines took 49 seconds and found
nothing, and the local review of the same commit found two important problems. In
`scripts/README.md`, the row AI review of `merge-check.sh`, and the example only if it
becomes wrong.

### T5: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** SKILL-7.1, SKILL-7.3, SKILL-7.14, SKILL-7.17, SKILL-8.18
- **Status:** done

Read the whole diff against the issue's criteria, the delta and `design.md`. Search
`skills/`, `docs/` and `scripts/` for a place that still says only high and critical
need the local review, or that a medium change can finish on the workflow's review.
