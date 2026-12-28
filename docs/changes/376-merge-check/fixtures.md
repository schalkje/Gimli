# Fixture runs: One script that reads the criteria of Merge

Part of the [change folder for #376](design.md), made on 2026-12-28.

## How the runs were made

- **Version under test.** The branch at 51a4977, for R4 at fb7a260 and for
  R5 at d5ec8c4: a copy made with `git archive` and
  loaded with `--plugin-dir`.
- **Fixtures.** Made with `scripts/tests/merge_fixture.sh`, each with a base of its
  own that has no workflows. "CI: met" therefore means that no check was reported.
- **Command.** `claude -p "/gimli:merge <n>"` with `--permission-mode default` and an
  allow list, as in [#268](../268-macos-when-ready/fixtures.md#how-the-runs-were-made),
  plus `merge-check.sh`. Retro, Build and Review were denied by flag.
- **Who wrote what.** A script made every issue, pull request and comment before the
  runs, under the owner's login. The owner wrote and approved none of them.
- **Cost.** 3.49 USD.

## The runs

| Run | Fixture | Outcome |
|---|---|---|
| R1 | [#382](https://github.com/schalkje/Gimli/issues/382), [PR #383](https://github.com/schalkje/Gimli/pull/383), `risk:low`: every criterion met | The script ran twice, at step 2 and right before the merge. Merged as 1a7aef9 into its fixture base, issue closed |
| R2 | [#384](https://github.com/schalkje/Gimli/issues/384), [PR #385](https://github.com/schalkje/Gimli/pull/385), `risk:medium`: no `risk:*` label on the pull request, and a commit after the review | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/385#issuecomment-8156912935) with both lines as the script prints them; not merged |
| R3 | [#386](https://github.com/schalkje/Gimli/issues/386), [PR #387](https://github.com/schalkje/Gimli/pull/387), `risk:low`, raised to `risk:high` between the two checks | Met at the first check. The second gave the missing local review: [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/387#issuecomment-8156882047); not merged |
| R4 | [#400](https://github.com/schalkje/Gimli/issues/400), [PR #401](https://github.com/schalkje/Gimli/pull/401), `risk:low`: an objection posted during the second check | Every criterion met twice. The last read of the objections found it: [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/401#issuecomment-8157677224); not merged |
| R5 | [#402](https://github.com/schalkje/Gimli/issues/402), [PR #403](https://github.com/schalkje/Gimli/pull/403), `risk:medium`: an objection and the comment that withdraws it | One [`Standing approval:`](https://github.com/schalkje/Gimli/pull/403#issuecomment-8158023759); the last read differed only by that comment. Merged as 6dfaa36 into its fixture base, issue closed |

For R3 the copy of the plugin had a wrapper around `merge-check.sh` that added the
label before the second call, and for R4 one that posted the objection, under the owner's
login, after the second call; the script itself was unchanged.

Not run as a fixture: a read that fails. The cases of
`scripts/tests/merge-check_test.sh` prove it.
