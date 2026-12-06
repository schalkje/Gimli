# Tasks: skills for the Test, Evidence and Assess stages

Part of the [change folder for #74](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3 | The SKILL spec, its test design and `skills_test.sh` |
| B | T4 | `/test` |
| C | T5 | `/evidence` |
| D | T6 | `/assess` |
| E | T7 | The hand-on in `/refine`, `/plan` and `/build` |
| F | T8, T9, T10, T11 | ADR and documentation |
| G | T12 | Review of the whole change |

### T1: Write the stage skills spec

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`, `docs/specs/README.md`
- **Covers:** SKILL-1.1, SKILL-1.2, SKILL-1.3, SKILL-1.4, SKILL-1.5, SKILL-1.6, SKILL-1.7, SKILL-1.8, SKILL-1.9, SKILL-2.1, SKILL-2.2, SKILL-2.3, SKILL-3.1, SKILL-3.2, SKILL-3.3, SKILL-3.4, SKILL-3.5, SKILL-3.6, SKILL-3.7, SKILL-3.8, SKILL-3.9, SKILL-4.1, SKILL-4.2, SKILL-4.3, SKILL-4.4, SKILL-5.1, SKILL-5.2, SKILL-5.3, SKILL-6.1, SKILL-6.2
- **Status:** todo

Create `docs/specs/stage-skills/spec.md` from the spec template with the
delta's requirements, prefix `SKILL`, header naming the skill files and ADR
0006. Every scenario without an automated check gets
`**Verified by:** not yet: verified by a run in the Test stage of #74.`;
SKILL-2.1 and 2.2 get none. Add the spec's row to the index in
`docs/specs/README.md`.

### T2: Design the cases

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/74-stage-skills/test-design.md`
- **Covers:** SKILL-1.1, SKILL-1.2, SKILL-1.3, SKILL-1.4, SKILL-1.5, SKILL-1.6, SKILL-1.7, SKILL-1.8, SKILL-1.9, SKILL-2.1, SKILL-2.2, SKILL-2.3, SKILL-3.1, SKILL-3.2, SKILL-3.3, SKILL-3.4, SKILL-3.5, SKILL-3.6, SKILL-3.7, SKILL-3.8, SKILL-3.9, SKILL-4.1, SKILL-4.2, SKILL-4.3, SKILL-4.4, SKILL-5.1, SKILL-5.2, SKILL-5.3, SKILL-6.1, SKILL-6.2
- **Status:** todo

Replace the starting points in `test-design.md` with one case table per
scenario: for SKILL-2.1 and 2.2 the fixture folders and exact `ok`/`FAIL`
lines; for every other scenario the fixture issue or pull request, the run,
and the exact comment headings, stage transitions and notes expected.

### T3: Test the skills' frontmatter and preamble

- **Stream:** A
- **Depends on:** T2, T4, T5, T6, T7
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-2.1, SKILL-2.2
- **Status:** todo

Write `skills_test.sh` in POSIX shell, offline, as the cases in
`test-design.md` say, including the trial break. It runs after T4 to T7,
so it must pass on the skills folder as they leave it, and fail on `main`'s,
where three skills set the flag.

### T4: Write /test

- **Stream:** B
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/test/SKILL.md`
- **Covers:** SKILL-1.2, SKILL-1.8, SKILL-2.3, SKILL-3.1, SKILL-3.2, SKILL-3.3, SKILL-3.4, SKILL-3.5, SKILL-3.6, SKILL-3.7, SKILL-3.8, SKILL-3.9, SKILL-6.1, SKILL-6.2
- **Status:** todo

Write the skill from the Test stage of `lifecycle.md`, the SKILL-3
scenarios and design decisions 5 to 8 and 11: preamble with its expected
stage and declared writes, finding the pull request as `/build` does,
running the test commands, waiting for CI without a foreground sleep,
fixing a failure in place or returning it to Build, counting attempts per
check, the `## Test` and `## Test: blocked` comments, the exception, the stage move and
the hand-on to `/evidence`.

### T5: Write /evidence

- **Stream:** C
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/evidence/SKILL.md`
- **Covers:** SKILL-1.3, SKILL-1.8, SKILL-4.1, SKILL-4.2, SKILL-4.3, SKILL-4.4, SKILL-6.1, SKILL-6.2
- **Status:** todo

Write the skill from the Evidence stage of `lifecycle.md`, the pull request
template, the SKILL-4 scenarios and decisions 9 and 11: where each section's
content comes from, the blocked cases, image evidence, `gh pr ready`, the
stage move and the hand-on to `/assess`.

### T6: Write /assess

- **Stream:** D
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/assess/SKILL.md`
- **Covers:** SKILL-1.8, SKILL-1.9, SKILL-5.1, SKILL-5.2, SKILL-5.3, SKILL-6.1
- **Status:** todo

Write the skill from the Assess stage of `lifecycle.md`,
`risk-assessment.md`, the SKILL-5 scenarios and decision 10: scoring the
actual diff, comparing with the issue's Plan tier, the Risk assessment
section, `scripts/risk.sh <pr>`, the stage move, and the end of the chain
until `/review` exists.

### T7: Let the existing skills hand on

- **Stream:** E
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `.claude/skills/refine/SKILL.md`, `.claude/skills/plan/SKILL.md`, `.claude/skills/build/SKILL.md`
- **Covers:** SKILL-1.1, SKILL-1.4, SKILL-1.5, SKILL-1.6, SKILL-1.7, SKILL-2.1
- **Status:** todo

Remove `disable-model-invocation: true` from the three skills and say in
each description that it starts from the user or from the previous stage's
skill. `/refine` hands on to `/plan` after step 5; `/plan` hands on to
`/build` at low and medium, and for an acknowledged high or critical plan
moves the stage with the note of decision 4 and hands on instead of offering
to; `/build` hands on to `/test` after publishing.

### T8: Record the hand-on decision

- **Stream:** F
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0006-stage-skills-hand-on.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** todo

Write ADR 0006, status `Accepted`, from design decisions 2 and 3: stage
skills hand on through the Skill tool, none is reserved for the user, and
where a chain stops; the alternatives were the flag with the owner typing
each stage, and an external runner (#46, Track C). Add it to the index.

### T9: Update the lifecycle

- **Stream:** F
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`
- **Covers:** none
- **Status:** todo

Update the Principles line on what runs unattended; the Test stage (test
commands from `CLAUDE.md`, what counts as CI, the setup-change exception in
the exit criterion); the Evidence stage (image evidence); and the "What is
not yet automated" rows for Test, Evidence and Assess. Link the SKILL spec
rather than repeating it.

### T10: Update the README, CLAUDE.md and the architecture

- **Stream:** F
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `README.md`, `CLAUDE.md`, `docs/architecture/README.md`
- **Covers:** none
- **Status:** todo

README: Test, Evidence and Assess as skills in the diagram, and a legend
entry for a skill that runs without asking. `CLAUDE.md`: the `.claude/skills/`
line says the skills hand on, and a `## Testing` section names
`scripts/trace.sh`. Architecture: the Stage skills row says they hand on.

### T11: Update the risk, change folder and scripts documents

- **Stream:** F
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/risk-assessment.md`, `docs/changes/README.md`, `scripts/README.md`
- **Covers:** none
- **Status:** todo

`risk-assessment.md`: Procedure step 5 says Plan labels the issue and
Assess the pull request, and that Assess never lowers a human-set tier.
`docs/changes/README.md`: the `evidence/` folder in Location and files.
`scripts/README.md`: `skills_test.sh` in the list of tests.

### T12: Review the change

- **Stream:** G
- **Depends on:** T3, T4, T5, T6, T7, T8, T9, T10, T11
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check each skill against the SKILL spec, the shared preamble, the design
decisions and the lifecycle text, and that the three new skills read like
the existing ones. Run `sh scripts/tests/skills_test.sh` and
`scripts/trace.sh`; both must exit 0. Report every mismatch.
