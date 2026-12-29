# Design: Always add a local review at medium risk

Part of the [change folders](../README.md).

- **Issue:** #440, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #440, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

At `risk:high` and `risk:critical` the workflow's review is always followed by a
local review of the whole diff
([#267](../267-local-review-at-high/design.md)). `risk:medium` gets the same rule.
Only `risk:low` can then finish on the workflow's review alone. The rule stays one
paragraph in step 4 of the Review skill, and Merge checks it with the line it
already looks for.

## Decisions

1. **The same rule as at high, not a second one.** The local review is owed
   whenever round 1 is the workflow's review and no important finding needs Build,
   whatever round 1 found. The issue asks for it when round 1 found nothing. With
   findings a second round runs anyway, over the fixes; it now reads the whole diff
   instead, so no round is added there.
2. **No limit by size.** The issue lets Refine add one. A size does not say how
   well a review read, and a limit would need its own check in Merge.
3. **It is round 2 and counts towards the cap of three.** Round 3 is left for a
   pass over the fixes.
4. **Merge asks for it too.** `merge-check.sh` requires the line
   `Round <n>: local review, whole diff.` above `risk:low`. A pull request at
   medium that was reviewed before this change goes back to Review once.
5. **A new scenario, SKILL-7.17,** beside SKILL-7.14, whose name says high. The
   links to SKILL-7.14 stay right.
6. **No ADR.** [ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md) lets
   the tier decide the review.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: Review, the tier table, the activity, the exit criteria and
  the paragraph on `/gimli:review`.
- `docs/ai-review.md`: section "When the workflow's review does not count".
- `scripts/README.md`: `merge-check.sh`, the criterion AI review.
- `README.md` and `docs/installing.md`: when the local review runs.
- `skills/review/SKILL.md`: step 4 and step 11.

## Risks

- **Reviews at medium cost more.** That is the choice the issue makes; the cap of
  three rounds stays.
- **Low gets the round too.** Text checks and a case of `merge-check.sh` hold that
  it does not.
