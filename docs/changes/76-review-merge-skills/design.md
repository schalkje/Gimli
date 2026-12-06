# Design: skills for the Review and Merge stages

Part of the [change folders](../README.md).

- **Issue:** #76, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #76, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Two skills, `/review` and `/merge`, in the pattern #74 set: a `SKILL.md`
that starts with the [shared preamble](../../../.claude/skills/_shared/preamble.md),
checks its stage, does the stage's activity as
[`lifecycle.md`](../../lifecycle.md) stages 8 and 9 define it, moves the
stage with `scripts/stage.sh` only when the exit criteria hold, and hands on
([ADR 0006](../../adr/0006-stage-skills-hand-on.md)). `/assess` already hands
on to `/review` once `.claude/skills/review/` exists, so it does not change.

With these two, the chain runs from Refine to a closed issue. A `risk:low`
change merges with no human step; a `risk:medium` or higher change comes to
the owner once, at Merge, with everything resolved.

The behaviour is added to the `stage-skills` spec as requirements SKILL-7
(Review) and SKILL-8 (Merge), with hand-on scenarios SKILL-1.10 to 1.12.
`scripts/tests/skills_test.sh` already checks every skill for the preamble
and the absence of `disable-model-invocation` (SKILL-2.1, 2.2), so the two
new skills are covered by it without a change.

## Decisions

1. **Review rounds follow the tier.** The cap is two rounds for `risk:low`
   (a full review and a pass over the fixes), three for `risk:medium`, five
   for `risk:high` and `risk:critical`. A loop stops at the first round that
   finds nothing important. Important findings left at the cap go to one
   follow-up issue, recorded in `## AI review`. Nits are fixed when cheap or
   dismissed with a reason, never moved to a follow-up. ADR 0007 records
   this with decision 4.
2. **Which review counts.** The workflow's review counts when a Claude
   comment was posted after the head commit (lifecycle, "Present, complete,
   current"). Otherwise, and for every round after the first, `/review`
   invokes the local `code-review` skill on the pull request through the
   Skill tool, at `medium` effort for `risk:low` and `high` above it. A later
   round keeps only findings on lines the commits since the previous round
   changed.
3. **Fix in place, or return to Build.** As `/test` does: a fix that touches
   only files the change already touches and changes no spec, plan,
   acceptance criterion or test expectation is made by `/review` and
   committed; anything else returns the issue to Build with a
   `Returned from Review:` note and hands on to `/build`. An edit to
   `.github/workflows/`, a test file or the `## Testing` section of
   `CLAUDE.md` is never in place.
4. **Unattended merge for `risk:low`.** The lifecycle already says
   `risk:low` pull requests may auto-merge, except one that adds an ADR.
   `/merge` does it, interactive or not. For `risk:medium` and higher it
   asks the owner in an interactive session and records the instruction as
   `Human approval: <owner> instructed the merge on <date>.` before merging;
   a non-interactive run posts `## Merge: waiting` and stops. This makes the
   lifecycle's auto-merge real, so it gets ADR 0007.
5. **What `/merge` checks itself.** The ruleset enforces only squash merges
   through a pull request. `/merge` checks the rest before merging: the
   `risk:*` label on the pull request, a `## AI review` comment newer than
   the head commit, green CI (as `/test` defines it), resolved review
   threads (GraphQL `reviewThreads.isResolved`), and for an ADR its number
   against `main`.
6. **The local checkout stays (lesson #102).** `/merge` merges on GitHub
   with `gh pr merge <pr> --squash` and reads everything else with `gh`; it
   never runs `git checkout` or `git switch`. `/review` works on the pull
   request's head branch as `/test` does.
7. **No accidental trigger (lesson #81).** A comment, note or commit message
   `/review` or `/merge` writes never contains the at-sign followed by
   `claude`; it says "the AI review" or "Claude" instead.
8. **Blocked and waiting comments.** `## Review: blocked`,
   `## Merge: blocked` and `## Merge: waiting` go on the pull request through
   the duplicate guard in a non-interactive run, as `/test` and `/evidence`
   do.

## Where it lands

- `docs/specs/stage-skills/spec.md`: SKILL-1.10 to 1.12, SKILL-7, SKILL-8,
  and SKILL-6 extended to the two skills.
- `docs/adr/0007-tiered-review-and-low-risk-merge.md` (new) and the index in
  `docs/adr/README.md`: decisions 1 and 4.
- `.claude/skills/review/SKILL.md`, `.claude/skills/merge/SKILL.md` (new).
- `docs/lifecycle.md`: the Review stage gets the round cap per tier and a
  pointer to `/review`; the Merge stage a pointer to `/merge` and what it
  checks; the Principles line on what runs unattended; the "What is not yet
  automated" rows for Review and Merge.
- `docs/ai-review.md`: a "When the workflow fails" section with the
  missing-credential failure and how to set `CLAUDE_CODE_OAUTH_TOKEN`, and
  how `/review` uses the workflow's review or the local one.
- `README.md`: Review and Merge in the lifecycle diagram and the status
  table.
- `CLAUDE.md`: the merge rule says `/merge` merges `risk:low` unattended and
  asks the owner for `risk:medium` and higher.
- `docs/repository-settings.md`, "What remains a process rule": `/merge`
  checks those rules before it merges.

## Risks

- **An unattended merge of a wrong `risk:low` change.** Guarded by Assess
  scoring the actual diff and never lowering a human-set tier, by `/merge`
  checking every Review exit criterion itself, and by the squash commit being
  revertible.
- **A review loop that rewrites the change.** Fixes in Review are limited as
  in Test; anything larger returns to Build, which still asks before
  publishing above `risk:low`.
- **Merging a fixture into `main` while testing.** Fixture pull requests
  target a fixture base branch, never `main`; the test design says so.
