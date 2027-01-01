# Design: Later review rounds read only the new commits

Part of the [change folders](../README.md).

- **Issue:** #450, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #450, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Step 4 of the [Review skill](../../../skills/review/SKILL.md) calls `code-review` with the
pull request number in every round. In a later round it then drops the findings on lines
that did not change. So each round pays for the whole diff. A later round now gives
`code-review` the commits since the previous round. What only a reader of the whole diff
could see, another place where a fixed rule is still wrong, Review looks for itself.

## Decisions

1. **The target of a later round is `<previous>..<head sha>`,** both as full SHAs, with the
   same effort and flags, and `--include-pre-existing` added at the end (decision 7). `code-review` takes a Git revision range
   ([documentation](https://code.claude.com/docs/en/code-review-local.md)). A SHA means the
   same in every checkout, `HEAD` does not.
2. **The whole-diff rounds keep the pull request number:** round 1, and the round that
   follows the workflow's review at `risk:medium` and above.
3. **Review looks for the other places itself.** For each finding that the new commits
   fix, it searches where else the same rule stands, as step 1 of section 8 of the
   [preamble](../../../skills/_shared/preamble.md) says. A place that is still wrong is a
   finding of the round, marked as a gap unless it is a nit. A search costs far less than a second reading of
   the whole diff.
4. **Three kinds of finding of the local review count in a later round:** about lines these commits changed,
   about something elsewhere that these commits made wrong, or a gap in an earlier fix.
   The second kind is new: a document that the fix made untrue could not be seen in an
   earlier round, and was dropped until now. Any other finding is dropped, as before.
5. **A new scenario, SKILL-7.21,** and SKILL-7.3 refers to it. SKILL-7.20 stays true: its
   flags go with every local round.
6. **No ADR.** [ADR 0007](../../adr/0007-tiered-review-and-low-risk-merge.md) sets the
   rounds per tier, and that does not change.
7. **A later round asks for findings on older code too.** For a range, all but the new commits
   is older code to `code-review`, also the rest of the pull request, and it leaves findings on
   that out unless asked. A gap on a line that the fix did not change would then be lost.
   Decision 4 drops what does not count. The whole-diff rounds do not get the flag.
8. **Each round notes the head it reviews, when it starts.** That is `<previous>` for the next
   round. Afterwards the fixes have moved the head.
9. **The search and the filter belong to a local review of a range.** A review that the workflow
   posts after the last push reads the whole pull request, so it is judged as round 1 is: nothing
   is dropped and no search is added.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/ai-review.md`: the bullet "Local review" in "Behaviour worth knowing".
- `skills/review/SKILL.md`: step 4, "The local review" and the paragraph on the cap; step 5,
  the review that the workflow posts after the last push.

`docs/lifecycle.md` says how many rounds there are and that a local review of the whole
diff is among them. It does not say what a later round reads, so it stays.

## Risks

- **A later round misses something that a reader of the whole diff would see.** Every line
  has been in a whole-diff round before, at `risk:medium` and above in the local review.
  On #518, two rounds on a range found 6 and 7 points, among them gaps outside the changed
  lines, because the reviewer also reads the code around the change.
- **Review forgets its own search.** The skill asks for it in the paragraph on the round
  itself, where the action is taken.
