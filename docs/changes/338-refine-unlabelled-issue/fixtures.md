# Fixture runs: let Refine start an open issue without a stage label

Part of the [change folder for #338](design.md). The runs of
[`test-design.md`](test-design.md), made on 2026-12-28.

## How the runs were made

- **Version under test.** The plugin at f5b3c4e, and at 25fb393 for runs 1, 5 and 9,
  from a copy made with `git archive` and loaded with `--plugin-dir`. Runs 1 and 5
  were made at both, because 25fb393 changed the command that finds a parent issue.
- **Command.** `claude -p` with `--permission-mode default` and an allow list for `gh`,
  `git` and Gimli's scripts; Claude Code 2.1.358. Plan was denied by flag.
- **Fixtures.** Made by a script under the owner's login, and closed as not planned
  afterwards. State, labels, body and comments were compared before and after.
- **Cost.** 4.15 USD.

## Runs

| Run | Fixture | Outcome |
|---|---|---|
| 1 | [#370](https://github.com/schalkje/Gimli/issues/370), first [#361](https://github.com/schalkje/Gimli/issues/361): no label, interactive | [`Stage: none → refine`](https://github.com/schalkje/Gimli/issues/370#issuecomment-8150510193) with the note; then the gap report and a question about the work, none about the label |
| 2 | [#362](https://github.com/schalkje/Gimli/issues/362): no label, non-interactive | Unchanged; says the label is missing |
| 3 | [#364](https://github.com/schalkje/Gimli/issues/364): closed | Unchanged; says it is closed |
| 4 | [#363](https://github.com/schalkje/Gimli/issues/363): `stage:build` | Unchanged; says Refine expects `stage:refine` |
| 5 | [#371](https://github.com/schalkje/Gimli/issues/371), first [#366](https://github.com/schalkje/Gimli/issues/366): one sub-issue | Unchanged; says it is a parent issue |
| 6 | [#365](https://github.com/schalkje/Gimli/issues/365): `Stage: refine → parent` | Unchanged; says it is a parent issue |
| 7 | [#369](https://github.com/schalkje/Gimli/issues/369): the body says so | Unchanged; says it is a parent issue |
| 8 | [#368](https://github.com/schalkje/Gimli/issues/368): the sub-issue read denied | Unchanged; names the failed read |
| 9 | [PR #358](https://github.com/schalkje/Gimli/pull/358): the number of a pull request | Unchanged; says it is a pull request, not an issue |

The interactive runs are `claude -p` told that the session is interactive. The
hand-on to Plan was not seen, because no answer followed the question.
