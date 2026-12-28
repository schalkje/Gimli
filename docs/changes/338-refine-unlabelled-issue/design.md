# Design: let Refine start an open issue without a stage label

Part of the [change folders](../README.md).

- **Issue:** #338, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #338, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Refine is the entry to the lifecycle, so the exception stands in step 0 of
`skills/refine/SKILL.md` and not in the shared stage check, which every stage uses.
When the issue is open and has no `stage:*` label, Refine first asks whether it is a
parent issue. If it is, it says so and stops. If not, an interactive run sets the
label with `stage.sh <n> refine "<note>"` and goes on; a non-interactive run says
what is missing and stops. In every other case the stage check stays as it is.

## Decisions

1. **What a parent issue is.** It has sub-issues, or its newest `Stage:` comment by
   someone with a role moves it to `parent`. Both are read with a command, not
   judged from the text:

   ```sh
   gh api "repos/{owner}/{repo}/issues/<n>" --jq 'if .pull_request then "pull request" else .sub_issues_summary.total end'
   "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
   ```

   A failed read, or a count that is missing, is never "no parent": Refine says so and
   stops. It does the same on the number of a pull request, which has neither sign and
   which `gh issue view` reads as an open issue.
2. **A body that calls itself a parent issue** counts too, when neither command
   shows it: a roadmap without children yet has no other sign.
3. **The note:** `Started by /gimli:refine: the issue had no stage label.`
4. **Before the lesson question.** Step 0 comes before step 0a, so a declined lesson
   is closed from `stage:refine`, as now.
5. **A non-interactive run changes nothing.** It moves no stage in any case, and
   without the label `/gimli:refine` has not started the issue.

## Where it lands

- `skills/refine/SKILL.md`: step 0 and the report.
- `docs/specs/stage-skills/spec.md`: SKILL-2.4 and SKILL-2.5.
- `docs/lifecycle.md`, section Idea: the row on the label.
- `scripts/tests/skills_test.sh`: text checks.

## Risks

- **A parent issue becomes a work item.** Three signs are checked and a failed read
  stops the run. The move is in the audit trail, and `stage.sh <n> parent` undoes it.
