# Tasks: Grilling in Refine and Plan, and a retro after Merge

Part of the [change folder for #187](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

No file of this change may contain the at-sign followed by the word claude.

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | The stage-skills spec |
| B | T2 | The new retro spec |
| C | T3 | ADR 0011 |
| D | T4 | The test design |
| E | T5 | The grilling method, Refine and Plan |
| F | T6 | The retro skill and Merge's hand-on |
| G | T7 | The skills and plugin tests |
| H | T8 | Fixture runs and Verified by lines |
| I | T9 | Lifecycle, README and CLAUDE.md |
| J | T10 | Review |

### T1: Apply the stage-skills delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-8.8, SKILL-8.9, SKILL-11.1, SKILL-11.2, SKILL-11.3, SKILL-11.4, SKILL-11.5
- **Status:** done

Apply [the delta](specs/stage-skills/delta.md): SKILL-8 as modified, SKILL-8.8
and SKILL-8.9 after SKILL-8.7, SKILL-11 after SKILL-10. Add
`_shared/grilling.md` to the header's Implemented by line and ADR 0011 to
its Decisions.

### T2: Write the retro spec

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/retro/spec.md`, `docs/specs/README.md`
- **Covers:** RETRO-1.1, RETRO-1.2, RETRO-1.3, RETRO-1.4, RETRO-2.1, RETRO-2.2, RETRO-2.3, RETRO-3.1, RETRO-3.2, RETRO-4.1, RETRO-4.2, RETRO-4.3, RETRO-4.4, RETRO-5.1, RETRO-5.2, RETRO-5.3, RETRO-6.1, RETRO-6.2, RETRO-7.1, RETRO-8.1, RETRO-8.2, RETRO-8.3, RETRO-9.1, RETRO-9.2
- **Status:** done

Create `docs/specs/retro/spec.md` from `docs/specs/_template/spec.md` with
[the delta](specs/retro/delta.md)'s requirements, and add its row to the
index in `docs/specs/README.md`.

### T3: Write ADR 0011

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0011-retro-after-merge.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** done

Record decisions 2 to 5 and 9 of [design.md](design.md) with status
`Accepted`: retro outside the stages, Merge's hand-on, unattended retro only
proposes, upstream lessons are candidates, best practices by pointer. Options considered: user-invoked only,
filing unattended, vendoring the upstream skills, depending on the upstream
plugin. Add the index row.

### T4: Test design

- **Stream:** D
- **Depends on:** T1, T2
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/187-grilling-and-retro/test-design.md`
- **Covers:** SKILL-8.8, SKILL-8.9, SKILL-11.1, SKILL-11.2, SKILL-11.3, SKILL-11.4, SKILL-11.5, RETRO-1.1, RETRO-1.2, RETRO-1.3, RETRO-1.4, RETRO-2.1, RETRO-2.2, RETRO-2.3, RETRO-3.1, RETRO-3.2, RETRO-4.1, RETRO-4.2, RETRO-4.3, RETRO-4.4, RETRO-5.1, RETRO-5.2, RETRO-5.3, RETRO-6.1, RETRO-6.2, RETRO-7.1, RETRO-8.1, RETRO-8.2, RETRO-8.3, RETRO-9.1, RETRO-9.2
- **Status:** done

Write `test-design.md`. SKILL-11.5 and RETRO-7.1 are checked by
`skills_test.sh` with fixture folders, including a trial break. The other
scenarios are fixture runs (T8): name each fixture issue, pull request and
session, and what the transcript or GitHub must show.

### T5: The grilling method in Refine and Plan, and lesson triage

- **Stream:** E
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/grilling.md`, `skills/refine/SKILL.md`, `skills/plan/SKILL.md`
- **Covers:** SKILL-11.1, SKILL-11.2, SKILL-11.3, SKILL-11.4, SKILL-11.5, RETRO-6.1, RETRO-6.2
- **Status:** done

Write `skills/_shared/grilling.md` adapted from upstream `grilling`, about
50 lines, with the credit line (design decision 10). Make Refine's step 3 and Plan's open
decisions follow it, keeping Plan's rule that clear defaults are decided in
the draft. Add Refine's lesson triage as the first step for an issue
labelled `lesson`.

### T6: The retro skill and Merge's hand-on

- **Stream:** F
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/retro/SKILL.md`, `skills/retro/reference.md`, `skills/merge/SKILL.md`
- **Covers:** SKILL-8.8, SKILL-8.9, RETRO-1.1, RETRO-1.2, RETRO-1.3, RETRO-1.4, RETRO-2.1, RETRO-2.2, RETRO-2.3, RETRO-3.1, RETRO-3.2, RETRO-4.1, RETRO-4.2, RETRO-4.3, RETRO-4.4, RETRO-5.1, RETRO-5.2, RETRO-5.3, RETRO-7.1, RETRO-8.1, RETRO-8.2, RETRO-8.3, RETRO-9.1, RETRO-9.2
- **Status:** done

Write `skills/retro/SKILL.md` adapted from upstream `retro`, with the credit
line: the steps and their completion criteria only (arguments, a number or
`range`; the merged check; sources; the `## Retro` and `## Retro: range`
comments; filing on confirmation), about 120 lines. Put the categories, the
time report and the filing rules in `skills/retro/reference.md`, read only
by the steps that need them. Leave the reading, ranking and judging to the
model; point to the best practices page rather than restating it. In `skills/merge/SKILL.md`, replace
"There is no next stage: start no skill" with the hand-on to
`/gimli:retro <n>` after steps 5 and 6 merge, and update its description.

### T7: Skills and plugin tests

- **Stream:** G
- **Depends on:** T4, T5, T6
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/skills_test.sh`, `scripts/tests/plugin_test.sh`
- **Covers:** SKILL-11.5, RETRO-7.1
- **Status:** done

Add the SKILL-11.5 and RETRO-7.1 checks with their fixture cases; exempt
`retro` from SKILL-2.2 as `setup` is; add `retro` to the names
`plugin_test.sh` checks for the short form, keeping its list guard true.
`scripts/trace.sh` passes.

### T8: Fixture runs

- **Stream:** H
- **Depends on:** T5, T6, T7
- **Kind:** test-e2e
- **Complexity:** high
- **Owns:** `docs/changes/187-grilling-and-retro/fixtures.md`, `docs/specs/stage-skills/spec.md`, `docs/specs/retro/spec.md`
- **Covers:** SKILL-8.8, SKILL-8.9, SKILL-11.1, SKILL-11.2, SKILL-11.3, SKILL-11.4, RETRO-1.1, RETRO-1.2, RETRO-1.3, RETRO-1.4, RETRO-2.1, RETRO-2.2, RETRO-2.3, RETRO-3.1, RETRO-3.2, RETRO-4.1, RETRO-4.2, RETRO-4.3, RETRO-4.4, RETRO-5.1, RETRO-5.2, RETRO-5.3, RETRO-6.1, RETRO-6.2, RETRO-8.1, RETRO-8.2, RETRO-8.3, RETRO-9.1, RETRO-9.2
- **Status:** done

Run the fixtures of `test-design.md` on fixture issues in schalkje/Gimli,
as #76 did, record each in `fixtures.md`, and add each scenario's Verified
by line to its spec, linking the fixture, or `not yet: <reason>` where a
run could not be made. Close the fixture issues it opens.

### T9: Lifecycle, README and CLAUDE.md

- **Stream:** I
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `README.md`, `CLAUDE.md`
- **Covers:** none
- **Status:** done

In `docs/lifecycle.md`: a section "After Merge: retro", lesson triage, the
grilling method in the Refine activity, `/gimli:retro` in the skill table.
In `README.md`: the Tooling map rows for `skills/_shared/grilling.md` and
`skills/retro/SKILL.md`. In `CLAUDE.md`: the `skills/` bullet names
`retro`. If `templates/CLAUDE.gimli.md` must change to stay one source with
`CLAUDE.md`'s block, say so in a deviation; the block names stage skills
only, so it should not.

### T10: Review the change

- **Stream:** J
- **Depends on:** T1, T2, T3, T5, T6, T7, T8, T9
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check the skills against the specs and design, the size targets of
design decision 8, every document named in design.md's Where it lands, the trigger text rule, and that
`scripts/trace.sh` and `scripts/tasks.sh` pass.
