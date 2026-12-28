# Design: Say when CI runs a listed test command in another form

Part of the [change folders](../README.md).

- **Issue:** #291, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #291, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Section 7 of `skills/_shared/preamble.md` decides whether CI covers a listed test
command. A command without its sign (a) runs locally. The section now also asks,
for such a command, whether a step of a CI job runs what looks like the same
tests, and gives the form of the note: the listed command, the step, and what
makes them differ. `/gimli:test` writes the note in the `## Test` comment and in
its report. Nothing else changes: the command still runs locally.

## Decisions

1. **The rule of [ADR 0013](../../adr/0013-ci-proves-what-ci-runs.md) stays.**
   The note is advice; a command that differs is not covered.
2. **Only three differences give a note:** the folder, the arguments, or the
   wording of a command that starts the same test runner or script. For anything
   else, such as another suite with the same tool, there is no note, so the note
   stays worth reading.
3. **Review gives no note.** It uses the same section for its own fixes, but the
   owner has read it in the `## Test` comment by then.
4. **No ADR.** No decision changes.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/installing.md`: write the test commands the same way in `CLAUDE.md` and
  in CI, and why.
- `docs/changes/README.md`: the index row.
- `skills/_shared/preamble.md`, section 7, and `skills/test/SKILL.md`, steps 7
  and 9: the note.
- `scripts/tests/skills_test.sh`: text checks.

## Risks

- **The note reads as a failure.** Its text says that nothing is blocked.
- **A note where CI runs something else.** Decision 2 limits it, and a fixture
  run shows that a project with the literal command gets none.
