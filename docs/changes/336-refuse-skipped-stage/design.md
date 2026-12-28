# Design: refuse a stage move that skips a stage

Part of the [change folders](../README.md).

- **Issue:** #336, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #336, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-transitions](specs/stage-transitions/delta.md).

## Approach

`scripts/stage.sh` holds the stages in order and reads the issue's labels before
it writes anything. After the checks that end without a change (no target, already
there), it counts the stages between the current one and the target. One or more:
it says which and exits with status 1, before the comment.

## Decisions

1. **The flag goes first.** `stage.sh --skip <issue> <stage> [note]`. Everything
   after the stage is the note, so a flag there would be read as part of it.
2. **Status 1 for a refusal.** The arguments are valid; the state of the issue is
   what is wrong, as with a non-canonical label. Status 2 stays for wrong
   arguments.
3. **The comment keeps its first line.** `Stage: <old> → <new>` stays as it is,
   because `scripts/comments.sh` and the skills read it. A line `Skipped: <stages>.`
   follows after a blank line, before the note.
4. **The furthest label counts** when an issue has several stage labels, so
   repairing such an issue is not refused more often than needed.
5. **`--skip` without a skip changes nothing about the move:** no `Skipped:` line,
   also with `close` and `parent`. Without a target it is a usage error.

## Where it lands

- `scripts/stage.sh`: the check and the flag.
- `scripts/README.md`: the section `stage.sh` and the list of tests.
- `docs/specs/stage-transitions/spec.md`: STAGE-11.
- `docs/lifecycle.md`, "Stage status": the script refuses a skip.
- `scripts/tests/stage_test.sh`: new.

## Risks

- A skill that skips a stage on purpose would stop. A search of `skills/` for
  `stage.sh` shows moves to the next stage, back, or `close` only; the review task
  checks it again.
