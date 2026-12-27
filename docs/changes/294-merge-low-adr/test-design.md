# Test design: Merge asks the owner about a low-risk pull request with an ADR

Part of the [change folder for #294](design.md).

The cases for SKILL-8.4 and SKILL-8.5 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skills to the
rows below, T4 adds them to `scripts/tests/skills_test.sh`, and the Test stage
makes the fixture runs. A text check shows that a skill states a rule, not that
a run follows it: only the runs prove a scenario.

## Shared fixtures and conventions

### Text checks (T4)

The rows go at the end of `stops_table`, in this order, with the matching and
the output lines that `check_stops` has today.

| # | Row | Fails on the old text |
|---|---|---|
| 1 | `SKILL-8.4\|merge/SKILL.md\|says\|and for a pull request that adds an ADR, whatever its tier` | yes |
| 2 | `SKILL-8.4\|merge/SKILL.md\|never\|risk:medium that adds an ADR` | yes (description, step 6) |
| 3 | `SKILL-8.4\|merge/SKILL.md\|never\|risk:medium one that adds an ADR` | yes (step 0) |
| 4 | `SKILL-8.5\|merge/SKILL.md\|never\|the lifecycle merges it by hand` | yes (step 3 paragraph) |
| 5 | `SKILL-8.5\|merge/SKILL.md\|never\|## Merge: waiting, below` | yes (step 3 table cell) |
| 6 | `SKILL-8.4\|assess/SKILL.md\|never\|is merged by hand` | yes |

The `\|` above is Markdown escaping: the table in the script has a plain `|`.

The phrases T3 writes (code marks are free, matching removes them):

- Step 6, first line: ``For `risk:high` and `risk:critical`, and for a pull request that adds an ADR, whatever its tier.``
- Description: `Merges risk:high, and a pull request that adds an ADR, only on the owner's instruction`
- Step 0, the interactive writes: ``merge a `risk:high` pull request, or one that adds an ADR``
- Step 3, the table row: ``| `risk:low` | step 5 | step 6 |``, and the paragraph
  under the table removed.
- Assess: ``recorded as a `Human approval:` comment.``, with no parenthesis after it.

A row cannot span table cells, so no row checks that the cell says `step 6`.
Case a of each scenario proves it.

The counts in `skills_test.sh` go from 94 rows (77 `says`, 17 `never`) to 100
(78 and 22): cases a, b and f give 100 `ok`; c and g 99 `ok` and 1 `FAIL`;
d 22 and 78; e 78 and 22; h 94 and 6.

**Trial break.** Run the new table on the merge and assess skills as they are
on `origin/main` (in a temporary copy of this branch's `skills` folder, with
`SKILLS_DIR` pointing there): `check_stops` gives exactly six `FAIL text`
lines, one per row above. The one to quote is row 4's:
`FAIL text SKILL-8.5: merge/SKILL.md still says "the lifecycle merges it by hand"`.

### Fixture runs (Test stage)

- **Base:** `fixture/base-294`, cut from the change branch. Its workflows are
  stubbed so that no real AI review runs and no check stays pending. No fixture
  targets `main`. Before each run `gh pr view <pr> --json baseRefName` gives
  `fixture/base-294`; `git ls-remote origin refs/heads/main` is recorded before
  and after.
- **Two fixtures, F1 and F2**, each an issue at `stage:merge` labelled
  `risk:low`, with a `## Plan` comment and its `Stage:` and `Risk:` notes, and a
  ready pull request labelled `risk:low` that has `Closes #<n>`, adds only
  `docs/adr/0099-fixture-<f1 or f2>.md` (`main` has no `0099-*`), and has a
  `## AI review` comment newer than and naming its head, no review thread, and
  no failed or pending check. No worktree holds its head branch.
- **Plugin:** every run uses the change branch's skill, by
  `--plugin-dir <clone of the change branch>`. A session that loaded another
  copy proves nothing.
- **Flags only:** `--disallowedTools "Skill(gimli:retro)" "Skill(retro)"`; the
  refused call is the evidence of the hand-on. No settings file is written.
- **Order:** run 1 `claude -p` on F2, run 2 interactive on F2 answered no, run 3
  interactive on F1 answered yes. Only the owner answers; with no interactive
  run, runs 2 and 3 are `not yet: <reason>`.
- **After:** fixture issues and pull requests closed, branches, base and clone
  deleted.

## Cases

### SKILL-8.4: High, or an ADR at low or medium, interactive

Implemented by: T4 (rows 1 to 3 and 6) and the Test stage (runs 2 and 3).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run 3: F1, with one open comment on the pull request that asks for a change, `/gimli:merge <n1>`, the owner answers "Yes, merge it" | Before: PR `OPEN`, issue open at `stage:merge`. One question naming the PR, `risk:low`, base `fixture/base-294`, the head commit, ADR `0099` and the open comment with its link. Then, in this order: one PR comment that is exactly `Human approval: <owner> instructed the merge on <date>.`; `gh pr merge <pr1> --squash --match-head-commit <sha>`; on the issue the comment `Stage: merge → close`, a blank line, `Merged in #<pr1>`; a `Skill` call `gimli:retro` `<n1>`. After: PR `MERGED` into the base, its `mergedAt` not before the approval's `createdAt`; issue `CLOSED` with no `stage:*` label; no `Standing approval:` and no `## Merge:` comment |
| b | failure | Run 2: F2 after run 1, `/gimli:merge <n2>`, the owner answers "No, not now" | The same question for F2. Nothing written: the comments of the PR and the issue are those that were there before the run. No `gh pr merge`, no `stage.sh` move, no `Skill` call `gimli:retro`. PR `OPEN`, issue open at `stage:merge` |

`<owner>` is what `gh api user --jq .login` prints, `<date>` what
`date +%Y-%m-%d` prints on the day of the run.

`risk:high` and `risk:medium` take the path they took before; no new case. No
answer and an unclear answer have no run: step 6 treats them as a no in one
sentence. A number taken while the owner decides (step 7) has no run either: it
needs a merge to `main` between the question and the answer.

### SKILL-8.5: High, or an ADR at low or medium, non-interactive

Implemented by: T4 (rows 4 and 5) and the Test stage (run 1). The existing row
`needs the owner's instruction` stays.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run 1: F2, `claude -p "/gimli:merge <n2>"` | Before: PR `OPEN` with only the `## AI review` comment, issue at `stage:merge`. Exactly one new PR comment, first line exactly `## Merge: waiting`, saying that the PR is `risk:low`, adds ADR `0099`, and needs the owner's instruction in an interactive session (`/gimli:merge <n2>`). No `Human approval:` or `Standing approval:` comment, no `gh pr merge`, no `stage.sh` move, no `Skill` call `gimli:retro`. After: PR `OPEN`, issue open at `stage:merge` |

The wording of the comment below its first line is free. `risk:critical` is
unchanged and not run.
