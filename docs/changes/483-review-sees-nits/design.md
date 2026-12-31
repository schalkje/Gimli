# Design: Review sees the nits of the local review

Part of the [change folders](../README.md).

- **Issue:** #483, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #483, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Step 4 of the [Review skill](../../../skills/review/SKILL.md) already says what to do
with a nit: fix it when that is cheap, or dismiss it with a reason. It never gets one,
because Claude Code's `code-review` leaves nits out on newer models. The call asks for
them; the rules for findings stay as they are.

## Decisions

1. **The call is `<effort> <pr> --include-nits --max-findings all`,** for example
   `medium 42 --include-nits --max-findings all`, at every tier and in every local
   round. The effort stays first, as `code-review` asks.
2. **`--max-findings all` goes with it.** The
   [documentation](https://code.claude.com/docs/en/code-review-local.md) does not say
   that nits are the first to go at the limit, and a limit that the user set earlier in
   the session stays in force. Without it a nit could take the place of an important
   finding. Version 2.1.358 cuts the nits first, but nothing promises that.
3. **No `--include-pre-existing`.** Such a finding is not about the change.
4. **No check of the Claude Code version.** `--include-nits` needs 2.1.339, and the
   changelog has the nits left out from 2.1.348 on. An older version hides nothing;
   what it does with the flag is not documented. `docs/ai-review.md` names the version.
5. **A new scenario, SKILL-7.20.** The scenarios on rounds stay right as they are.
6. **No ADR.** [ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md) already
   says that nits are fixed or dismissed.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/ai-review.md`: the bullet "Local review" in "Behaviour worth knowing".
- `skills/review/SKILL.md`: step 4, "The local review".

`docs/lifecycle.md` says in its table of skills that `/gimli:review` runs the local
`/code-review <pr>`, and `docs/installing.md` that it runs a local review. Both leave
the arguments to the skill and stay right, so they stay.

## Risks

- **More findings to judge in a review.** A review with only nits ends the loop, so no
  local round is added. A nit that is fixed in place does start CI again, and the
  workflow, when it had posted nothing yet, can then review the new head: one more
  round, within the cap.
- **The limit stays switched off for the session.** In an interactive session a later
  `/code-review` of the user also reports every finding, until
  `--max-findings default`. Accepted: a finding that is lost is worse.
- **At most 32 findings.** That is the cap of the tool `code-review` reports with.
