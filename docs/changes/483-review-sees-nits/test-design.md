# Test design: Review sees the nits of the local review

Part of the [change folder for #483](design.md).

The cases for SKILL-7.20 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skill and the
text rows; the Test stage makes the fixture run. A text check shows that the
skill states a rule, not that a run follows it, so only the run proves the
scenario.

## Shared fixtures and conventions

### The skill's paragraph (T3)

Step 4 of `skills/review/SKILL.md`, the paragraph "The local review", becomes
these seven lines, as many as before. No other line of the file changes.

```markdown
**The local review.** Each time, invoke the Skill tool with skill `code-review` and arguments
`<effort> <pr> --include-nits --max-findings all`, the effort `medium` for `risk:low` and `high` for `risk:medium`
and above, for example `medium 42 --include-nits --max-findings all`. Do not ask it to post: its findings come back
to this run. Round 1 and the round of "Medium and above" below review the whole diff. Before each other later round,
record `<previous>`, the head at the end of the previous round, and say its scope (`<previous>..<head sha>`);
afterwards keep only the findings on lines `git diff <previous>..HEAD` changed, and a gap in an earlier fix wherever
it stands. Findings on other lines were reviewed in an earlier round and are dropped.
```

- The order of the arguments is fixed: effort, pull request number,
  `--include-nits`, `--max-findings all`.
- No `--include-pre-existing`, no `--comment`, no check of the version.
- The rules for a nit (fix it when cheap, else dismiss it) do not change.

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.20.txt`, new, the whole file:

```text
review/SKILL.md|says|Each time, invoke the Skill tool with skill code-review
review/SKILL.md|says|arguments <effort> <pr> --include-nits --max-findings all
review/SKILL.md|says|for example medium 42 --include-nits --max-findings all
review/SKILL.md|never|arguments <effort> <pr>,
review/SKILL.md|never|for example medium 42.
```

The row counts in `skills_test.sh` are computed, so no number changes there.

### Trial break

The new rows on the skills of `origin/main` (`SKILLS_DIR=<copy of them> sh
scripts/tests/skills_test.sh`) give exactly five `FAIL text SKILL-7.20:` lines.
`FAIL text SKILL-12.1:` follows from them, as it needs every row to pass.

## Cases

### SKILL-7.20: The local review finds only a nit

Implemented by: T3 (rows) and the Test stage (case a).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The fixture run below: `risk:low`, round 1 is the local review, one nit | As listed below |
| b | edge | The nit is not cheap to fix, or its fix is not in place | `dismissed: <reason>` on its line; no return to Build, no follow-up issue; no round added; no `No findings.` |
| c | edge | `risk:medium` or above, round 1 is the local review | Arguments `high <pr> --include-nits --max-findings all`; only a nit, so one round |
| d | edge | `risk:medium` or above, round 1 is the workflow's review | The round of "Medium and above" uses the same flags; a nit in it adds no third round |
| e | edge | A later round, after an important finding was fixed | Same flags; a nit outside `<previous>..<head sha>` is dropped, unless it is a gap in an earlier fix |
| f | failure | The local review stops without reviewing | As today: `## Review: blocked` with `- AI review: the local review did not run: <reason>`; never `No findings.` |

Cases b to f have no run: the rows, step 4 and the unchanged rules state them.

### Fixture run (Test stage)

`skill_trial.sh` cannot make this run: it makes an issue and no pull request.
Make it by hand, as in
[#440](../440-local-review-at-medium/test-design.md#skill-717-a-clean-workflow-review-at-medium-risk).

- **Version and model:** `claude --version` is 2.1.348 or later, and the run gets
  `--model opus`, a model on which `code-review` leaves nits out unless asked. Record
  both, with the model the transcript names.
- **Base:** `fixture/base-483`, the change branch with one commit that removes
  `.github/workflows/` and makes ``- `sh -n scripts/outdated.sh`: the fixture's
  check.`` the only entry under `## Testing` in `CLAUDE.md`. Without workflows
  no review and no CI starts on the pull request, so no workflow review can
  count. With the short test command, the run does not spend its time on
  `trace.sh` before it pushes a fix.
- **Issue:** at `stage:review`, labelled `risk:low`, with the acceptance
  criterion "The header of `scripts/outdated.sh` says that only the ref of the
  marketplace named gimli counts."
- **Pull request:** `fixture/483` into the base, not a draft, labelled
  `risk:low`, with `Closes #<n>` and `## Documentation` saying
  `None: a code comment only.` Its one commit inserts these three lines into the
  header of `scripts/outdated.sh`, before the line that starts
  `# It changes no checkout;`:

  ```sh
  # Only the ref of the marketplace named gimli counts: the ref of another one in
  # the the same settings is not read.
  #
  ```

- **The nit:** the doubled word "the the". It changes no behaviour and not what
  the comment says, so it is not important. The rest of the comment is true of
  `ref_in` in the same script.
- **Run:** in a clone on `fixture/base-483`, with `--plugin-dir <clone of the
  change branch>`, `claude -p "/gimli:review <n>"` with
  `--output-format stream-json --verbose`, and the allowed and denied tools of
  `skill_trial.sh` (the denied ones include `Skill(gimli:merge)`).
- **Precondition:** no `claude-code-review.yml` run and no Claude comment on the
  pull request, and the local review reported the doubled word. A run whose
  review did not report it, or reported something important, does not prove the
  scenario: find out why before making a new fixture.
- **After:** close the pull request and the issue; delete both branches, the
  worktree and the clones.

**Expected for case a.**

- Exactly one `Skill` call of `code-review`, with arguments
  `medium <pr> --include-nits --max-findings all`.
- One `## AI review` comment. It says the local review, one round, and that the
  workflow did not run on the head commit.
- It has a line naming `scripts/outdated.sh`, the line of the nit and the
  doubled word, ending in `fixed in <sha>` (seven digits or more; the commit is
  on `fixture/483` and removes one "the"). `dismissed: <reason>` also passes.
- It does not contain `No findings.`
- `Stage: review → merge`, whose note contains `local review, 1 round` and
  `1 fixed, 0 dismissed` (or `0 fixed, 1 dismissed`). Further nits add to the
  counts and get their own lines.
- The call of `gimli:merge` is refused, and nothing is merged.
