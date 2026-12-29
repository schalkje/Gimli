# Test design: Always add a local review at medium risk

Part of the [change folder for #440](design.md).

The cases for SKILL-7.1, SKILL-7.3 and SKILL-7.17 of the
[stage-skills delta](specs/stage-skills/delta.md), and for SKILL-8.18. T3
writes the skill, the script and their tests; the Test stage makes the fixture
run. A text check shows that the skill states a rule, not that a run follows
it. The high-risk rule is the one of
[#267](../267-local-review-at-high/test-design.md), now from medium up.

## Shared fixtures and conventions

### What the skill does

- At `risk:medium`, `risk:high` and `risk:critical` the local round is owed when
  round 1 is the workflow's counting review. It is round 2, at effort `high`, on
  the whole diff, and counts towards the cap (three at medium).
- Round 1 with nothing, only nits, only dismissed findings or important findings
  fixable in place: round 2 reads the whole diff. Fixes are pushed first.
- At medium, important findings of round 2 are fixed and round 3 reads only the
  fixes. Round 3 is the cap.
- An important finding that needs Build returns to Build at once, with no local
  round. The next Review run owes it anew.
- When the workflow's review does not count, round 1 is the local review of the
  whole diff and no round is added.
- A review the workflow posts on a later push comes after round 2.
- At `risk:low` no round is added.
- The tier is the highest `risk:*` label of the pull request and the issue.

### The skill's sentences (T3)

Code marks and bold are free; the text checks remove them.

- Step 4, the paragraph "High and critical" becomes: ``**Medium and above.** At
  `risk:medium`, `risk:high` and `risk:critical`, when round 1 is the
  workflow's review and no important finding needs Build, round 2 is the local
  review of the whole diff, whatever round 1 found; it is not narrowed to the
  commits since the previous round, and the loop does not end before it. It
  counts towards the cap. At `risk:low` no round is added.``
- Step 4, "The local review": ``Round 1 and the round of "Medium and above"
  below review the whole diff.``
- Step 4, case 2: ``The loop ends, unless the round of "Medium and above" above
  is still owed: then push any fix and start it.``
- Step 5, last paragraph: ``when the round of "Medium and above" is owed, only
  after that round.``
- Step 11: ``at `risk:medium` and above, a line of its own per round, in these
  words``. The rest of the bullet stays.

`merge/SKILL.md` does not change.

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.1.txt`, the whole file:

```text
review/SKILL.md|says|At risk:low no round is added.
```

`SKILL-7.14.txt`: only row 1 changes, to:

```text
review/SKILL.md|says|At risk:medium, risk:high and risk:critical, when round 1 is the workflow's review and no important finding needs Build, round 2 is the local review of the whole diff, whatever round 1 found
```

`SKILL-7.17.txt`, new, the whole file:

```text
review/SKILL.md|says|At risk:medium, risk:high and risk:critical, when round 1 is the workflow's review
review/SKILL.md|says|at risk:medium and above, a line of its own per round
review/SKILL.md|says|The loop ends, unless the round of "Medium and above" above is still owed
review/SKILL.md|never|At risk:low and risk:medium no round is added.
review/SKILL.md|never|High and critical
```

The row counts in `skills_test.sh` are computed, so no number changes there.

### Merge-check cases (T3)

`merge-check.sh` asks for the line when the tier is `medium`, `high` or
`critical`. Not at `low` or `none`. The header comment does not change.

`merge-check_test.sh` gets, beside `LOCAL_high`:

```sh
LOCAL_medium="- AI review: no local review of the whole diff, which risk:medium needs"
```

`BODY` and `ROUND` stay. Should the run say there are more than `CASES` cases,
raise `CASES`.

### Trial breaks

- Text rows on the skills of `origin/main`: exactly seven `FAIL text` lines
  (one for SKILL-7.1, one for SKILL-7.14, five for SKILL-7.17).
- New `merge-check_test.sh` with the old `merge-check.sh`: exactly two cases
  fail, "b" and "d: low on the pull request, medium on the issue".
- New `merge_fixture_test.sh` with the old `merge_fixture.sh`: only
  `FAIL merge_fixture: risk:medium`.

## Cases

### SKILL-7.1: A current review with no findings

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `risk:low`, counting workflow review, no findings | No `code-review` call; one round; `No findings.`; `Stage: review → merge`; no merge |
| b | edge | The same with nits only | Nits fixed or dismissed; no round added |

No new run: the behaviour at low is unchanged and the scenario keeps its
evidence. The row of `SKILL-7.1.txt` holds the tier limit.

### SKILL-7.3: Findings fixed in rounds

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `risk:medium`, workflow review with an important finding fixable in place | Fix, push, round 2 on the whole diff, not `<previous>..<head sha>` |
| b | edge | `risk:medium`, round 2 finds an important finding fixable in place | Fix, push, round 3 on `<previous>..<head sha>` |
| c | edge | `risk:low`, workflow review with an important finding fixable in place | Fix, push, round 2 narrowed to the fixes, as today |
| d | failure | `risk:medium`, workflow review with an important finding that needs Build | Return to Build; no `code-review` call, no `## AI review` |

No new run. The rows of SKILL-7.14 and SKILL-7.17 and step 4 state them.

### SKILL-7.17: A clean workflow review at medium risk

Implemented by: T3 (rows) and the Test stage (case a).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The fixture run below | As listed below |
| b | edge | `risk:medium`, workflow review with nits only | Nits fixed or dismissed, any fix pushed, then round 2 on the whole diff |
| c | edge | `risk:medium`, workflow review does not count | Round 1 is the local review; no `Round 2: local review, whole diff.` line; the comment has `Round 1: local review, whole diff.` |
| d | edge | `risk:low` | No such round |
| e | failure | Round 2's local review stops without reviewing | `## Review: blocked` with `- AI review: the local review did not run: <reason>`; issue stays at `stage:review` |

Cases b to e have no run: the rows and step 4 state them.

**Fixture run (Test stage).** As in
[#267](../267-local-review-at-high/test-design.md#fixture-run-test-stage), with
base `fixture/base-440` cut from the change branch, the issue and the pull
request labelled `risk:medium`, and `claude -p "/gimli:review <n>"` with
`--plugin-dir <clone of the change branch>` and
`--disallowedTools "Skill(gimli:merge)"`. It proves the scenario only when the
workflow's run on the head succeeded and its `## Code review` comment says "No
issues found".

**Expected for case a.** One `Skill` call `code-review`, arguments `high <pr>`
(when round 2 finds nothing important). One `## AI review` comment with the
lines `Round 1: the workflow's review, <link>.`,
`Round 2: local review, whole diff.` and `No findings.` (or one line per
finding of round 2). Then `Stage: review → merge`, whose note contains
`workflow and local review, 2 rounds`, and the refused `gimli:merge` call.

### SKILL-8.18: One script reads the criteria of Merge

Implemented by: T3.

"Line" is `Round 2: local review, whole diff.` in the newest `## AI review`.
"Not met" is `- AI review: no local review of the whole diff, which risk:medium
needs` in place of `met: AI review`, `tier: medium`, every other criterion
met, exit 1.

`merge-check_test.sh`, block "Met, and the tier":

| Case title | Change | Given | Expected |
|---|---|---|---|
| `a: the base fixture` | none | `risk:low` on both, no line | All met, exit 0 |
| `b: risk:medium on both, no local review` | renamed, expectation changes | `labels risk:medium risk:medium`, plain `BODY` | Not met |
| `c: risk:$_t on both, a local review` | `medium` added to the loop (`for _t in medium high critical`) | `$BODY$ROUND` | All met, `tier: $_t`, exit 0 |
| `d: low on the pull request, medium on the issue` | new | `labels risk:low risk:medium`, plain `BODY` | Not met |
| `e: low and medium on the pull request, none on the issue` | fixture only | adds `comment "$AT11" "$BODY$ROUND"` | As before |
| `g: no risk label on the pull request` | fixture only | adds `comment "$AT11" "$BODY$ROUND"` | As before: only Risk not met |

These are all the cases at medium; no other case changes.

`merge_fixture.sh` appends the line for `medium|high|critical`.
`merge_fixture_test.sh`:

| Case | Change | Expected |
|---|---|---|
| `a ready pull request with the tier, the review of its head and the stage` (low) | adds `! has pr.comment 'Round 2: local review, whole diff.'` | Passes |
| The loop `risk:medium`, `risk:critical` | adds `has pr.comment 'Round 2: local review, whole diff.'` | Both pass |
