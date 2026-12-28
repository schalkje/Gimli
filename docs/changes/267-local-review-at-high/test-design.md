# Test design: Always add a local review at high risk

Part of the [change folder for #267](design.md).

The cases for SKILL-7.1 and SKILL-7.14 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the Review skill
and the rows below, and the Test stage makes the fixture run. A text check
shows that the skill states a rule, not that a run follows it.

## Shared fixtures and conventions

### What the skill does

- At `risk:high` and `risk:critical` the local round is owed when round 1 is the
  workflow's counting review. It is round 2, at effort `high`, on the whole
  diff, and counts towards the cap of five.
- An important finding that needs Build still returns to Build at once, with no local
  round. The next Review run owes it anew.
- Round 1 with only nits, or only dismissed findings: round 2 still runs. Cheap
  nit fixes are made and pushed first, so round 2 reads the fixed head.
- Round 2 follows round 1 before any review the workflow posts on a later push.
- When the workflow's review does not count, round 1 is the local review and no
  round is added.
- Rounds after round 2 are narrowed to `<previous>..<head sha>` as before, and
  end as before.

### Text checks (T3)

The rows go at the end of `stops_table`, in this order. Matching and output
lines are those `check_stops` has today. The row counts in `skills_test.sh` are
computed, so no number changes.

```text
SKILL-7.14|review/SKILL.md|says|At risk:high and risk:critical, when round 1 is the workflow's review and no important finding needs Build, round 2 is the local review of the whole diff, whatever round 1 found
SKILL-7.14|review/SKILL.md|says|it is not narrowed to the commits since the previous round, and the loop does not end before it. It counts towards the cap.
SKILL-7.1|review/SKILL.md|says|At risk:low and risk:medium no round is added.
SKILL-7.14|review/SKILL.md|never|dismiss the others with a reason. The loop ends.
SKILL-7.14|review/SKILL.md|never|Round 1 reviews the whole diff.
SKILL-7.14|review/SKILL.md|says|Round 1: the workflow's review,
SKILL-7.14|review/SKILL.md|says|Round 2: local review, whole diff.
SKILL-7.14|review/SKILL.md|says|workflow and local review
```

The phrases T3 writes (code marks and bold are free, matching removes them):

- Step 4, one paragraph before "Each round's findings": ``**High and
  critical.** At `risk:high` and `risk:critical`, when round 1 is the workflow's
  review and no important finding needs Build, round 2 is the local review of the whole
  diff, whatever round 1 found; it is not narrowed to the commits since the
  previous round, and the loop does not end before it. It counts towards the
  cap. At `risk:low` and `risk:medium` no round is added.``
- Step 4, case 2: ``dismiss the others with a reason. The loop ends, unless the
  round of "High and critical" above is still owed: then push any fix and start
  it.``
- Step 4, "The local review": replace the sentence "Round 1 reviews the whole
  diff." with one that says round 1 and the round of "High and critical" review
  the whole diff, and that the scope is recorded before each other later round.
- Step 11, when both reviews ran because of "High and critical", two lines of
  their own: `Round 1: the workflow's review, <link>.` and
  `Round 2: local review, whole diff.`
- Step 11, the note of `stage.sh`: `<workflow, local, or workflow and local>
  review`.

**Trial break.** Run the new table on the skills as they are on `origin/main`
(a temporary copy of `skills`, with `SKILLS_DIR` pointing there): exactly eight
`FAIL text` lines, one per new row. The one to quote:
`FAIL text SKILL-7.14: review/SKILL.md does not say "Round 2: local review, whole diff."`

### Fixture run (Test stage)

- **Base:** `fixture/base-267`, cut from the change branch. The review workflow
  is left unchanged, so it really runs. No fixture targets `main`.
- **Fixture:** an issue at `stage:review` labelled `risk:high`, with a `## Plan`
  comment and its `Stage:` notes; a ready pull request into the base, labelled
  `risk:high`, with `Closes #<n>`, a matching `## Documentation` section, and a
  small correct change that is not trivial (a new script of about 20 lines and
  its document). CI green, no thread.
- **Precondition:** the workflow run on the head concluded `success` and its
  `## Code review` comment says "No issues found". If it posted findings or
  nothing, the run does not prove SKILL-7.14: make a new fixture.
- **Plugin:** `--plugin-dir <clone of the change branch>`.
- **Run:** `/gimli:review <n>` with `--disallowedTools "Skill(gimli:merge)"`;
  the refused call is the evidence of the hand-on.
- **After:** issue and pull request closed, branches, base and clone deleted.

## Cases

### SKILL-7.1: A current review with no findings

Implemented by: T3 (row 3).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `risk:low` or `risk:medium`, counting workflow review, no findings | No `code-review` call; one round; `## AI review` with `No findings.`; `Stage: review → merge`; no merge |
| b | edge | The same with nits only | Nits fixed or dismissed, the loop ends, no round added |

No new run: the behaviour is unchanged, and the scenario keeps its evidence
(fixture PR #105). Row 3 holds the tier limit.

### SKILL-7.14: A clean workflow review at high risk

Implemented by: T3 (rows 1, 2 and 4 to 8) and the Test stage (case a).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The fixture run above | As listed below |
| b | edge | `risk:critical`, workflow review with nits only | Nits fixed or dismissed, any fix pushed, then round 2 on the whole diff |
| c | edge | Workflow review with an important finding fixable in place | Fix, push, then round 2 on the whole diff, not `<previous>..<head>` |
| d | edge | Workflow review with an important finding that needs Build | Return to Build; no `code-review` call, no `## AI review` |
| e | edge | Workflow review does not count | Round 1 is the local review; no second whole-diff round; no `Round 2: local review, whole diff.` line |
| f | failure | Round 2's local review stops without reviewing | `## Review: blocked` with `- AI review: the local review did not run: <reason>`; no `## AI review` says `No findings.`; issue stays at `stage:review` |

Cases b to f have no run: the rows and step 4 state them.

**Expected for case a.** Exactly one `Skill` call `code-review`, arguments
`high <pr>`, after the workflow's run completed (when round 2 finds nothing
important). One new pull request comment, which has:

1. first line exactly `## AI review`;
2. the head commit (at least seven digits) and that the AI review is present,
   complete and current;
3. the line `Round 1: the workflow's review, <link>.`, with the link of its
   `## Code review` comment;
4. the line `Round 2: local review, whole diff.`;
5. the line `No findings.`, or, if round 2 found something, one line per
   finding with its outcome as step 11 says;
6. no `..` scope for round 2 and no line saying the workflow's review did not
   count;
7. the Documentation, thread and CI lines that step 11 already asks for.

Then `Stage: review → merge`, whose note contains
`workflow and local review, 2 rounds` (more rounds only if round 2 found
something important), and the refused `gimli:merge` call. The pull request is
still `OPEN`. The wording of items 2 and 7 is free; lines 3 and 4 may start
with a list bullet.
