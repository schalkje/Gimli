# Design: Accept a finding that only another repository can fix

Part of the [change folders](../README.md).

- **Issue:** #432, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #432, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Review has three outcomes for a finding: fixed, dismissed and moved. This adds a
fourth, **accepted**, for an important finding whose fix belongs in another
repository. The rule is a file of its own, `skills/review/outside.md`, which the
skill reads only when it meets such a finding: `SKILL.md` is at its length limit.

## Decisions

1. **What is outside.** The finding is right and important, the file it is about is
   written by another repository (Gimli's setup, a vendored copy, a generated file),
   and a fix here would be overwritten or break an acceptance criterion. A finding
   this repository can fix, however hard, is not outside, and neither is one in lines
   that differ from what the other repository writes. In doubt it is not.
2. **Only the owner accepts, per finding.** Review asks with `AskUserQuestion`,
   naming the file, the finding, why it is outside and the issue. This is the one
   question Review asks during its rounds. No answer is a no.
3. **An open issue is needed.** An existing one, or a new one that Review makes in
   the other repository when the owner says so. Review reads that it is open before
   it records the acceptance.
4. **A no goes the way of today:** return to Build.
5. **The record** in `## AI review` is
   `accepted by <login> on <date>: <issue link>, outside this repository`.
6. **It is not asked twice.** A later run on another commit takes over an acceptance
   from an earlier `## AI review` by someone with a role, when the finding is the
   same and the issue is still open. Its record names that comment.
7. **It survives a return to Build.** A round can have an accepted finding and one
   that needs Build. Then the return note has the line
   `Accepted in Review: <finding>: <record>`, and a later run reads it there too.
8. **A run without a person** posts `## Review: blocked` with the line
   `- Outside this repository: <finding>, <why>`, unless decision 6 holds.
9. **Merge** changes nothing: `merge-check.sh` does not read outcomes. At
   `risk:high`, its question to the owner names each accepted finding.
10. **No ADR.** It adds an outcome to the record that ADR 0007 asks for.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: Review, the activity and exit criteria.
- `docs/ai-review.md`: what happens with a finding in a file that setup writes.
- `skills/review/SKILL.md`, `skills/review/outside.md` (new), `skills/merge/SKILL.md`.

## Risks

- **"Outside" becomes a way out.** The definition needs all of its parts, the owner
  sees them in the question, and in doubt a finding is not outside.
- **The other issue is never done.** The link stays in the record; the same finding
  comes back at the next change of that file, and is then not asked again while the
  issue is open.
