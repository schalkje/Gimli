# Design: Always add a local review at high risk

Part of the [change folders](../README.md).

- **Issue:** #267, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #267, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

`/gimli:review` ends its rounds at the first round without an important finding.
At `risk:high` and `risk:critical` that round may no longer be the workflow's
review alone: when it counts and finds nothing important, the next round is a
local review of the whole diff. The change is in step 4 of the Review skill,
which decides when the loop ends and what a later round covers.

## Decisions

1. **The local review reads the whole diff.** A later round normally looks only
   at the commits since the round before. This one is the first that is known to
   have read everything, so it is not narrowed.
2. **It is round 2 and counts towards the cap of five.** The issue keeps the cap.
3. **Once per head that Review starts from.** When the workflow's review does not
   count, round 1 already is a local review of the whole diff, and nothing is
   added.
4. **A workflow review with important findings changes nothing at once.** Its
   fixes are made first; the local review that follows them covers the whole
   diff, for the same reason.
5. **No ADR.**
   [ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md) lets the tier
   decide the review, and this adds to what high requires.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: Review, the tier table and the activity.
- `docs/ai-review.md`: section "When the workflow's review does not count".
- `docs/changes/README.md`: the index row.
- `skills/review/SKILL.md`: step 4, and the `## AI review` comment in step 11.
- `scripts/tests/skills_test.sh`: text checks.

## Risks

- **Low and medium get an extra round too.** The rule names the two tiers, and a
  text check holds that.
- **The review takes longer at high.** That is the purpose; these changes also
  wait for the owner.
