# Design: Test uses CI's result

Part of the [change folders](../README.md).

- **Issue:** #220, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #220, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

The rule that says whether CI runs a test command is written once, as section
7, "Test commands and CI", of
[`skills/_shared/preamble.md`](../../../skills/_shared/preamble.md).
`/gimli:test` and `/gimli:review` cite it instead of running every command
locally. Commands that CI does not run, and projects without CI, keep the
present behaviour.

## Decisions

1. **CI proves what CI runs.** A test command that a CI job ran on the pull
   request's head commit is not run locally. [ADR 0012](../../adr/0012-ci-proves-what-ci-runs.md)
   records the choice and the alternatives.
2. **Two signs, not one.** CI covers a command only when (a) a step of a
   workflow job runs it on the change's code, with nothing that hides its exit
   status, and (b) that
   job passed on the head commit and its log shows the command ran. The log is
   needed because the CI workflow Gimli gives to projects passes without
   running a test while a project has no tests folder. Output that shows a
   failure is no proof, whatever the job's result.
3. **The same command.** An interpreter in front (`sh scripts/trace.sh`) or
   another path to the same script (`sh .gimli/scripts/trace.sh`) is the same
   command, unless the change edits one of them. Other or fewer arguments, a part of the suite, or the same text run
   in another folder is not.
4. **When unclear, run it locally.** That is the present behaviour, so a
   wrong guess costs time, not proof.
5. **No waiting twice.** Commands without sign (a) run locally while CI runs.
   Commands with sign (a) wait for CI, and run locally only if their job was
   skipped, or passed without showing in its log that the command ran. A
   failed job is a failing check, and a cancelled one blocks, both as now.
6. **Fixes made in Test or Review are pushed first.** CI then proves the
   covered commands. The skill may first run one affected test file locally as
   a quick check; that is not the proof. Commands CI does not cover run as
   now: in Test again after the push, in Review before it.
7. **A pushed Review fix that fails in CI returns to Build.** The commit stays
   on the branch, because force pushes are forbidden; the note names it, and
   Build repairs it or reverts it with a new commit. Review starts its next
   round while CI runs, but pushes nothing more and finishes nothing until CI
   has finished.

## Where it lands

- `docs/specs/stage-skills/spec.md`: SKILL-3, SKILL-3.1 and SKILL-3.2
  changed; SKILL-3.10, 3.11, 3.12 and SKILL-7.9 added.
- `docs/adr/0012-ci-proves-what-ci-runs.md` (new) and its row in
  `docs/adr/README.md`.
- `docs/lifecycle.md`: the Test stage's Activity and Exit, and the Review
  stage's Activity.
- `README.md`: the Test row of the stage table.
- `docs/installing.md`, `skills/setup/SKILL.md` and `CLAUDE.md`: what the
  `## Testing` section is for.
- `docs/changes/README.md`: this folder's row in the index.
- `skills/_shared/preamble.md` (decisions 2 to 5), `skills/test/SKILL.md`,
  `skills/review/SKILL.md` (decisions 6 and 7), `skills/evidence/SKILL.md`
  (the Test output section names where each command ran).
- `scripts/tests/skills_test.sh`: the check for SKILL-3.12.

## Risks

- A command is taken as covered when it is not. Decision 2 asks for two
  signs, decision 4 falls back to a local run, and T6 tries the rule on
  workflows that look right but do not run the command.
- A fault that shows only on the owner's machine is no longer found in Test.
  Accepted in Refine.
- The session that runs Test on this change loads the skill from `main`,
  which still has the old rule. It must read `skills/test/SKILL.md` and the
  preamble from the change's worktree instead, so that the `## Test` comment
  proves the new rule.
