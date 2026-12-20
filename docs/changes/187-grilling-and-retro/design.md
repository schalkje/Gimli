# Design: Grilling in Refine and Plan, and a retro after Merge

Part of the [change folders](../README.md).

- **Issue:** #187, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #187, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md) and
  [retro](specs/retro/delta.md), a new capability with prefix `RETRO`.

## Approach

Two practices from [mattpocock/skills](https://github.com/mattpocock/skills)
(MIT) are adapted into Gimli, not copied, in the shape the owner set for
skills: few of them, loaded progressively ([ADR 0001](../../adr/0001-progressive-disclosure.md)),
and low level, so the model and the harness do the work and the skills state
goals and completion criteria.

**Grilling.** `grilling` interviews the user over a design tree in rounds,
asking the whole frontier each round with a recommended answer per question,
looking facts up instead of asking, and ending only when nothing is left
open. Gimli writes the method once, in `skills/_shared/grilling.md`, and
`/gimli:refine` (step 3) and `/gimli:plan` (open decisions before step 3's
draft) follow it. `AskUserQuestion` takes four questions at most, so a
frontier of more than four is asked in batches of four inside one round.

**Retro.** `retro` reviews a session and proposes improvements to the
agent's environment. Gimli's `/gimli:retro` reviews one merged change: the
issue's GitHub record (stage and risk notes, Build deviations, Test
failures, returns to earlier stages, AI review findings and fix rounds) and
the local Claude Code transcripts under `~/.claude/projects/<repo>/` that
mention the issue. It ranks proposals by severity in a fixed list of
categories and marks each local or upstream. Two categories carry the
owner's main questions: **codify** (a step reasoned out every run that a
script, check or snippet could do deterministically and faster) and **time
and visibility**, backed by a time report from the transcript timestamps
(total, the five slowest tool calls, the longest stretches with no output to
the user). **Steering** judges the skills against the skill authoring best
practices read at run time, so a change in that guidance surfaces as
lessons. `/gimli:merge` hands on to it
after a merge it made. Unattended it only posts a `## Retro` comment;
interactive, it files each confirmed proposal as a `lesson` work item, in
the current repository or, for an upstream lesson, in schalkje/Gimli.
`/gimli:retro range` reviews the issues merged since the last range retro,
for patterns that recur.

**Lessons are candidates.** `/gimli:refine` on a `lesson` issue first asks
whether the lesson elevates the framework (true to the vision, general
beyond the repository it came from). Declined, the issue is closed with the
reason; accepted, Refine continues as for any issue.

## Decisions

1. **One method file, cited by two skills.** `skills/_shared/grilling.md`
   holds the method; Refine and Plan cite it, as every stage skill cites the
   preamble. Plan still decides in the draft what has a clear default, and
   grills only on decisions that are genuinely the user's.
2. **Retro is not a stage.** After Merge the issue is closed and has no
   stage label, so retro has no `stage:*` label and no stage check. It
   follows the preamble's sections 2, 4 and 6, with its own argument step in place of section 1 (to accept `range`), and checks instead that
   the issue is closed by a merged pull request. `skills_test.sh` treats it
   like `setup` for SKILL-2.2, and `plugin_test.sh` adds `retro` to its
   list of names checked for the short form `/retro`. Decided in ADR 0011.
3. **Merge hands on to retro.** It extends ADR 0006's hand-on past the last
   stage: only after a merge this run made, never after `## Merge: blocked`,
   `## Merge: waiting` or a return to Build. ADR 0011.
4. **Unattended retro proposes; filing needs a person.** A run after an
   unattended `risk:low` merge posts one `## Retro` comment behind the
   duplicate guard and files nothing. An interactive run asks per proposal
   and files only confirmed ones, then posts the `## Retro` comment listing
   every proposal and each filed issue. ADR 0011.
5. **Upstream lessons are candidates.** A Gimli-level lesson is filed in
   schalkje/Gimli with the `lesson` label, and Gimli's Refine triages it
   rather than taking it as given. In Gimli's own repository local and
   upstream are one place: one issue. ADR 0011.
6. **Range marker.** A per-issue retro posts `## Retro`; a range retro posts
   `## Retro: range` on the newest issue of its range, naming the range. The
   next range starts after that issue; the first range is the last ten
   merged issues. Separate headings keep per-issue retros from emptying the
   range.
7. **Transcripts are summarised.** Retro finds transcripts by the issue
   number, reads only what concerns the change, and writes summaries: never
   a secret, a token, an email address or other personal data. Without
   transcripts it works from GitHub alone and says so.
8. **Two new files for retro, one skill.** `skills/retro/SKILL.md` holds
   the steps and their completion criteria, about 120 lines;
   `skills/retro/reference.md` holds the categories, the time report and the
   filing rules, read only by the steps that need them. `grilling.md` stays
   about 50 lines. Sizes are review targets, not tests.
9. **Best practices by pointer, not copy.** Gimli does not restate the
   skill authoring best practices or hard-code their limits in a test: they
   change. Retro fetches the current page when it runs and cites it in each
   `steering` proposal; when it cannot fetch it, it makes no steering
   proposal from memory. ADR 0011.
10. **Attribution (recommendation for the owner).** A credit line at the top
   of `skills/_shared/grilling.md` and `skills/retro/SKILL.md`: adapted from
   the named upstream file, Copyright (c) Matt Pocock, MIT License, with
   links. No NOTICE file: the text is rewritten, not copied.

## Where it lands

This section is the plan's Documentation entry.

- `docs/adr/0011-retro-after-merge.md` (new): decisions 2 to 5 and 9, and the
  options considered (user-invoked only, filing unattended, vendoring).
- `docs/adr/README.md`: index row for ADR 0011.
- `docs/specs/stage-skills/spec.md`: SKILL-8 modified, SKILL-8.8, SKILL-8.9
  and SKILL-11 added; header names `_shared/grilling.md`.
- `docs/specs/retro/spec.md` (new) and the index row in
  `docs/specs/README.md`.
- `docs/lifecycle.md`: a section "After Merge: retro" and how a `lesson`
  issue is triaged; the skill table gets `/gimli:retro`; the Refine
  activity names the grilling method.
- `README.md`: the Tooling map rows for `skills/_shared/grilling.md` and
  `skills/retro/SKILL.md`.
- `CLAUDE.md`: the `skills/` bullet of Repository layout names `retro`.
- `skills/_shared/grilling.md` (new), `skills/refine/SKILL.md`,
  `skills/plan/SKILL.md`, `skills/merge/SKILL.md`, `skills/retro/SKILL.md`
  and `skills/retro/reference.md` (new).
- `scripts/tests/skills_test.sh`, `scripts/tests/plugin_test.sh`: retro
  exempt from SKILL-2.2 and checked for the short form; SKILL-11.5 and
  RETRO-7.1 checks.

## Risks

- **Grilling makes Refine longer.** Rounds go on until the frontier is
  empty. Guarded by: facts are looked up, and a question with a clear
  default becomes a proposal, not a question.
- **Transcripts leak private content into GitHub.** Guarded by decision 7,
  and by the fixture run in T8 checking the posted comment.
- **Retro files noise upstream.** Guarded by decision 4 (people confirm)
  and 5 (Gimli triages).
- **Skills grow back into procedures.** Guarded by decision 8's size
  targets, T10 checking them, and retro's own steering category.
- **A test change hides a real failure.** T7 changes the exemptions only
  for `retro`, and its trial break shows the checks still fail.
