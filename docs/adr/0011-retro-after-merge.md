# 0011. Retro after Merge, and lessons as candidates

Part of the [architecture decision records](README.md).

- **Status:** Accepted; point 4 superseded by [0012](0012-stop-only-for-the-owners-decisions.md) for a lesson its own author filed
- **Date:** 2026-12-20
- **Issue:** #187

## Context

Gimli adapts two practices from
[mattpocock/skills](https://github.com/mattpocock/skills) (MIT): grilling,
which goes into Refine and Plan, and retro, which turns a finished piece of
work into lessons. Retro needs a place in the [lifecycle](../lifecycle.md).
After Merge the issue is closed and carries no `stage:*` label, and
[ADR 0006](0006-stage-skills-hand-on.md) ends a chain where the next stage has
no skill. The owner wants few skills, loaded progressively
([ADR 0001](0001-progressive-disclosure.md)), kept low level so that the model
and the harness do the work, and written to the skill authoring best practices,
which change over time.

## Decision

Retro is a skill that follows Merge and is not a stage. The detail is in the
[change design](../changes/187-grilling-and-retro/design.md), and the
requirements are in the [retro spec](../specs/retro/spec.md) and SKILL-8 and
SKILL-11 of the [stage skills spec](../specs/stage-skills/spec.md).

1. **Retro is not a stage.** It has no `stage:*` label and no stage check. It
   follows the preamble's sections 2, 4 and 6, with its own argument step in place of section 1 (to accept `range`), and checks instead that the
   issue is closed by a merged pull request. `skills_test.sh` treats it like
   `setup` for SKILL-2.2.
2. **Merge hands on to retro,** extending ADR 0006's hand-on past the last
   stage: only after a merge this run made, never after `## Merge: blocked`,
   `## Merge: waiting` or a return to Build.
3. **Unattended retro only proposes.** A run after an unattended `risk:low`
   merge posts one `## Retro` comment behind the duplicate guard and files
   nothing. An interactive run asks per proposal, files only the confirmed
   ones, then posts the `## Retro` comment listing every proposal and each
   filed issue.
4. **Upstream lessons are candidates.** A Gimli-level lesson is filed in
   `schalkje/Gimli` with the `lesson` label. Gimli's Refine triages it (does it
   elevate the framework: true to the vision, general beyond its source
   repository?) and does not take it as given; it closes a declined one with
   the reason. In Gimli's own repository local and upstream are one place, so
   one issue.
5. **Best practices by pointer, not copy.** Gimli does not restate the skill
   authoring best practices or hard-code their limits in a test. Retro fetches
   the [current page](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)
   when it runs and cites it in each `steering` proposal; when it cannot
   fetch it, it makes no steering proposal from memory.

## Considered options

- **User-invoked only.** Rejected: lessons would depend on someone
  remembering, and a chain would still end in silence.
- **Filing lessons unattended.** Rejected: an unattended run would create
  issues no person has seen, and a lesson from one repository is not yet
  a lesson for the framework. Proposing first, filing on confirmation:
  chosen.
- **Vendoring the upstream skills.** Rejected: they are written in another
  system's conventions and would drift from Gimli's preamble and guards.
- **Depending on the upstream plugin.** Rejected: Gimli would run on text it
  does not control.
- **Adapting the two practices with a credit line.** Chosen: rewritten in
  Gimli's conventions, small, and loaded on demand.

## Consequences

- Merge's chain no longer always ends at Merge; its skill and the
  [lifecycle](../lifecycle.md) say when it hands on to retro.
- Lessons reach `main` only through issues a person confirmed or Refine
  accepted, so the framework changes by the normal lifecycle.
- Because the best practices are cited and not copied, nothing in Gimli goes
  stale when they change, and retro offline gives no steering advice.
- The `lesson` label must exist in each repository that files lessons.
