# Design: Run macOS CI only when it is needed

Part of the [change folders](../README.md).

- **Issue:** #268, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #268, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

`.github/workflows/ci.yml` chooses its systems by event: Linux and Windows for a
draft pull request, and macOS too for one that is ready and for `main`. It also
listens for `ready_for_review`, so marking a pull request ready starts a run on
the same commit.

A new script, `scripts/ci.sh`, answers the two questions the stages then have:

- `ci.sh since-ready <pr>`: did CI start on the head commit since the pull request
  was last marked ready? It reads the pull request's timeline, the workflow files
  at the head commit and at the base branch, and the runs of the head commit. Both,
  because GitHub runs the files of the two merged: a pull request that is behind
  its base runs the base's version.
- `ci.sh rerun <pr>`: re-run each cancelled job that never started, once per run on
  a head commit. This is the rule of SKILL-3.13, moved out of the Test skill. The
  draft's run and the one that marking ready starts are two runs on one commit.

Test uses `rerun` on the draft. Review waits for `since-ready`, then for the
checks, and uses `rerun` as well. Merge blocks when `since-ready` says no.

## Decisions

1. **All three systems when ready, not macOS alone.** One matrix and one run that
   proves the head commit; it repeats Linux and Windows, about six minutes that
   Review spends reviewing anyway. The issue decided this.
2. **Only for a project that asks for it.** A project none of whose workflows
   listens for `ready_for_review` gets "yes" from `since-ready`, so Merge does not
   change for it. The setup template stays as it is.
3. **A failed read is never "yes".** The script exits 3, and Merge blocks, as for
   `comments.sh` ([ADR 0014](../../adr/0014-scripts-decide-skills-judge.md)).
4. **Marked ready, a draft again, ready again:** the last time counts. A pull
   request that was never a draft counts from when it was opened.
5. **When GitHub's macOS machines never come,** the re-run is used once, and then
   Review blocks for the owner, as Test does now.
6. **No ADR.** [ADR 0013](../../adr/0013-ci-proves-what-ci-runs.md) stays: one
   matrix leg proves a command for Test, and Merge still needs every check green.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: Test, Review and Merge, on when macOS runs.
- `scripts/README.md`: section `ci.sh` and its test.
- `docs/architecture/README.md`: the row on the scripts.
- `docs/workflow-dependencies.md`: when `ci.yml` runs which system, if it says so.
- `docs/changes/README.md`: the index row.
- `.github/workflows/ci.yml`: the events and the matrix, with its header comment.
- `scripts/ci.sh`, `scripts/tests/ci_test.sh`: new.
- `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `skills/review/SKILL.md`,
  `skills/merge/SKILL.md`, `scripts/tests/skills_test.sh`.

## Risks

- **No listening workflow starts a run,** such as by a filter on `paths` or
  `branches`. The answer stays "no", and Review and Merge block: no run is never
  read as a yes. The owner merges such a pull request by hand.
- **A change merges without macOS.** Merge asks `since-ready`, a green check list
  alone is not enough, and a failed read blocks. The script's test has a case for
  each answer.
- **Review reads the draft's checks before the new run is listed.** It waits for
  `since-ready` first.
- **A push just before marking ready.** Its run, with the draft's two systems, can
  start after the ready one and would cancel it. So `ci.yml` gives a draft's runs a
  concurrency group of their own. The ready run then goes on, and
  `since-ready` says no while a run since the mark has no job, also a
  cancelled one, which a re-run clears. One limit is left:
  while GitHub has not even created the ready run, the late one looks like it. That
  matters only when GitHub delays the ready run longer than the whole CI and the AI
  review take. A project with its own `ci.yml` needs the same.
- **A macOS problem is found later, in Review.** Accepted by the issue: the fix
  goes through Build, and the next push while ready runs macOS too.
