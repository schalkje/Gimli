# Delta: stage-skills

Part of the [change folder for #183](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

None.

## MODIFIED

A rename, not a change of behaviour, listed by substitution rather than
restated in full ([design decision 9](../../design.md#decisions)). In the
requirement text, the scenarios' GIVEN, WHEN, THEN and AND lines, and the
spec's introduction, of the IDs below:

- `/<stage>` naming a stage skill, for each of `refine`, `plan`, `build`,
  `test`, `evidence`, `assess`, `review`, `merge`, becomes `/gimli:<stage>`;
- "starts `/<stage> <issue>`" becomes "starts `/gimli:<stage> <issue>`", and
  "invokes the Skill tool with skill `<stage>`" becomes "with skill
  `gimli:<stage>`";
- `.claude/skills/` becomes `skills/`, and `.claude/agents/gimli-<kind>.md`
  becomes `agents/<kind>.md`;
- the agent name `gimli-<kind>` becomes `gimli:<kind>`.

The `**Verified by:**` lines are not changed: they record runs under the old
names.

IDs: SKILL-1 and SKILL-1.1 to SKILL-1.7, SKILL-1.9 to SKILL-1.12; SKILL-2.1
to SKILL-2.3; SKILL-3 and SKILL-3.1 to SKILL-3.9; SKILL-4 and SKILL-4.1 to
SKILL-4.4; SKILL-5 and SKILL-5.1 to SKILL-5.3; SKILL-6 and SKILL-6.1; SKILL-7
and SKILL-7.1 to SKILL-7.8; SKILL-8 and SKILL-8.1 to SKILL-8.7; SKILL-9.1 to
SKILL-9.5; SKILL-10.2. T3 confirms the list with the same search Plan used
and adds any ID it finds, recording the addition in its commit.

SKILL-2.2 also changes beyond the rename, decided in Build because
`skills/` now holds the setup skill, which belongs to no stage. Its WHEN line
reads: "the `skills/<stage>/SKILL.md` of every stage skill is read".

## REMOVED

None.

## Retired by this change

None.
