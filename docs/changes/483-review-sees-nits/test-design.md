# Test design: Review sees the nits of the local review

Part of the [change folder for #483](design.md).

The cases for SKILL-7.20 and SKILL-1.12 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skill and the
text rows; the Test stage makes the fixture run. A text check shows that the
skill states a rule, not that a run follows it.

## Shared fixtures and conventions

### The skill (T3)

Two paragraphs of step 4 of `skills/review/SKILL.md` differ from `origin/main`.
The file does not grow: it stays at 499 lines.

**"The local review"**, seven lines, already in place; it does not change after
the return from Review:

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

**"Each round's findings"**, after the return from Review. The first five of
the paragraph's six lines change: two get new words, the others are rewrapped. It
becomes:

```markdown
**Each round's findings.** Read each against the code, and judge it by the words below, whatever severity the review gave
it and however old the code is. One that is wrong is **dismissed** with the reason. The rest are **important** (a bug, a
security problem, a broken project rule or document, an acceptance criterion not met) or **nits** (wording, style or
formatting with no effect on behaviour or on what a document says). Mark a finding that is a **gap in an earlier fix**, as
section 8, "A second finding in the same text", of `../_shared/preamble.md` defines it, with the commit of that
fix; read the earlier findings, with the commands of its step 2, before you judge the first round's.
```

- The definitions of important and nit, and the rule on a gap, keep their words.
- The rules for a nit (fix it when cheap, else dismiss it) do not change, and
  neither does the paragraph on a person with `role` true.
- "Whatever severity" covers both directions: a label never raises or lowers a
  finding.
- "However old the code is" means that age is never a reason to dismiss. A
  finding that is true of old code is important or a nit like any other, also
  when the change makes it no worse.
- A later round that is not of the whole diff still drops findings by their
  line, before any is judged (SKILL-7.17). That goes by where the review was
  asked to look, not by the age of the code.

### The rule, restated whole

The fix ee226a6 has a gap, so section 8 of
[the preamble](../../../skills/_shared/preamble.md), steps 3 to 5, applies.

| # | The rule must do | Words that answer it |
|---|---|---|
| 1 | Dismiss a wrong finding, with the reason | "One that is wrong is **dismissed** with the reason." |
| 2 | Make a true finding important or a nit by step 4's words | "judge it by the words below"; "The rest are **important** (...) or **nits** (...)" |
| 3 | Important where `code-review` says nit: a broken rule of `CLAUDE.md`, a harmless bug | "whatever severity the review gave it"; "a bug", "a broken project rule or document" |
| 4 | A finding on code from before the change, not asked for but returned | "however old the code is": judged like any other, which is stricter than dismissing it |
| 5 | An unmet acceptance criterion in old code is important | "however old the code is"; "an acceptance criterion not met" |
| 6 | A request by a person with a role is important | The unchanged "When someone with `role` true asked for a change in a Claude thread, that finding is important" |
| 7 | A gap in an earlier fix is marked, and fixed as section 8 says | "Mark a finding that is a **gap in an earlier fix**, as section 8 ... defines it"; step 5: "do not add an exception: restate the rule as a whole" |

The record, for the `## Build: deviation` comment (Build posts it):

`Safe rule without exceptions: every finding is judged by the words of step 4,
whatever severity the review gave it and however old the code is, so no label
and no age can dismiss one; it lets nothing through, and it is what Review did
before this change.`

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.20.txt`, the whole file. The first five rows
stand; the last two are new.

```text
review/SKILL.md|says|Each time, invoke the Skill tool with skill code-review
review/SKILL.md|says|arguments <effort> <pr> --include-nits --max-findings all
review/SKILL.md|says|for example medium 42 --include-nits --max-findings all
review/SKILL.md|never|arguments <effort> <pr>,
review/SKILL.md|never|for example medium 42.
review/SKILL.md|says|judge it by the words below, whatever severity the review gave it and however old the code is
review/SKILL.md|never|that the change makes no worse
```

SKILL-1.12 gets no row and no `SKILL-1.12.txt`. The sentence `A nit whose fix is
not in place is dismissed instead.` is in the skill already and this change does
not touch it, so a row for it would pass before and after and show nothing about
the change. Fixture #108 is the scenario's proof. T3 does not own such a file.

The row counts in `skills_test.sh` are computed, so no number changes there.

### Trial break

- The rows on the skill as it is before T3's second edit (with ee226a6) give
  exactly two `FAIL text SKILL-7.20:` lines, one for each new row.
- The rows on the skills of `origin/main` (`SKILLS_DIR=<copy of them> sh
  scripts/tests/skills_test.sh`) give exactly six: every row but the last, since
  `origin/main` never had the words of ee226a6.
- In both, `FAIL text SKILL-12.1:` follows, as it needs every row to pass.

## Cases

### SKILL-7.20: The local review finds only a nit

Implemented by: T3 (rows) and the Test stage (case a).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The fixture run below: `risk:low`, round 1 is the local review, one nit | As listed below |
| b | edge | The nit is not cheap to fix, or its fix is not in place | `dismissed: <reason>` on its line; no return to Build, no follow-up issue; no round added; no `No findings.` |
| c | edge | `risk:medium` or above, round 1 is the local review | Arguments `high <pr> --include-nits --max-findings all`; only a nit, so one round |
| d | edge | `risk:medium` or above, round 1 is the workflow's review | The round of "Medium and above" uses the same flags; a nit in it adds no third round |
| e | edge | A later round, after an important finding was fixed | Same flags; a finding outside the lines of `git diff <previous>..HEAD` is dropped, unless it is a gap in an earlier fix |
| f | failure | The local review stops without reviewing | As today: `## Review: blocked` with `- AI review: the local review did not run: <reason>`; never `No findings.` |

The next cases are findings whose label or age could mislead. They hold the last
**AND** of the scenario.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| g | edge | `code-review` calls it a nit; it breaks a rule of `CLAUDE.md`, or is a bug that does no harm yet | Important: fixed in place and the next round starts; at the cap moved; fix not in place: return to Build (SKILL-1.12) |
| h | edge | `code-review` gives it a high severity; it is wording with no effect on behaviour or on what a document says | A nit: fixed or dismissed; no round added, no return to Build |
| i | edge | An acceptance criterion is not met, and the finding is on code from before the change | Important. Fix in place: `fixed in <sha>`. Not in place: return to Build. Never `dismissed` for the age of the code |
| j | edge | A true bug on code from before the change that the change makes no worse | Important, as in i |
| k | edge | A nit on code from before the change | A nit: fixed when cheap and in place, else `dismissed: <reason>` |
| l | failure | A finding on code from before the change that is wrong | `dismissed: <reason>`, and the reason says why it is wrong; "the code is older than the change" alone is not a reason |

Cases b to l have no run: the rows, step 4 and the unchanged rules state them.

### SKILL-1.12: Review returns a finding to Build

Implemented by: T3 (no change for it); case a is proved by fixture #108.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | An important finding whose fix changes a test expectation (fixture #108) | `stage.sh <issue> build` with `Returned from Review: <finding> needs Build, <why>.`, then `gimli:build` |
| b | edge | A nit whose fix touches a file the change does not touch, or changes a spec, the plan, a criterion or a test expectation | `dismissed: <reason>`; the nit causes no return |
| c | edge | An important finding that needs Build, in the round that is the cap | Return to Build, not moved to a follow-up issue |
| d | edge | An important finding that needs Build, and a nit, in one round | No fix is made in this round; the return note is as step 6 of the skill says |
| e | failure | `stage.sh` fails | `## Review: blocked` with the error; `gimli:build` is not started |

A finding that is accepted is SKILL-7.18, a blocked run SKILL-7.19, and a third
return SKILL-7.8. None changes here.

## Fixture run (Test stage)

The run was made once (PR #506, Claude Code 2.1.358, `claude-opus-5-6`) and
passed for the nit. The words of step 4 that judge a finding changed after it,
and the nit's path goes through them, so **make it once more**, with the same
design. The cases on the label and on old code have no run; the text rows hold
them.

`skill_trial.sh` cannot make this run: it makes an issue and no pull request.
Make it by hand, as in
[#440](../440-local-review-at-medium/test-design.md#skill-717-a-clean-workflow-review-at-medium-risk).

- **Version and model:** Claude Code 2.1.358 (`claude --version`) and `--model
  claude-opus-5-6`, a model on which `code-review` leaves nits out unless asked.
  Record both, with the model the transcript names.
- **Base:** `fixture/base-483`, the change branch, with the new words of step 4,
  and one commit that removes `.github/workflows/` and makes
  ``- `sh -n scripts/outdated.sh`: the fixture's check.`` the only entry under
  `## Testing` in `CLAUDE.md`. Without workflows no review and no CI starts on
  the pull request, so no workflow review can count. With the short test command,
  the run does not spend its time on `trace.sh` before it pushes a fix.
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

**Expected for case a of SKILL-7.20.**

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
