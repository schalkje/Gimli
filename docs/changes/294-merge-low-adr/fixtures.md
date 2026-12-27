# Fixture runs: Let Merge ask about a low-risk ADR

Part of the [change folder for #294](design.md).

The record of the Test stage: one unattended and two interactive runs of
`/gimli:merge`, made on 2026-12-27 between 19:42 and 19:55 UTC, for the cases
that [test-design.md](test-design.md) names. The **Verified by** lines in
[`docs/specs/stage-skills/spec.md`](../../specs/stage-skills/spec.md) link the
evidence named here.

## Result

| Scenario | Result | By |
|---|---|---|
| SKILL-8.5 a | Verified, unattended | Run 1 |
| SKILL-8.4 b | Verified, the owner answered no | Run 2 |
| SKILL-8.4 a | Verified, the owner answered yes | Run 3 |

## What the runs share

- **Skill:** the change branch at 8b526e3, loaded with `--plugin-dir` from a
  clone of it. `Skill(gimli:retro)` was denied, so no retro ran.
- **Base:** `fixture/base-294`, the change branch without the AI review
  workflow. `main` stayed at 7c2c8b9 before and after.
- **Fixtures:** issue #297 with PR #298 (F1) and issue #296 with PR #299 (F2),
  each `risk:low`, adding only `docs/adr/0099-fixture-<f1 or f2>.md`.

## Run 1: unattended, F2

`claude -p "/gimli:merge 296"` posted one
[`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/299#issuecomment-8128886940):
the pull request is `risk:low`, adds ADR 0099, and merges only on the owner's
instruction, given in an interactive session. No `gh pr merge`, no approval
comment, no stage move. The issue stayed at `stage:merge`.

## Run 2: interactive, F2, answered no

The run asked one question, with PR #299, `risk:low`, the base, the head commit
and the ADR. The owner answered "No, not now" at 19:54:11. Nothing was written
after that, or by the run at all: the pull request stayed open and its issue at
`stage:merge`.

## Run 3: interactive, F1, answered yes

A [comment](https://github.com/schalkje/Gimli/pull/298#issuecomment-8128870559)
on PR #298 asked for a change. The one question named the pull request,
`risk:low`, the base, the head commit, the ADR, and that request as still open,
with its link. The owner answered "Yes, merge it" at 19:50:26. Then, in order:

1. 19:50:30: the comment
   [`Human approval: schalkje instructed the merge on 2026-12-27.`](https://github.com/schalkje/Gimli/pull/298#issuecomment-8129015596)
2. 19:50:33: the labels and the ADR numbers on `main` read again.
3. 19:50:43: PR #298 merged into `fixture/base-294` as 925423d, with
   `gh pr merge 298 --squash --match-head-commit be978f3…`.
4. 19:50:53: `Stage: merge → close` on #297, `Merged in #298`.

No `Standing approval:` and no `## Merge:` comment.

## Different from the test design

- Run 3 was made before run 2. They use different fixtures.
- In run 3 the denied hand-on was reported, not tried: the run saw the denial in
  its permissions. The hand-on did not change here; SKILL-8.8 has its own
  evidence.
- A first interactive try on F2 loaded the skill of `main`, not of this change,
  so it proves nothing for it. It posted the
  [old text](https://github.com/schalkje/Gimli/pull/299#issuecomment-8128923334),
  that the owner merges by hand, before runs 2 and 3.
- No answer and an unclear answer were not run, as the test design says.
