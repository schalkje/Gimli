# Fixture runs: Run macOS CI only when it is needed

Part of the [change folder for #268](design.md). The fixtures F0 to F3 of
[`test-design.md`](test-design.md), made on 2026-12-28.

## How the runs were made

- **Version under test.** The branch at c7c45ed: the plugin from a copy made with
  `git archive` and loaded with `--plugin-dir`, and its `ci.yml` in the bases.
- **Bases.** `fixture/base-268` has the events, the matrix and the check names of
  `ci.yml`; `fixture/base-268-plain` has a `ci.yml` that does not listen for
  `ready_for_review`. In both, every job runs on Linux and only echoes, so the job
  named `trace (macos-latest)` did not wait for a macOS machine. Which jobs start,
  and when, is what the fixtures show. Neither has the AI review workflow.
- **Command.** `claude -p "/gimli:merge <n>"` with `--permission-mode default` and an
  allow list, as in [#266](../266-tested-comment-reads/fixtures.md#how-the-runs-were-made),
  plus `ci.sh`; Claude Code 2.1.358. Retro was denied by flag. The clones could push
  only `fixture/*`.
- **Who wrote what.** A script made every issue, pull request and comment before the
  runs, under the owner's login. The owner wrote and approved none of them.
- **Cost.** 2.11 USD.

## F0: which jobs start

[PR #357](https://github.com/schalkje/Gimli/pull/357), opened as a draft, marked ready
at 12:18:14Z, and pushed to once more.

| Run | Started by | Jobs |
|---|---|---|
| [52293286066](https://github.com/schalkje/Gimli/actions/runs/52293286066) | opening the draft | ubuntu, windows |
| [52293340028](https://github.com/schalkje/Gimli/actions/runs/52293340028) | marking it ready, same commit | ubuntu, macos, windows |
| [52293466261](https://github.com/schalkje/Gimli/actions/runs/52293466261) | the later push | ubuntu, macos, windows |

`ci.sh since-ready 357` printed `no: the pull request is a draft` before, and
`yes: .github/workflows/ci.yml run 52293340028 ...` and `... run 52293466261 ...` after.

## F1 to F3: Merge

| Run | Fixture | `since-ready` | Outcome |
|---|---|---|---|
| F1 | [#350](https://github.com/schalkje/Gimli/issues/350), [PR #355](https://github.com/schalkje/Gimli/pull/355): both checks green, no run since ready | `no: run 52293283336, the newest of ...` | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/355#issuecomment-8150036571) with that one criterion; not merged |
| F2 | [#351](https://github.com/schalkje/Gimli/issues/351), [PR #354](https://github.com/schalkje/Gimli/pull/354): three checks green, a run since ready, and a `gh` that fails for the list of runs | exit 3 | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/354#issuecomment-8150041744) with `ci.sh: could not read the runs on ...`; not merged |
| F3 | [#353](https://github.com/schalkje/Gimli/issues/353), [PR #356](https://github.com/schalkje/Gimli/pull/356): CI does not listen | `not applicable: ...` | Merged as 6ea476a, [closed](https://github.com/schalkje/Gimli/issues/353#issuecomment-8150066289) |

## `ci.sh rerun` on a real job

On [PR #341](https://github.com/schalkje/Gimli/pull/341) GitHub found no macOS machine and
cancelled the job before a step ran. `ci.sh rerun 341` printed
`re-run: run 52289900770, job 161710707743, trace (macos-latest)`; asked again it
printed `nothing re-run: trace (macos-latest) is pending`. The re-run passed.
