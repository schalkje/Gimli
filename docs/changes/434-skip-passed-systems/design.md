# Design: Leave out the systems that already passed

Part of the [change folders](../README.md).

- **Issue:** #434, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #434, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

Marking a pull request ready starts a run of `ci.yml` on the same commit
([#268](../268-macos-when-ready/design.md)). It repeated Linux and Windows, which the
draft's run had just passed. Now a first job, `systems`, asks GitHub which `trace` jobs
ran on this head commit and hands the matrix only the systems without a pass.

## Decisions

1. **The choice is a script,** `scripts/ci-systems.sh`, so that it has tests. It prints
   the JSON list for the matrix. The workflow only calls it.
2. **When it chooses.** Only for a `pull_request` event of a pull request that is ready.
   A draft gets Linux and Windows, a push to `main` all three, as today, without a read.
3. **What leaves a system out.** The `pull_request` runs of this workflow on this head
   commit have a job of that system, and every such job has the result `success`. One
   failed, cancelled, skipped or unfinished job keeps the system in.
4. **What cannot be read keeps all three:** a failed call, an answer that breaks off, a
   job it does not know. The job itself never fails for it, and prints why.
5. **Rights.** `actions: read` for the job `systems` alone, beside `contents: read`. The
   token is given to that one step.
6. **`since-ready` waits for the end.** Between the end of `systems` and the start of
   the others, every check in the list is green and macOS is not there yet. So a yes
   now needs every run since the mark to be `completed`. For a project whose CI
   listens, this only delays a yes that pending checks blocked already.
7. **All systems can be left out,** when a pull request was ready, a draft and ready
   again on one commit. The `trace` job is then skipped, as an empty matrix is an error.
8. **A pass counts for 24 hours.** A run tests the head merged with `main` as it was
   when the run was created. So a system is only left out for a pass in a run of the
   last 24 hours, and a draft that waited longer runs all three. Within the 24 hours a
   move of `main` is not counted, as it is not counted between the ready run and the
   merge. The run on `main` tests the result. Counting only while `main` stands still
   would skip almost nothing on a busy day.
9. **Setup's `ci.yml` stays as it is.** It has no draft rule, so it repeats nothing.
10. **The job `systems` proves no test.** It passes in every run, so for a check that
   never ran it is not enough as the passed job of that run
   ([SKILL-3.18](../../specs/stage-skills/spec.md)); a check that runs the tests must
   have passed too.
11. **Each system needs a check of its own.** When `merge-check.sh` sees the job that
   chooses, each of the three `trace (<system>)` must be among the checks. A run whose
   job `systems` failed, or that was cancelled before its matrix, leaves a system
   without a check, and nothing is red. A draft's check is `Gimli systems (draft)`, another
   name than that of a ready one, `Gimli systems`:
   GitHub shows one check per name, the newest, so a draft's run that starts late would
   hide the failed job of a ready one.
12. **The checks of the job have a name that only Gimli's CI has.** `merge-check.sh` and
   `ci.sh` also run in other projects, and one with a job of its own called `systems`
   must be judged as before.
13. **No ADR.** [ADR 0013](../../adr/0013-ci-proves-what-ci-runs.md) says that CI
    proves what CI runs; which run it was does not matter there.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: Test and Review, on what the ready run runs.
- `scripts/README.md`: `ci-systems.sh`, `since-ready`, and the test.
- `docs/architecture/README.md` and `CLAUDE.md`: the script in the lists.
- `docs/workflow-dependencies.md`: the right `actions: read`.
- `.github/workflows/ci.yml` with its header comment, `scripts/ci-systems.sh` (new),
  `scripts/ci.sh`, and their tests.

## Risks

- **A change merges without a system.** Two sides guard it: the script leaves a system
  out only for a pass on the exact commit, and `since-ready` wants the runs finished.
- **The first job is slow to start.** It runs on Linux, whose machines start in
  seconds, and saves the 8 to 13 minutes of Windows.
