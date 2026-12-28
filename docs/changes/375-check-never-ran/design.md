# Design: Say what Merge does when GitHub has no machine for a CI job

Part of the [change folders](../README.md).

- **Issue:** #375, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #375, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

One rule, for every stage that reads CI. A check **never ran** when all of this
holds:

- its job was cancelled before any step ran, and its run was already re-run once on
  this head commit;
- no other check but `review` failed, is pending, or was cancelled in another way;
- every other job of its run but `review` passed, and there is at least one: a job that
  needs the cancelled one is skipped, and a pass elsewhere says nothing about this run.

`scripts/ci.sh never-ran <pr>` decides it, and prints `never ran: run <id>, job
<id>, <name>` per check. Anything else is a no, with the reason. A failed read is
never a yes.

| Stage | With a check that never ran |
|---|---|
| Test, Review | Goes on, and names it in `## Test` and `## AI review`. A test command that only such a job runs is run locally. |
| Evidence | Names it under Known limitations. |
| Merge at low and medium | Merges without a question. |
| Merge at high, or with an ADR | Asks the owner, as always, and names the check in the question. |
| Merge at critical | Never merges, as always. |

After the merge, Merge writes in the `Stage: merge → close` note which check never
ran and links CI's run on the merge commit, whose result is still open. When that
run cannot be found, the note says that the result is missing.

## Decisions

1. **The tiers.** The owner decided this in Plan.
2. **No exception for a system.** The rule knows no names such as macOS: a job that
   ran and failed, or that never got its re-run, always holds the change.
3. **At least one check passed.** Without that, CI proved nothing, and the change
   waits as today.
4. **The result afterwards is linked, not awaited.** It can take hours, and Merge
   would hold a session for it. GitHub reports a failed run on the base branch.
5. **ADR 0016** records the rule, because it lets a change through without a result
   that Gimli required until now.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/adr/0016-a-check-that-never-ran.md`, new, and the index in
  `docs/adr/README.md`.
- `docs/lifecycle.md`: Test, Review and Merge.
- `scripts/README.md`: sections `ci.sh` and `merge-check.sh`.
- `scripts/ci.sh`, `scripts/merge-check.sh` and their tests.
- `skills/_shared/preamble.md` section 11, `skills/test/SKILL.md`,
  `skills/evidence/SKILL.md`, `skills/review/SKILL.md`, `skills/merge/SKILL.md`,
  `scripts/tests/skills_test.sh`.

## Risks

- **A fault that shows on one system only reaches the base branch.** Accepted: the
  run on the base branch shows it, and the note links that run.
- **A real failure is taken for a missing machine.** The rule needs no step to have
  run and a re-run to have ended the same way; the tests cover each case beside it.
