# Design: Merge asks the owner about a low-risk pull request with an ADR

Part of the [change folders](../README.md).

- **Issue:** #294, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #294, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

`/gimli:merge` already has the path this change needs: step 6 asks the owner,
records the `Human approval:` comment and merges. A `risk:low` pull request that
adds an ADR now takes that path, as one at `risk:medium` does. Its own
paragraph in step 3, which told the owner to merge by hand, goes away.
Nothing changes in the question, the merge command or the checks before it.

## Decisions

1. **One rule for an ADR.** A pull request that adds an ADR merges only on the
   owner's instruction, whatever its tier below `risk:critical`. The texts say
   so in one phrase, instead of naming the tier.
2. **SKILL-8.2 is retired.** Its behaviour is now SKILL-8.4 in an interactive
   run and SKILL-8.5 in a non-interactive one. Keeping it would state one
   behaviour twice.
3. **The number check stays where it is.** Step 3 reads the ADR numbers on
   `main` before step 6 asks, so the owner no longer checks them by hand.
4. **The owner is told of an open objection.** The owner may merge over one, as
   the lifecycle says, but the question names it, so a yes is an informed one.
   SKILL-8.10, the wait for an objection, is about a merge without the owner's
   instruction, and now says that it is for a pull request that adds no ADR.
5. **The number is read again before the merge.** The owner can take hours to
   answer, and another pull request can take the number meanwhile.
6. **No ADR.** [ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md)
   and [ADR 0012](../../adr/0012-stop-only-for-the-owners-decisions.md) leave
   such a pull request to the owner, and it still is the owner's.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: the Review tier table, "Human approval", and Merge.
- `CLAUDE.md` and `templates/CLAUDE.gimli.md`: the merge rule in the shared
  block, the same text in both.
- `README.md`, the review table and the Merge row, and `docs/installing.md`,
  section "Unattended merges in auto mode": they do not mention the exception for
  an ADR yet.
- `docs/changes/README.md`: the index row.
- `skills/merge/SKILL.md`: the description, the introduction, the allowed
  writes, the table of step 3, step 6, and the second look at the ADR numbers in
  step 7.
- `skills/assess/SKILL.md`: the last paragraph.
- `scripts/tests/skills_test.sh`: text checks for the two skills.

## Risks

- **A pull request with an ADR merges without the owner.** Step 6 is the only
  way to the merge for it, a non-interactive run stops there, and the fixture
  runs prove both.
- **One text keeps the old rule.** The review task searches every current
  document and skill for it.
- **Other projects get the changed rule with an update.** It merges nothing the
  owner did not instruct, so the release notes only need to mention it.
