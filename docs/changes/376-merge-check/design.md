# Design: Check Merge's criteria with one tested script

Part of the [change folders](../README.md).

- **Issue:** #376, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #376, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

`scripts/merge-check.sh <issue> <pr>` reads what steps 1 to 3 of `/gimli:merge`
read one by one today, and prints one line per result:

```text
head: <sha>
tier: <low | medium | high | critical | none>
adr: <path> free
adr: <path> taken by <file on main>
met: <criterion>
- <the line for "## Merge: blocked">
  <a detail that belongs to the line above>
complete
```

The criteria, in this order: Draft, Risk, AI review, CI, Review threads,
Mergeable. The lines starting `- ` are the ones the skill describes now, so the
skill copies them into `## Merge: blocked` as they are.

| Exit | Meaning |
|---|---|
| 0 | Every criterion is met |
| 1 | At least one is not; each such has its line |
| 2 | Usage error |
| 3 | A read failed or was incomplete; the last line on standard error says which |

It uses `ci.sh since-ready` and `comments.sh` for what they decide already. The
skill keeps what needs judgement: whether a comment objects, the owner's
instruction, and the merge itself.

## Decisions

1. **Met is only said after a whole read.** Every criterion starts as not met. A
   failed read ends the script with 3, and Merge blocks with the error, as for
   `comments.sh` ([ADR 0014](../../adr/0014-scripts-decide-skills-judge.md)).
2. **A taken ADR number is no criterion.** It has its own line and does not change
   the exit status: Merge returns such a change to Build, after the criteria, as
   today.
3. **`UNKNOWN` mergeability is met, with a detail line,** as today: GitHub refuses
   the merge itself when there is a conflict.
4. **The script runs again right before the merge,** in place of the separate
   rereads of the labels and the ADRs. Anything other than the same head and tier
   with every criterion met stops the merge.
5. **The worktree is left out.** Merge looks at it only to clean up afterwards.
6. **The review names its head in one fixed form.** Review writes the line
   `Head: <sha>`, with the whole sha, and the script accepts nothing else. Reading any
   wording would need a rule with exceptions. A comment in other words blocks until
   Review runs again.
7. **A draft gets a comment too.** Until now Merge only said so and stopped.
8. **No ADR.** It follows ADR 0014.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `scripts/README.md`: section `merge-check.sh` and its test.
- `docs/architecture/README.md`: the row on the scripts.
- `CLAUDE.md`: the list of helpers under `scripts/`.
- `scripts/merge-check.sh`, `scripts/tests/merge-check_test.sh`: new.
- `skills/merge/SKILL.md`, `skills/review/SKILL.md`, `scripts/tests/skills_test.sh`.

## Risks

- **It lets a change through that Merge blocks today.** The test has a case for
  each unmet criterion alone and for each failed read, and the fixture runs show
  one merge and the blocks.
- **The skill and the script drift apart.** The skill no longer describes the
  criteria, it only runs the script; text checks keep the old reads out.
