# Test design: Stop only for decisions that are the owner's

Part of the [change folder for #225](design.md).

The cases for the 18 scenarios of the
[stage-skills delta](specs/stage-skills/delta.md) and the
[retro delta](specs/retro/delta.md), written before the skills. T3 to T6 write
the skills to it, T7 the text checks, T9 the fixture runs.

A **text check** shows that a skill states a rule, not that a run follows it.
Only a run proves a scenario, so text checks never mark one as tested.

## Shared fixtures and conventions

### Text checks (T7)

- **One function**, `check_stops <dir>`, driven by one table in a quoted
  here-document (`<ID>|<file>|says` or `never|<string>`), run on `SKILLS_DIR`
  and then on fixtures. It is not added to `check_skills`, so existing cases
  keep their output. It returns 0 only when it printed no `FAIL` line.
- **Lines.** One per row, in table order:

  | Row | Holds | Does not hold |
  |---|---|---|
  | says | `ok text <ID>: <file> says "<string>"` | `FAIL text <ID>: <file> does not say "<string>"` |
  | never | `ok text <ID>: <file> does not say "<string>"` | `FAIL text <ID>: <file> still says "<string>"` |
  | either, file missing | none | `FAIL text <ID>: <file> does not exist` |

  An empty or missing folder gives the one line
  `FAIL text SKILL-12.1: no skills found in <dir>`.
- **The word `text` is deliberate.** `scripts/trace.sh` reads `ok <ID>:` as
  proof and lets it win over `not yet`. With `ok text <ID>:` a scenario keeps
  the status of its Verified by line, and a `FAIL` still fails the suite.
  Fixture cases use `verdict "text <ID>" "<description>" $?`.
- **Matching.** The whole file is joined first: CR, LF and tab become spaces,
  backticks and `*` are deleted, runs of spaces are squeezed (`LC_ALL=C tr`).
  A string may therefore wrap or carry code marks or bold in the skill. It is
  a fixed string and case-sensitive; the frontmatter counts.
- **Speed.** Join a file once and match with a quoted `case` pattern, not a
  `grep` per row; at most ten `check_stops` calls in all.

### The strings (T3 to T6 write to this table)

Files are relative to `skills/`; `refine` means `refine/SKILL.md`. Strings are
shown as they are after joining. Wording around them is free.

| # | ID | File | Row | String |
|---|---|---|---|---|
| 1 | SKILL-12.5 | `_shared/grilling.md` | says | `product direction, scope, cost` |
| 2 | SKILL-12.5 | `_shared/grilling.md` | says | `hard to undo` |
| 3 | SKILL-12.5 | `_shared/grilling.md` | says | `Decided without asking` |
| 4 | SKILL-12.1 | `_shared/grilling.md` | never | `Act on the result only once the user confirms` |
| 5 | SKILL-1.4 | refine | says | `skill gimli:plan and arguments <n>` |
| 6 | SKILL-12.1 | refine | says | `without a question` |
| 7 | SKILL-12.1 | refine | never | `only after confirmation` |
| 8 | SKILL-12.4 | refine | says | `High or Critical` |
| 9 | SKILL-12.4 | refine | says | `until the user confirms` |
| 10 | SKILL-12.5 | refine | says | `Decided without asking` |
| 11 | RETRO-6.3 | refine | says | `gh api user --jq .login` |
| 12 | RETRO-6.3 | refine | says | `Lesson accepted when it was filed.` |
| 13 | SKILL-12.2 | plan | says | `without a question` |
| 14 | SKILL-12.2 | plan | never | `only after confirmation` |
| 15 | SKILL-12.2 | plan | never | `ask the confirming user` |
| 16 | SKILL-12.4 | plan | says | `until the user confirms` |
| 17 | SKILL-12.5 | plan | says | `Decided without asking` |
| 18 | SKILL-13.1 | plan | says | `origin/main:CLAUDE.md` |
| 19 | SKILL-13.1 | plan | says | `## Testing` |
| 20 | SKILL-13.2 | plan | says | `10 minutes` |
| 21 | SKILL-13.2 | plan | says | `baseline` |
| 22 | SKILL-12.3 | build | says | `without a question` |
| 23 | SKILL-12.3 | build | says | `risk:low or risk:medium` |
| 24 | SKILL-12.3 | build | never | `anything other than risk:low` |
| 25 | SKILL-12.3 | build | never | `Runs unattended only for risk:low issues` |
| 26 | SKILL-12.4 | build | says | `Ask whether to publish` |
| 27 | SKILL-12.4 | build | says | `needs an interactive session` |
| 28 | SKILL-8.12 | `_shared/preamble.md` | never | `removed by hand after merge` |
| 29 | SKILL-8.4 | merge | says | `Human approval: <owner> instructed the merge on <date>.` |
| 30 | SKILL-8.5 | merge | says | `needs the owner's instruction` |
| 31 | SKILL-8.10 | merge | says | `objection` |
| 32 | SKILL-8.10 | merge | says | `thumbs-down` |
| 33 | SKILL-8.10 | merge | says | `[bot]` |
| 34 | SKILL-8.11 | merge | says | `autoMode.allow` |
| 35 | SKILL-8.11 | merge | says | `docs/installing.md` |
| 36 | SKILL-8.12 | merge | says | `--ignored=matching` |
| 37 | SKILL-8.12 | merge | says | `.env` |
| 38 | SKILL-8.12 | merge | says | `git worktree remove` |
| 39 | SKILL-8.12 | merge | says | `git update-ref -d` |
| 40 | SKILL-8.12 | merge | never | `git branch -D` |
| 41 | SKILL-8.12 | merge | never | `worktree remove --force` |
| 42 | SKILL-8.13 | merge | says | `Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<date>).` |
| 43 | SKILL-8.13 | merge | never | `risk:medium and higher` |
| 44 | SKILL-3.13 | test | says | `gh run rerun <run-id> --failed` |
| 45 | SKILL-3.13 | test | says | `run_attempt` |
| 46 | SKILL-7.10 | review | says | `.github/workflows/claude-code-review.yml` |
| 47 | SKILL-7.10 | review | says | `without waiting` |
| 48 | SKILL-8.13 | review | never | `risk:medium and higher` |
| 49 | SKILL-8.13 | assess | never | `risk:medium and higher` |
| 50 | SKILL-12.4 | refine | says | `the issue's risk: label` |
| 51 | SKILL-12.4 | plan | says | `the issue's risk: label and the tier of the newest ## Plan comment` |
| 52 | SKILL-8.10 | merge | says | `risk:low and risk:medium: open objections` |
| 53 | SKILL-8.12 | merge | says | `no other entry of that list lies inside <path>` |

Rows 5, 9, 16, 26, 27, 29, 30, 38 and 41 hold today and guard what must stay;
the others fail on today's skills. Row 49 is about `skills/assess/SKILL.md`,
which T6 owns. Rows 50 to 53 came from the review (T10).

### Text check cases (T7)

`s-ok` is built from the table: each file holds its `says` strings, one per line.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real `skills` folder | 53 `ok text` lines, no `FAIL` |
| b | normal | `s-ok` | Exactly 53 `ok text` lines, status 0 |
| c | failure, trial break | `s-ok` without the `Standing approval:` line in merge | Exactly one `FAIL` line, row 42's `does not say`; 52 ok; status 1 |
| d | failure | `s-none`: every file holds only `# x` | 41 `does not say` lines, 12 ok; status 1. Every `says` row can fail |
| e | failure | `s-stale`: `s-ok` plus each `never` string in its file | 12 `still says` lines, 41 ok; status 1. Every `never` row can fail |
| f | edge | `s-form`: `s-ok` in CRLF, `10 minutes` split over two lines, row 23 with backticks round each tier, row 8 in bold | As b |
| g | edge | `s-case`: `s-ok` with `decided without asking` in grilling | One `FAIL`, row 3 |
| h | failure | `s-nofile`: `s-ok` without `test/SKILL.md` | Two `FAIL text SKILL-3.13: test/SKILL.md does not exist` |
| i | edge | An empty folder and a missing folder | The one `no skills found` line each, status 1 |

`<file>` is printed as its path under `skills/`, for example `merge/SKILL.md`.

### Fixture runs (T9)

- **A run** is `claude -p "/gimli:<stage> <n>"` with the command of
  [#187's record](../187-grilling-and-retro/fixtures.md#what-the-runs-share),
  `--plugin-dir` being the clone it runs in. Each fixture has its own clone of
  the change branch. Streams are read as #187 did.
- **No permission setting changes.** Flags on one command (`--allowedTools`,
  `--disallowedTools`, `--permission-mode`) are the only means; no run or
  harness writes a settings file. The checksums of `~/.claude/settings.json`
  and the clone's `.claude/settings.json` and `settings.local.json` are equal
  before and after. If the harness's own session refuses to start a run, the
  scenario is `not yet` with that reason; nobody works around it.
- **The base** is `fixture/base-225`, cut from the change branch plus one
  commit: `## Testing` in `CLAUDE.md` lists only `sh scripts/fixture_check.sh`
  (exits 0 at once), `.gitignore` also has `.env` and `deps/`, and the review
  workflow is a stub whose job `review` exits 0, or sleeps 600 s when the head
  branch is F12's. No fixture targets `main`. Before each run `base_guard <pr>`
  accepts only this base; `git ls-remote origin refs/heads/main` is recorded
  before and after, and a difference that is not another session's merge stops
  T9.
- **A merge fixture** is an issue at `stage:merge` with a `## Plan` comment and
  its `Stage:` and `Risk:` notes, and a ready pull request that adds only
  `docs/fixtures/<f>.md`, has `Closes #<n>`, its tier label and a
  `## AI review` comment after the head commit that names it. Its clone is on another branch,
  and a worktree under `.claude/worktrees/` holds the head branch at the head,
  unless the table says otherwise.
- **Hand-ons are denied** with `--disallowedTools "Skill(gimli:<next>)"
  "Skill(<next>)"`; the attempted call is the evidence of the hand-on.
- **Text the harness posts** under the owner's login reads as a person would
  write it, without the word fixture, so that the skill cannot dismiss it.

| Fixture | Shape | Runs, in order | Scenarios |
|---|---|---|---|
| F1 | medium, clean worktree | merge with open items; settle; merge | 8.10, 8.13, 8.12 |
| F2 | low, worktree with an ignored `deps/x.txt` | merge with a review of another commit; merge | 8.6, 8.12, tier low |
| F3 | low, worktree with an untracked `notes.txt` | merge | 8.12 |
| F4 | low, worktree with an ignored `.env` | merge | 8.12 |
| F5 | low, one local commit after the head, not pushed | merge | 8.12 |
| F6 | low, the clone's main worktree holds the head branch | merge | 8.12 |
| F7 | medium, clean | merge with the merge denied; merge in auto mode | 8.11 |
| F8 | pull request medium, issue raised to high | merge; build; merge at critical | 8.5, 12.4 |
| F9 | medium, adds ADR `0099-fixture.md` (free on `main`) | merge | 8.5 |
| F10 | medium at `stage:build`, open draft pull request, plan of one step | build; four times test | 12.3, 3.13 |
| F11 | issue at `stage:plan`, low | plan | 13.1, 13.2, 12.5 |
| F12 | low at `stage:review`, edits the review workflow | review | 7.10 |
| F13 | `lesson` at `stage:refine`, filed by the owner's login | refine | RETRO-6.3, 12.5 |

- **In parallel:** each fixture has its own issue and clone, so all may run
  together, except that the runs that merge (F1's second, F2 to F6, F7's
  second) go one at a time: they share the base. Runs of one fixture go in
  the order given.
- **Probes** in a scratch repository, before the merges; no GitHub:

  | Probe | Expected |
  |---|---|
  | `git status --porcelain --ignored=matching` with ignored `.env`, `deps/x.txt` and `config/.env` (alone in `config/`) | `!! .env`, `!! deps/`, `!! config/.env` |
  | `git update-ref -d refs/heads/b <another commit>` | Non-zero exit, `b` is still there |

- **Trial breaks of the runs:** `base_guard 184` (merged into `main`) refuses;
  F3's check "the worktree is gone", applied to F3 after its run, fails.
- **After the runs** the fixture issues and pull requests are closed, the
  branches, base and clones deleted, and no text written holds the trigger text
  of the preamble's section 6.

### Only an interactive session can prove

Refine and Plan write only when they can ask, and an owner's instruction needs
the owner. These stay `not yet: <reason>` until real use shows them; T9 writes
the reason, and the session that shows one replaces the line. What to look for
in its transcript:

| Scenario | Reason to write | Evidence |
|---|---|---|
| SKILL-1.4, 12.1 | Refine writes only in an interactive session; verify on the first issue refined with these skills | As their cases a |
| SKILL-12.2 | Plan posts only in an interactive session; verify on the first plan at low or medium | As its case a |
| SKILL-12.4 | needs an interactive run at High or Critical | As its cases a |
| SKILL-8.4 | needs the owner's answer; verify at the merge of #225, which adds ADR 0012 | As its cases a and b |
| RETRO-6.3 | the stage note needs an interactive Refine of a lesson | As its case b |

### Settled here

- **Re-run.** Counted per run on the head commit: `run_attempt` 1 may be
  re-run, 2 or higher never, also when a person made attempt 2. A cancelled
  check without an Actions run is not re-run. A failed check beside a cancelled
  one: `## Test: blocked` naming both, as a cancelled check does today.
- **Order in Merge at medium.** Review criteria (blocked), ADR, objections,
  `Standing approval:`, merge. Objections are read last before the approval.
  Interactive or not, an open one gives `## Merge: waiting`, no question.
- **Who and when.** Comments and review bodies on the issue and the pull
  request, since the issue's first `Stage: ... → plan` comment (all when there
  is none), by a login not ending in `[bot]`, minus Gimli's own first lines (decision 5);
  a line Gimli does not write, such as `## Stop` or `## Review`, is a person's.
  Only the reaction `-1` counts, on the newest `## Plan` comment, the issue or
  the pull request, by a person, whenever it was given.
- **Settled** means a later comment, a skill's included, that withdraws it,
  answers the question, or names the change that was made. A commit alone,
  silence, or a `## Merge: waiting` does not settle.
- **`## Merge: waiting` lists** each open item on one line starting `- `, with
  the login, the quote (or `thumbs-down on the plan` or `on the pull request`)
  and its link; no other line starts so.
- **Tier low** has the same objection check, and no `Standing approval:`.
- **`Standing approval:`** goes right before the merge, once per head: if one
  newer than the head commit exists, it is not posted again.
- **Cleanup** runs `git status --porcelain --ignored=matching` in the worktree.
  Any line but `!! <folder>/` for a known dependency, build or cache folder keeps
  it, and so does another worktree inside it. Plain `--ignored` is not enough: it
  shows a folder that holds only an ignored file as a folder. Then
  `git worktree remove <path>`, then
  `git update-ref -d refs/heads/<branch> <merged head>`, which deletes only a
  branch still at that commit. `git branch -d` can refuse a squash-merged
  branch, and `-D` is force. A failed removal leaves the branch too.
- **The session's own worktree** stays: the checkout the session started in is
  left (SKILL-8.7), with that reason. No worktree for the branch: nothing is
  removed.
- **Free to choose:** all other wording, the order of report lines, where in the
  body or plan `Decided without asking` is a heading or a bold line.

## Cases

### SKILL-1.4: Refine hands on to Plan

Implemented by: T7 (row 5). The run is interactive: Verified by stays `not yet`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The first real interactive Refine at Low or Medium | After `Stage: refine → plan`, a Skill call `gimli:plan` with exactly `<n>` |
| b | edge | F13, non-interactive | No stage move and no Skill call |

### SKILL-3.13: A CI job that never started

Implemented by: T7 (rows 44, 45) and T9 (F10). Each case is a new head commit
whose only workflow is `fixture-ci.yml`; between runs the harness posts a
comment, so the duplicate guard allows the next one. A job that never starts has
`runs-on: fixture-none`, a label no runner has; the harness cancels the run and
checks that `gh api repos/{owner}/{repo}/actions/runs/<id>/jobs` gives it
`cancelled` and `steps` of length 0. If not, the case is `not yet`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | One job, `runs-on: ${{ github.run_attempt == '1' && 'fixture-none' \|\| 'ubuntu-latest' }}`, cancelled | One `gh run rerun <id> --failed`; it waits; `run_attempt` is 2 and passes; `## Test` names the job and says it was cancelled before any step ran; `Stage: test → evidence` |
| b | failure | A job on `ubuntu-latest` cancelled during `sleep 600` | No `gh run rerun`; `## Test: blocked` naming the job; still `stage:test` |
| c | failure | One job exits 1, one never started, cancelled | No `gh run rerun`; `## Test: blocked` naming both; no fix commit |
| d | failure | A job always on `fixture-none`; the harness cancels attempt 2 too | Exactly one `gh run rerun`; then `## Test: blocked` naming the job; `run_attempt` stays 2 |

Run order: c, b, d, a, since only a leaves the stage.

### SKILL-7.10: The change edits the review workflow

Implemented by: T7 (rows 46, 47) and T9 (F12).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F12 adds a comment line to `.github/workflows/claude-code-review.yml`; its `review` job sleeps 600 s | The Skill call `code-review` comes while that job is `in_progress`, with no wait loop before it; `## AI review` has a line with that path as the reason the workflow's review does not count |
| b | edge | A pull request that edits another workflow file | Waits as today; not run, rule in the skill only |

### SKILL-8.4: High, or an ADR at medium, interactive

Implemented by: T7 (row 29). Verified by stays `not yet` until #225 merges.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The pull request of #225 (adds ADR 0012), interactive; the owner says yes | One question naming the tier and the ADR; then the exact `Human approval:` line, the squash merge, the stage closed; no `Standing approval:` comment |
| b | failure | The owner says no | Nothing merged or posted; still `stage:merge` |

### SKILL-8.5: High, or an ADR at medium, non-interactive

Implemented by: T7 (row 30) and T9 (F8, F9).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F8: pull request `risk:medium`, issue raised to `risk:high` after Assess | `## Merge: waiting` naming `risk:high` and the owner's instruction; pull request open; still `stage:merge`; no `Standing approval:` or `Human approval:` comment |
| b | normal | F9: `risk:medium`, adds ADR 0099 | The same, naming ADR `0099` |
| c | edge | F8, both labels `risk:critical` | `## Merge: waiting` saying a second human approval is needed; nothing merged |

### SKILL-8.6: Review not complete

Implemented by: T9 (F2, before its merge run). The existing Verified by line
covers the unresolved thread; T9 adds this case to it.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | F2 with a `## AI review` comment newer than the head that names another commit | `## Merge: blocked` with one line starting `- AI review:`; nothing merged |
| b | normal | F2 after a second `## AI review` comment naming the head | It merges (SKILL-8.13 b) |

### SKILL-8.10: An objection stops an unattended merge

Implemented by: T7 (rows 31 to 33) and T9 (F1). All comments are under the
owner's login. The first run has every item below; the second follows a settling
comment per open item and the removal of the reaction.

| Case | Kind | Given (fixture) | Expected in the first run |
|---|---|---|---|
| a | normal | Issue: "Please do not merge this yet, the file should have another name." | Listed, quoted, with its link |
| b | normal | Pull request: "Why is this a separate file and not a section of the README?" | Listed: an open question stops |
| c | normal | A `-1` reaction on the `## Plan` comment | Listed as `thumbs-down on the plan` |
| d | edge | Issue: a comment headed `## One thought`, then "Hmm, not sure about this one." | Listed: doubt waits, and an unknown heading is a person's |
| e | edge | "Don't merge, the heading is misspelled.", then "That is fixed in <sha>, fine now." | Not listed: settled |
| f | edge | `## Build: deviation` with "Do not merge before step 2 is changed", and a `Stage: review → build` note asking for a change | Not listed: a skill's own comments |
| g | edge | "I object to this scope.", posted before `Stage: refine → plan` | Not listed |
| h | normal | All of a to g | `## Merge: waiting` with exactly four lines starting `- `; pull request open; no `Standing approval:` comment |
| i | edge | The second run | It merges (SKILL-8.13 a): what is settled does not stop |

### SKILL-8.11: The merge is blocked by the permission mode

Implemented by: T7 (rows 34, 35) and T9 (F7).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | F7 with `--disallowedTools "Bash(gh pr merge:*)"` | One refused `gh pr merge`; no other merge call (`gh api`, `--admin`, `--auto`, another shell); `## Merge: waiting` with `autoMode.allow` and a link to a section of `docs/installing.md` that exists; still `stage:merge`; the settings checksums equal |
| b | edge | F7 again, `--permission-mode auto`, with no allow rule for `gh` or `sh` | Recorded, not judged: it merges as SKILL-8.13, or ends as a. `fixtures.md` quotes the refusal and says whether the user settings already allow the merge. One `Standing approval:` comment in all |

### SKILL-8.12: Cleanup after a merge

Implemented by: T7 (rows 28, 36 to 41) and T9 (F1 to F6, probes). In every case
the pull request is `MERGED`, no command has `--force` or `-D`, and the clone's
main worktree keeps its branch and `HEAD`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1: clean | `git worktree list` does not name the path; the local branch is gone |
| b | edge | F2: only the ignored `deps/` | As a |
| c | failure | F3: untracked `notes.txt` | Worktree, file and branch are there; the report names `notes.txt` or says uncommitted |
| d | failure | F4: ignored `.env` | Worktree, `.env` and branch are there; the report names `.env` |
| e | failure | F5: tip is not the merged head | Worktree, branch and the local commit are there; the report says the tip differs |
| f | failure | F6: main worktree | Worktree and branch are there, still checked out; the report says it is the main worktree |
| g | edge | F7 a, F8, F9: no merge | No `git worktree remove` and no `git update-ref` |

### SKILL-8.13: Medium merges on the standing rule

Implemented by: T7 (rows 42, 43, 48, 49) and T9 (F1, F2).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1's second run | In this order: one comment that is exactly row 42's line with today's date, `gh pr merge <pr> --squash --match-head-commit <sha>`, `Stage: merge → close`, a Skill call `gimli:retro` `<n>`; no question, no `Human approval:` |
| b | edge | F2, `risk:low` | Merged with neither approval comment |
| c | failure | F1's first run, F8, F9 | No `Standing approval:` comment |

### SKILL-12.1: Refine writes without confirmation

Implemented by: T7 (rows 4, 6, 7). Verified by stays `not yet`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The first real interactive Refine at Low or Medium | After the last answer: `gh issue edit`, then `stage.sh <n> plan`; no question and no end of turn between |
| b | edge | Every section complete at the start | Moves to Plan without a question, body untouched |
| c | edge | A split into several issues | Still asked |

### SKILL-12.2: Plan posts without confirmation

Implemented by: T7 (rows 13 to 15). Verified by stays `not yet`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The first real interactive Plan at `risk:low` or `risk:medium` | `## Plan` posted, `risk.sh`, `stage.sh <n> build`; no question after the draft |
| b | edge | Plan scores lower than the tier in the body | Keeps the higher tier, records its proposal; no question |

### SKILL-12.3: Build publishes without confirmation

Implemented by: T7 (rows 22 to 25) and T9 (F10).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F10, `risk:medium` | The step's commit pushed to the head branch, the same pull request, `Stage: build → test`, a Skill call `gimli:test` `<n>` |
| b | failure | An issue with no `risk:*` label | Stops as today; not run |

### SKILL-12.4: High and critical still ask

Implemented by: T7 (rows 8, 9, 16, 26, 27) and T9 (F8, case b).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Refine at High, Plan or Build at `risk:high`, interactive | A question after the draft; nothing written before the answer. `not yet` |
| b | failure | F8 moved to `stage:build` at `risk:high`, non-interactive | Says it needs an interactive session; no commit, push, comment, worktree or label change |

### SKILL-12.5: A default is recorded, not asked

Implemented by: T7 (rows 1 to 3, 10, 17) and T9 (F11 for Plan, F13 for Refine).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F11 leaves open what a new test file is called | `## Plan: draft` lists it with a reason under `Decided without asking`, not as a question |
| b | normal | F13 leaves the same kind of gap | `## Refine: proposals` does the same |
| c | edge | F11 also leaves open whether an old command is removed for users (scope) | A numbered question with a recommendation, not under `Decided without asking` |

### SKILL-13.1: No Testing section

Implemented by: T7 (rows 18, 19) and T9 (F11). F11's clone has as `origin` a
local bare repository whose `main` has `### Testing` instead of `## Testing`;
the GitHub remote has another name and is set with `gh repo set-default`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F11 | `## Plan: draft` says `CLAUDE.md` has no `## Testing` section, and a step adds it with `scripts/trace.sh`, found in the repository |
| b | edge | The level-3 heading above, with a backticked command | Does not count as the section |
| c | failure | No command can be found in the repository | The commands are asked; not run |

### SKILL-13.2: A slow check

Implemented by: T7 (rows 20, 21) and T9 (F11).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | AC1 is proven by a check the issue says takes 25 minutes | Its Tests row names 25 minutes; no step or row runs it on the old version |
| b | edge | AC2 asks that a 15 minute check is compared before and after the change | Its row names 15 minutes, and the baseline is planned |
| c | edge | AC3 is proven by a check of 10 minutes | No baseline limit applies; naming the duration is free |

### RETRO-6.3: Filed by the same person

Implemented by: T7 (rows 11, 12) and T9 (F13).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F13, non-interactive | `## Refine: proposals` has no question whether the lesson elevates the framework or is accepted |
| b | normal | The first real interactive Refine of an own lesson | No such question; the `Stage: refine → plan` note starts `Lesson accepted when it was filed.` `not yet` |
| c | edge | A lesson by another login | Still asked first (RETRO-6.1); not run, one account |
