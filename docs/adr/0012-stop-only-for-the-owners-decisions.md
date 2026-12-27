# 0012. Stop only for decisions that are the owner's

Part of the [architecture decision records](README.md).

- **Status:** Accepted; point 5 superseded by [0014](0014-scripts-decide-skills-judge.md) for a comment by someone without a role
- **Date:** 2026-12-26
- **Issue:** #225

## Context

The [lifecycle](../lifecycle.md) promises that human involvement follows risk,
not ceremony. The stage skills still stopped often to have the owner approve
Gimli's own drafts, and every `risk:medium` merge was a question.

The answers since 2026-12-05, in the Gimli and Shifu sessions, were counted. A
script assigned the categories, so the numbers are approximate:

- about two thirds of the 208 messages the owner typed were a bare yes, a bare
  continue or git cleanup;
- all 15 merge questions were answered yes;
- about 100 of the 126 design questions got the recommended answer.

## Decision

A stage skill stops only for a decision that is the owner's. For `risk:low`
and `risk:medium`, Gimli does not ask the owner to approve its own draft, and
it merges `risk:medium` on a recorded standing approval. The detail is in the
[change design](../changes/225-fewer-stops/design.md), and the requirements are
SKILL-8, SKILL-12 and SKILL-13 in the
[stage skills spec](../specs/stage-skills/spec.md).

1. **Only a real choice is asked.** That is one about product direction,
   scope, cost, or something hard to undo. For everything else Gimli takes its
   recommendation and lists it with the reason under `Decided without asking`:
   Refine in the issue body, Plan in the `## Plan` comment.
2. **The tier decides whether a draft is confirmed.** Refine, Plan and Build
   confirm nothing at `risk:low` and `risk:medium`. At `risk:high` and
   `risk:critical` they still ask, and the owner still acknowledges the plan.
   At every tier, a split into several issues and a returned issue stay the
   owner's to decide, and Plan never lowers a tier the issue already has. This
   supersedes the confirmation in point 2 of [ADR 0003](0003-change-folders.md)
   for `risk:low` and `risk:medium`.
3. **A non-interactive run has the same right.** Build and Merge do at
   `risk:medium` what they do at `risk:low`. Refine and Plan are unchanged
   without a user, since they may have real choices to ask.
4. **`risk:medium` merges on a standing rule.** `/gimli:merge` merges it when
   every Review exit criterion holds and no objection is open. It first posts a
   `Standing approval:` comment that says no person instructed the merge, and
   never a `Human approval:` comment. This supersedes point 2 of
   [ADR 0007](0007-tiered-review-and-low-risk-merge.md) for `risk:medium` only.
   `risk:high`, `risk:critical` and a pull request that adds an ADR stay with
   the owner.
5. **An open objection stops that merge, and one at `risk:low`.** Skills post under the owner's
   login, so the author alone does not show who wrote a comment. A comment is a
   person's when its author is no bot and its first line is not one the skills
   or scripts really write, such as `## Plan`, `## Build: deviation` or
   `Stage: plan → build`; any other heading, also `## Review`, is a person's. What
   counts as an objection, and when it is open, is in the
   [Review stage](../lifecycle.md#8-review). In doubt, Merge waits.
6. **Gimli never widens its own permissions.** Claude Code's auto mode blocks
   by default the merge of a pull request no person approved. Gimli
   [documents the setting](../installing.md#unattended-merges-in-auto-mode)
   that allows it and never writes it. A blocked merge becomes
   `## Merge: waiting`; Merge does not retry or try another command.

7. **A lesson its own author filed is accepted.** Retro files a lesson only
   after a person confirmed it, so Refine does not ask that person again. This
   supersedes point 4 of [ADR 0011](0011-retro-after-merge.md) for such a
   lesson; one from someone else is still a candidate.

## Considered options

- **Keep asking.** Rejected: the answers above show the confirmations were
  ceremony, and they hide the few questions that do need the owner.
- **Drop the confirmations for `risk:low` only.** Rejected: `risk:medium`
  would keep the confirmations and the merge question, and every merge
  question was answered yes.
- **An opt-in setting per repository.** Rejected: each stage would have two
  behaviours to specify and test.
- **Drop them for `risk:low` and `risk:medium`, with a recorded standing
  approval.** Chosen.

## Consequences

- A wrong `risk:medium` change can reach `main` without a person having seen
  it. What guards against it: green CI, an AI review that covers the merged
  head, the evidence per acceptance criterion, the objection check, and a
  squash commit that can be reverted.
- A real choice can be mistaken for a default. It is then listed with its
  reason, and the owner can object until the merge.
- The owner has to look at the issue or pull request to object; nothing asks.
  An objection whose first line is exactly one of Gimli's own lines is not
  seen as a person's.
- A repository that uses Gimli gets the wider merge rule when it updates to
  the release that carries it, so the release notes must say so first. Its
  `CLAUDE.md` keeps the old rule until setup runs from the new release.
- The tier now decides more: `risk:medium` or `risk:high` is the difference
  between a merge no person instructed and one the owner did.
- The same change lets Merge remove the change's worktree and branch when
  nothing can be lost, which [ADR 0008](0008-one-change-one-worktree.md) left
  to be done by hand. Its decision stands.
