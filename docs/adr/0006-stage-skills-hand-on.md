# 0006. Stage skills hand on to the next stage

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-06
- **Issue:** #74

## Context

The [lifecycle](../lifecycle.md) promises that Gimli moves work through the
stages and that human involvement follows risk, not ceremony. Until now each
stage skill set `disable-model-invocation: true` (since #9, #11 and #17, with
no recorded reason), so the owner had to type every stage, even after giving
the only decision a tier required. The plan for #77 was acknowledged with a
reaction and still needed `/build 77` typed.

## Decision

Stage skills hand on to the next stage themselves, and no stage skill sets
`disable-model-invocation`. The detail is in the
[change design](../changes/74-stage-skills/design.md), and the requirements
are SKILL-1 and SKILL-2 in the [stage skills spec](../specs/stage-skills/spec.md).

1. **Hand on through the Skill tool, with the issue number only,** after a
   stage move the run made itself. The only backward move is `/test`
   returning to Build, bounded by two attempts.
2. **The stage check is the guard.** Each skill's stage check, the shared
   preamble, decides whether it may run.
3. **A chain stops** at an unmet exit criterion, at a `risk:high` or
   `risk:critical` plan until a human acknowledges it, and where the next
   stage has no skill.

## Considered options

- **Keep the flag; the owner types each stage.** Rejected: it is ceremony,
  and against the vision.
- **One orchestrating skill that runs every stage.** Rejected for now: it
  duplicates the procedures of the stage skills and is what an external
  runner would do.
- **An external runner such as cezar (#46, Track C).** Later, and compatible:
  the per-stage skills stay the building blocks.
- **Per-stage skills that hand on.** Chosen.

## Consequences

- Every later stage skill, Review and Merge in #76, must hand on and must not
  set the flag. `scripts/tests/skills_test.sh` checks it (SKILL-2.1, SKILL-2.2).
- A skill may now start when Claude decides to, so the stage check and the
  skills' descriptions are what prevent a wrong start.
- A chain runs long in one session, so skills read their inputs from GitHub,
  not from earlier conversation.
