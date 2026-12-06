# Test design: skills for the Test, Evidence and Assess stages

Part of the [change folder for #74](design.md).

The cases are written by T2 from the [delta](specs/stage-skills/delta.md),
in the template's form. This file states what T2 starts from; T2 replaces
this section with the full case tables.

## Shared fixtures and conventions

- **Automated checks.** SKILL-2.1 and SKILL-2.2 are checked by
  `scripts/tests/skills_test.sh`, which reads a skills folder given as
  `SKILLS_DIR` (default `.claude/skills`), so fixture folders can be built
  in a temporary directory and removed on exit. It prints `ok SKILL-2.x: ...`
  or `FAIL SKILL-2.x: ...` per check, as `scripts/README.md` describes.
- **Runs as evidence.** Every other scenario is verified by a run of the
  skill, linked from its **Verified by** line: a comment, a stage
  transition or a transcript on GitHub.
- **Fixture issues.** Runs that need a situation this pull request does not
  have use fixture issues in Gimli, created from the work item template with
  `[Fixture]` in the title, closed without merging afterwards, as #60 and
  #61 were for ROUTE-3.
- **No CI without a new repository.** CI runs only on pull requests to
  `main`, so a fixture pull request whose base is a fixture branch has no
  CI. SKILL-3.3 to SKILL-3.5 use one; merging a fixture pull request into
  its fixture base branch makes the exception "used" for SKILL-3.4.
- **Trial break.** One fixture skill folder whose `SKILL.md` sets
  `disable-model-invocation: true` must make SKILL-2.1 print `FAIL`.

## Cases

T2 writes one section per scenario, SKILL-1.1 to SKILL-6.2. Its starting
points:

- SKILL-1.1 to 1.3, 1.9, 3.1, 4.1, 5.1: one chained run on a `risk:low`
  fixture issue, from `/build` to the end of `/assess`.
- SKILL-1.4, 1.5: an interactive `/refine` on a fixture issue, chained to
  `/plan` and `/build`.
- SKILL-1.6, 1.7: a `risk:high` fixture plan, then a reaction by the owner,
  then `/plan` again.
- SKILL-1.8, 3.2, 3.8, 3.9: fixture pull requests with a deliberately
  failing check: one whose fix is a one-line slip in a file the change
  touches (fixed in place), one whose fix needs a file outside the change
  (returned to Build), and one that cannot pass, such as a check that
  contradicts its own spec (blocked after two attempts).
- SKILL-2.1, 2.2: `skills_test.sh` on the real skills folder and on fixture
  folders: one compliant, one with the flag, one without the preamble, one
  without an expected stage.
- SKILL-2.3: `/test` on an issue at `stage:build`.
- SKILL-3.3 to 3.5: fixture pull requests against a fixture base branch.
- SKILL-3.6: a fixture branch whose `CLAUDE.md` has no `## Testing` section.
- SKILL-3.7: no reliable fixture; `not yet` with the reason, unless it
  happens in a run.
- SKILL-4.2, 4.3: fixture issues with a criterion without a proof, and a
  change with no documentation entry.
- SKILL-4.4: a fixture plan that names a screenshot.
- SKILL-5.2, 5.3: fixture issues whose diffs score above and below the Plan
  tier.
- SKILL-6.1, 6.2: `claude -p` runs of each skill, then a repeat.
