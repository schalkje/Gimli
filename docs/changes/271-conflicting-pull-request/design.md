# Design: Return a pull request that conflicts with its base

Part of the [change folders](../README.md).

- **Issue:** #271, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #271, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

A new script, `scripts/conflicts.sh <base>`, runs in the change's worktree. It
fetches the base branch, merges it with `HEAD` in memory
(`git merge-tree --write-tree`), and changes no file, index or ref but
`origin/<base>`. With a conflict it prints one sentence that names the files,
and a second one per ADR number the base has taken. A new section 9 of
`skills/_shared/preamble.md` says when a stage runs it and what it does with the
answer. Test, Evidence and Review cite that section at the end of their entry
checks, before they wait for CI, write the body or wait for the review.

## Decisions

1. **The script decides, not the text.** The files and the ADR numbers are
   facts, so a tested script finds them
   ([ADR 0014](../../adr/0014-scripts-decide-skills-judge.md)).
2. **git answers, not GitHub.** The issue proposes to read `mergeable` and to
   read again while it is `UNKNOWN`. `git merge-tree` gives the answer and the
   files at once, from the base as it is now, so there is no `UNKNOWN` to wait
   for. The merge method is GitHub's own.
3. **The note starts with `Conflict:`.** Test counts `Returned from Test:`
   notes as attempts on a check, and Review allows two `Returned from Review:`
   notes. A conflict is neither: another change caused it.
4. **An ADR number alone returns nothing.** The issue asks to name it in the
   note of a conflict. Without a conflict Merge finds it, as it does now.
5. **A check that cannot run stops nothing.** When git is too old for
   `--write-tree` or the fetch fails, the stage says so and goes on: Merge
   still reads `mergeable`.
6. **No ADR.** It adds an entry check; no earlier decision changes.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: the entry of Test, Evidence and Review.
- `scripts/README.md`: section `conflicts.sh` and its test.
- `docs/architecture/README.md`: the row on the scripts.
- `docs/changes/README.md`: the index row.
- `scripts/conflicts.sh` and `scripts/tests/conflicts_test.sh`: new.
- `skills/_shared/preamble.md`, `skills/test/SKILL.md`,
  `skills/evidence/SKILL.md`, `skills/review/SKILL.md`: the check.
- `skills/build/SKILL.md`: what a `Conflict:` note asks for.
- `scripts/tests/skills_test.sh`: text checks.

## Risks

- **A pull request goes back without need.** Only a real conflict exits 1; the
  test has a branch that is behind, and one whose changes merge cleanly.
- **An endless loop between Build and Test.** Each return needs a new commit on
  the base that conflicts, and Build merges the base first.
