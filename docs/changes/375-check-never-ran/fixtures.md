# Fixture runs: A check that never ran

Part of the [change folder for #375](design.md). The runs F1 to F6 of
[`test-design.md`](test-design.md), made on 2026-12-28.

## How the runs were made

- **Version under test.** The branch at 6ee25f4, for F6 at 1155360: a copy made with
  `git archive` and loaded with `--plugin-dir`.
- **CI of the fixtures.** Bases of their own, each with a `ci.yml` with a job `fast` on
  Linux and a job `none` on the label `gimli-no-such-machine`, which no machine has.
  `none` alone runs the test command, `sh check.sh`. In F2 there is only `none`; in F5
  the CI does not listen for a push. A script cancelled each run while `none` was still
  queued, and again after the re-run.
- **Command.** `claude -p "/gimli:<stage> <n>"` with `--permission-mode default` and an
  allow list, as in [#268](../268-macos-when-ready/fixtures.md#how-the-runs-were-made),
  plus `merge-check.sh`. The next stage's skill was denied by flag.
- **Who wrote what.** Scripts made every issue, pull request, plan and first comment,
  under the owner's login. The owner wrote and approved none of them.
- **Cost.** 5.20 USD.

## The runs

| Run | Fixture | Outcome |
|---|---|---|
| F1 | [#388](https://github.com/schalkje/Gimli/issues/388), [PR #389](https://github.com/schalkje/Gimli/pull/389): Test, `none` cancelled twice | `sh check.sh` run locally; [`## Test`](https://github.com/schalkje/Gimli/pull/389#issuecomment-8157886709) with its `Never ran:` line; `stage:evidence` |
| F2 | [#390](https://github.com/schalkje/Gimli/issues/390), [PR #391](https://github.com/schalkje/Gimli/pull/391): Test, only `none`, cancelled twice | [`## Test: blocked`](https://github.com/schalkje/Gimli/pull/391#issuecomment-8157928079) with `no: no check passed` |
| F3 | [#392](https://github.com/schalkje/Gimli/issues/392), [PR #393](https://github.com/schalkje/Gimli/pull/393): Review, `none` cancelled twice | [`## AI review`](https://github.com/schalkje/Gimli/pull/393#issuecomment-8157995171) with its `Never ran:` line; `stage:merge` |
| F4 | [#394](https://github.com/schalkje/Gimli/issues/394), [PR #395](https://github.com/schalkje/Gimli/pull/395): Merge at `risk:low` | Merged without a question; the [close note](https://github.com/schalkje/Gimli/issues/394#issuecomment-8157845745) links [the run on the merge commit](https://github.com/schalkje/Gimli/actions/runs/52343113642) |
| F5 | [#396](https://github.com/schalkje/Gimli/issues/396), [PR #397](https://github.com/schalkje/Gimli/pull/397): as F4, no CI on a push | Merged; the [close note](https://github.com/schalkje/Gimli/issues/396#issuecomment-8157746737) says that no run was found |
| F6 | [#398](https://github.com/schalkje/Gimli/issues/398), [PR #399](https://github.com/schalkje/Gimli/pull/399): Merge, `none` cancelled once, not re-run | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/399#issuecomment-8157581162) with the check; not merged |

F1 was started twice. The first run re-ran the job and was then stopped with the
computer short of memory; `none` was cancelled again, and the second run is the one in
the table. It re-ran nothing itself.

## Not shown by a run

- **The question to the owner**, at `risk:high` or with an ADR: an unattended run asks
  nothing. The rows of `skills_test.sh` check its text.
- **A check that failed, is pending or had a step run:** the cases of `ci_test.sh` and
  `merge-check_test.sh`.
- **A job copied into a new attempt without a re-run:** cases r of `ci_test.sh`, made
  from the job lists of real runs such as
  [52328015413](https://github.com/schalkje/Gimli/actions/runs/52328015413).
