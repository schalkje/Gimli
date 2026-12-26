# Tasks: Test uses CI's result

Part of the [change folder for #220](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3, T4, T6 | The spec, the skills, their check and the trial of the rule |
| B | T5 | The documents |

### T1: Test design for the CI rule

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/220-test-uses-ci/test-design.md`
- **Covers:** SKILL-3.1, SKILL-3.2, SKILL-3.10, SKILL-3.11, SKILL-3.12, SKILL-7.9
- **Status:** done

Write the cases for the SKILL-3.12 check in `skills_test.sh`, and the trial
cases for T6: small workflows and job results, each with the expected answer
"CI covers it" or "run it locally". Include at least: the exact command; `sh`
in front; `.gimli/` in the path; a linter only; fewer arguments; `|| true`;
`continue-on-error`; a skipped job; a job that passes with a notice and never
runs the command; a cancelled job. For the scenarios only a real run can show,
say where their Verified by line points.

### T2: Apply the stage-skills delta

- **Stream:** A
- **Depends on:** T1
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-3.1, SKILL-3.2, SKILL-3.10, SKILL-3.11, SKILL-3.12, SKILL-7.9
- **Status:** done

Apply the delta to the living spec. SKILL-3.10 is verified by this change's
own pull request, whose `## Test` comment follows the new rule. SKILL-3.11 and
SKILL-7.9 are `not yet`, with the reason and, for 3.11, a mention of the trial
in `evidence/rule-trial.md`. SKILL-3.12 has an automated check and needs no
such line.

### T3: The rule in the skills

- **Stream:** A
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `skills/review/SKILL.md`, `skills/evidence/SKILL.md`
- **Covers:** SKILL-3.1, SKILL-3.2, SKILL-3.10, SKILL-3.11, SKILL-3.12, SKILL-7.9
- **Status:** todo

Add section 7, "Test commands and CI", to the preamble (decisions 2 to 5).
Change `/gimli:test`: its introduction and description, steps 3, 4, 6 and 7,
with the `trace.sh` lines read from the log of a CI job it names. Change step
5 of `/gimli:review` (decisions 6 and 7), and the Test output rule of
`/gimli:evidence`. The setup-change exception stays as it is.

### T4: Check that Test and Review cite the rule

- **Stream:** A
- **Depends on:** T3
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-3.12
- **Status:** todo

Add the SKILL-3.12 check in the style of SKILL-9.5, with fixtures that show it
rejects a skill without the citation and a preamble without the section.

### T5: Documents and ADR 0012

- **Stream:** B
- **Depends on:** T2
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0012-ci-proves-what-ci-runs.md`, `docs/adr/README.md`, `docs/lifecycle.md`, `docs/installing.md`, `README.md`, `CLAUDE.md`, `skills/setup/SKILL.md`
- **Covers:** none
- **Status:** done

Write the ADR and its index row, and change the documents named in the
design's "Where it lands". The Gimli block in `CLAUDE.md` is not touched.

### T6: Try the rule and check the whole

- **Stream:** A
- **Depends on:** T3, T4, T5
- **Kind:** review
- **Complexity:** medium
- **Owns:** `docs/changes/220-test-uses-ci/evidence/rule-trial.md`
- **Covers:** SKILL-3.11, SKILL-7.9
- **Status:** todo

Give the preamble's section 7 and T1's trial cases, without their expected
answers, to be judged one by one, then compare with the expected answers.
Search the repository for text that still requires a full local run when CI
covers it. Run `sh scripts/tests/skills_test.sh` and
`sh scripts/tests/plugin_test.sh`. The agent reports; Build writes
`rule-trial.md` from the report, since a review agent changes no files.
