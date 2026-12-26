# 0007. Review rounds capped by risk tier, and unattended merge for low risk

Part of the [architecture decision records](README.md).

- **Status:** Accepted; point 2 superseded by [0012](0012-stop-only-for-the-owners-decisions.md) for `risk:medium`
- **Date:** 2026-12-06
- **Issue:** #76

## Context

The [lifecycle](../lifecycle.md) promises that human involvement follows risk,
not ceremony. Two things in Review and Merge did not yet follow it.

The Review loop could run without end: every fix makes the last review stale,
so another review is due. Shifu's first change needed three full passes, and
Gimli pull requests #67 and #69 took five rounds each. The owner's earlier
rule for Gimli pull requests was up to five hands-off rounds, whatever the
risk.

The lifecycle already allowed a `risk:low` pull request to merge without a
person, but nothing did it. [ADR 0006](0006-stage-skills-hand-on.md) made the
stage skills hand on, so `/review` and `/merge` complete the chain from Refine
to Merge.

## Decision

The detail is in the
[change design](../changes/76-review-merge-skills/design.md), and the
requirements are SKILL-7 and SKILL-8 in the
[stage skills spec](../specs/stage-skills/spec.md). The stages are defined in
[`lifecycle.md`](../lifecycle.md), Review and Merge.

1. **Review rounds are capped by risk tier.** Two for `risk:low`: a full
   review and a pass over the fixes. Three for `risk:medium`. Five for
   `risk:high` and `risk:critical`. Review stops at the first round with
   nothing important. Important findings left at the cap go to one follow-up
   issue. Nits are fixed or dismissed, never moved to a follow-up.
2. **`/merge` squash-merges a `risk:low` pull request with no human step,**
   interactive or not, except a pull request that adds an ADR.
   A `risk:medium` or higher pull request is merged only on the owner's
   explicit instruction in an interactive session, recorded first in a pull
   request comment as `Human approval: <owner> instructed the merge on <date>.`
   A non-interactive run posts `## Merge: waiting` and stops.
3. **`/merge` checks the Review exit criteria itself.** The ruleset enforces
   only that changes reach `main` as a squash-merged pull request, so nothing
   else checks them.

## Considered options

- **A flat cap of five rounds for every tier.** The owner's earlier rule.
  Rejected: it is ceremony for low-risk changes.
- **A flat cap of two rounds.** Rejected: too little scrutiny for high risk.
- **No cap.** Rejected: it is the loop that prompted this decision.
- **No unattended merge; the owner merges everything.** Rejected: it is
  ceremony, and against the vision.
- **Caps by tier and an unattended merge for low risk.** Chosen.

## Consequences

- A wrong `risk:low` change can reach `main` without a person. Three things
  guard against it: Assess scores the actual diff and never lowers a tier a
  human set, `/merge` checks the Review exit criteria GitHub does not enforce (the tier label, a
  current `## AI review`, green CI and resolved threads), and the squash
  commit can be reverted.
- Important findings may be deferred to a follow-up issue at the cap, so a
  pull request can merge with a known, recorded issue.
- The rule that the owner instructs the merge of `risk:medium` and higher
  pull requests (in `CLAUDE.md`) is unchanged.
