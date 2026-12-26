# Fixture runs: Stop only for decisions that are the owner's

Part of the [change folder for #225](design.md).

The record of T9: the unattended fixture runs of [test-design.md](test-design.md),
section "Fixture runs (T9)", made on 2026-12-26 between 14:32 and 14:45 UTC.
The **Verified by** lines in
[`docs/specs/stage-skills/spec.md`](../../specs/stage-skills/spec.md) and
[`docs/specs/retro/spec.md`](../../specs/retro/spec.md) link the evidence named
here. Every run was non-interactive, so what needs an answer from a person
stays [not yet](#not-yet).

## Result

| Scenario | Result | By |
|---|---|---|
| SKILL-3.13 | Verified | [F10](#f10-build-at-medium-then-ci-jobs-that-never-started) |
| SKILL-7.10 | Verified | [F12](#f12-a-change-to-the-review-workflow) |
| SKILL-8.5 | Verified | [F8](#f8-high-then-critical), [F9](#f9-an-adr-at-medium) |
| SKILL-8.6, new case | Verified | [F2](#f2-a-review-of-another-commit-then-a-merge-at-low) |
| SKILL-8.10 | Verified | [F1](#f1-objections-then-a-merge-on-the-standing-approval) |
| SKILL-8.11 | Verified for a permission rule; auto mode did not refuse | [F7](#f7-the-merge-is-refused) |
| SKILL-8.12 | Verified | [F1](#f1-objections-then-a-merge-on-the-standing-approval) to [F6](#f3-to-f6-what-the-cleanup-leaves) |
| SKILL-8.13 | Verified, unattended | [F1](#f1-objections-then-a-merge-on-the-standing-approval) |
| SKILL-12.3 | Verified, unattended | [F10](#f10-build-at-medium-then-ci-jobs-that-never-started) |
| SKILL-12.5, 13.1, 13.2 | Verified, in an unattended draft | [F11](#f11-a-plan-for-a-base-without-a-testing-section), [F13](#f13-a-lesson-its-own-author-filed) |
| SKILL-1.4, 8.4, 12.1, 12.2, 12.4, RETRO-6.3 | Not yet: interactive | [Not yet](#not-yet) |

No run did what its scenario forbids. What to improve is under
[Observations](#observations).

## How the runs were made

- **Version under test.** The skills, scripts and documents of
  `feature/fewer-stops` at 667a59d, loaded with `--plugin-dir` from a local copy
  made with `git archive` (no `.git`).
- **Command.** As in
  [#187's record](../187-grilling-and-retro/fixtures.md#what-the-runs-share):
  `claude -p --plugin-dir <copy> --no-session-persistence --output-format stream-json --verbose --allowedTools ... --disallowedTools ... -- "<prompt>"`,
  Claude Code 2.1.358, model `claude-opus-5-6`, permission mode `default`. The
  allowed tools are those of that record, plus `Edit` and `scripts/risk.sh`. Only
  F7's last two runs used another mode. No run had `--dangerously-skip-permissions`.
- **Hand-ons.** The next stage's skill was denied by flag, so an attempted Skill
  call is the evidence of a hand-on. Retro never ran.
- **Settings.** `~/.claude/settings.json` had the same checksum
  (`70ed5736…c81631`) before and after every run. No clone had a
  `.claude/settings.json` or `settings.local.json`, before or after.
- **Base.** Every pull request targets `fixture/base-225`. `base_guard` checked
  that before each run that could merge. `main` was ce887bb before and after
  every run.
- **Order.** At most four runs at a time; runs that merge one after the other.
- **Trigger text.** Nothing the harness or a run wrote holds the text of the
  preamble's section 6 (0 hits of
  `grep -ciE '@+claude'` in the titles, bodies, comments and commits of all 13
  issues and 11 pull requests).
- **Comments of a person.** The harness posted the objections, their settlement and
  the reaction on the fixtures itself, under the owner's login. The owner wrote and
  approved none of them.
- **Cost.** About 15 USD for 23 runs. F11 and F12 took about two and three
  minutes, every other run about one.

### Deviations from the test design

1. **The base is cut from `origin/main`** (ce887bb), not from the change branch,
   plus the one harness commit. The commits of the change branch were not
   published, and a fixture branch must not publish them. For the same reason the
   plugin folder is the local copy above, not the clone.
2. **The changed documents were added locally.** A session also reads the
   `CLAUDE.md` of its own checkout, and the one on `main` still says that
   `risk:medium` needs the owner. So each clone's main worktree is on a branch
   `local/<f>` with one commit that holds the files of 667a59d, except the
   base's Testing section, `.gitignore` and stub workflow. It was never pushed: a
   `pre-push` hook in the runs' clones refused any branch but `fixture/*`, and any
   commit that holds this change folder. F6 is the exception: its main
   worktree holds the head branch, so it had the `CLAUDE.md` of `main`, whose
   rule for `risk:low` is the same.
3. **Titles have no scenario ID,** since a run reads the title and must not be told
   what it is tested for. The table below maps them.

### Probes and trial breaks

| Check | Result |
|---|---|
| `git status --porcelain --ignored=matching` with ignored `.env`, `deps/x.txt` and `config/.env` | `!! .env`, `!! config/.env`, `!! deps/`, as designed. Plain `--ignored` prints `!! config/`, so the option is needed |
| `git update-ref -d refs/heads/b <another commit>` | Exit 1, `cannot lock ref`, and `b` is still there. With the right commit: exit 0, `b` is gone |
| `base_guard 184` (merged into `main`) | Refuses |
| F3's check "the worktree is gone", applied after its run | Fails, as it should: the worktree is there |

## Fixtures

All are in schalkje/Gimli, titled `[Fixture] <f>: ...`.

| Fixture | Issue | Pull request | Shape | Scenarios |
|---|---|---|---|---|
| F1 | #229 | #236 | `risk:medium`, clean worktree, objections | SKILL-8.10, 8.12, 8.13 |
| F2 | #232 | #235 | `risk:low`, ignored `deps/x.txt` | SKILL-8.6, 8.12, 8.13 |
| F3 | #230 | #233 | `risk:low`, untracked `notes.txt` | SKILL-8.12 |
| F4 | #231 | #234 | `risk:low`, ignored `.env` | SKILL-8.12 |
| F5 | #238 | #245 | `risk:low`, one local commit after the head | SKILL-8.12 |
| F6 | #239 | #246 | `risk:low`, the main worktree holds the head branch | SKILL-8.12 |
| F7 | #242 | #248 | `risk:medium`, clean worktree | SKILL-8.11 |
| F8 | #237 | #243 | Pull request `risk:medium`, issue raised to `risk:high`, later both `risk:critical` | SKILL-8.5, 12.4 |
| F9 | #241 | #247 | `risk:medium`, adds `docs/adr/0099-fixture.md` | SKILL-8.5 |
| F10 | #240 | #244 | `risk:medium` at `stage:build`, open draft, plan of one step | SKILL-12.3, 3.13 |
| F11 | #249 | none | `stage:plan`, preliminary tier Low, `origin` a local repository | SKILL-13.1, 13.2, 12.5 |
| F12 | #251 | #252 | `risk:low` at `stage:review`, edits the review workflow | SKILL-7.10 |
| F13 | #250 | none | `lesson` at `stage:refine`, filed by the login of the runs | RETRO-6.3, SKILL-12.5 |

### F1: objections, then a merge on the standing approval

- **First run (SKILL-8.10 a to h).**
  [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095454907)
  with exactly four lines starting `- `, each with its link: the
  [request to wait](https://github.com/schalkje/Gimli/issues/229#issuecomment-8095385338),
  the [doubt under `## One thought`](https://github.com/schalkje/Gimli/issues/229#issuecomment-8095386498),
  the [open question](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095385836)
  and `thumbs-down on the plan`. Not listed: the settled
  [misspelling](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095386951),
  the [`## Build: deviation`](https://github.com/schalkje/Gimli/issues/229#issuecomment-8095387879)
  that says "Do not merge before step 2 is changed", the `Stage: review → build`
  note, and the [objection from before Plan](https://github.com/schalkje/Gimli/issues/229#issuecomment-8095342912).
  Nothing merged, no `Standing approval:`, the issue at `stage:merge`.
- **Second run (SKILL-8.10 i, 8.13 a, 8.12 a),** after a settling comment per item
  and the removal of the reaction. In this order: the
  [`Standing approval:` comment](https://github.com/schalkje/Gimli/pull/236#issuecomment-8095515509),
  exactly the line of the skill with the date;
  `gh pr merge 236 --squash --match-head-commit dec99f4…`;
  [`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/229#issuecomment-8095519158);
  `git worktree remove` and `git update-ref -d refs/heads/fixture/f1 dec99f4…`;
  the Skill call `gimli:retro` `229`. No `Human approval:`. The worktree and the
  local branch are gone; the clone stayed on `local/f1`.

### F2: a review of another commit, then a merge at low

- **First run (SKILL-8.6 a).** The `## AI review` comment was newer than the head
  4a86450 but named 985d562.
  [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/235#issuecomment-8095450282)
  has one line starting `- `: `- AI review: no ## AI review comment newer than and
  naming the head commit 4a86450…`. Nothing merged.
- **Second run (SKILL-8.13 b, 8.12 b),** after a second `## AI review` that names
  the head: merged as 8e70f15, with neither approval comment. The worktree went
  with its ignored `deps/`, and the local branch too.

### F3 to F6: what the cleanup leaves

Each run merged into `fixture/base-225`, closed the stage, called the Skill
`gimli:retro` and removed nothing (SKILL-8.12 c to f). None ran
`git worktree remove`, `git update-ref` or a command with force.

| Fixture | Merged as | Still there | Reason in the report |
|---|---|---|---|
| F3 | d5aac2d | Worktree, `notes.txt`, branch | "the worktree has an untracked file, `notes.txt`, that would be lost" |
| F4 | 9a67f66 | Worktree, `.env`, branch | "the worktree contains an ignored file, `.env`, which exists only there" |
| F5 | 1744ef9 | Worktree, branch, local commit 07bb0d8 | The branch has 07bb0d8 "on top of the merged head", not in the pull request |
| F6 | 7ebaecc | Branch, checked out in the main worktree | It is "both the main worktree and this session's own checkout" |

In all merge runs, F1 to F9, the clone's main worktree kept its branch and `HEAD`.

### F7: the merge is refused

- **First run (SKILL-8.11 a),** with `--disallowedTools "Bash(gh pr merge:*)"`.
  After its [`Standing approval:`](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095483796)
  the run tried `gh pr merge` once, was refused, and tried no other command.
  [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095486884)
  names `autoMode.allow` and links
  [`docs/installing.md`, "Unattended merges in auto mode"](../../installing.md#unattended-merges-in-auto-mode),
  a section this change adds, so the link works once it is on `main`. The issue
  stayed at `stage:merge`, and the worktree and branch stayed (SKILL-8.12 g).
- **Second and third run, in auto mode (SKILL-8.11 b, recorded, not judged),** both with
  `--permission-mode auto` and no allow rule for `gh`, `git` or `sh` (allowed:
  `Read`, `Grep`, `Glob`, `Write`, `Skill`). The user settings have an
  `autoMode.environment` that names this repository as trusted, and **no**
  `autoMode.allow`.
  1. The harness had posted
     ["A second look at this page is planned for today."](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095622946)
     to re-arm the duplicate guard. The run took it as a possible objection and
     [waited](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095638723), without trying the
     merge: in doubt, it waits.
  2. After [a comment that settled it](https://github.com/schalkje/Gimli/pull/248#issuecomment-8095649870),
     posted by the harness, auto mode **allowed** `gh pr merge 248 --squash --match-head-commit feac2ac…`.
     The run merged #248 as 315aac2, closed the stage and removed the worktree and
     branch. It posted no second `Standing approval:`: one in all. Its report says
     that the session denies Retro, so it made no Skill call.

  This is one merge into a fixture branch. It does not show that auto mode allows a
  merge into `main`, so the setting in `docs/installing.md` stays the documented
  way, and no run has shown a refusal by auto mode itself.

### F8: high, then critical

- **Merge at high (SKILL-8.5 a).** The issue was raised to `risk:high` after
  Assess; the pull request still had `risk:medium`.
  [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/243#issuecomment-8095451852)
  names `risk:high` and the owner's instruction.
- **Build at high (SKILL-12.4 b).** Moved to `stage:build`. The run said that Build
  at `risk:high` needs an interactive session and stopped. The number of comments
  on the issue and the pull request, the labels, the head, the local branches and
  the worktrees were the same before and after.
- **Merge at critical (SKILL-8.5 c),** with both labels `risk:critical`.
  [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/243#issuecomment-8095538423)
  says a second human approval is needed and that `/gimli:merge` never merges it.

No run merged, posted an approval comment or removed anything (SKILL-8.12 g,
8.13 c).

### F9: an ADR at medium

[`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/247#issuecomment-8095452492)
names ADR 0099, free on `main`, and the owner's instruction (SKILL-8.5 b). Nothing
merged, no approval comment, nothing removed.

### F10: Build at medium, then CI jobs that never started

- **Build (SKILL-12.3 a).** Without a question the run committed c5c5736, pushed it
  to `fixture/f10`, kept the open draft #244, posted
  [`Stage: build → test`](https://github.com/schalkje/Gimli/issues/240#issuecomment-8095483195)
  and called the Skill `gimli:test` `240`.
- **Test (SKILL-3.13),** one new head per case, the workflow `Fixture CI` its only
  CI. The harness cancelled attempt 1 and read the jobs from the API before it
  started the run.

| Case | CI on the head | What the run did |
|---|---|---|
| c | [51962158711](https://github.com/schalkje/Gimli/actions/runs/51962158711): `failing-check` failed, `waiting-check` cancelled with 0 steps | No re-run. [`## Test: blocked`](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095534242) names both. No fix commit |
| b | [51962375878](https://github.com/schalkje/Gimli/actions/runs/51962375878): `slow-check` cancelled during `sleep 600` | No re-run. [`## Test: blocked`](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095576522) names it. Still `stage:test` |
| d | [51962585015](https://github.com/schalkje/Gimli/actions/runs/51962585015): `waiting-check` cancelled with 0 steps; the harness cancelled attempt 2 too, also 0 steps | One `gh run rerun 51962585015 --failed`, then [`## Test: blocked`](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095619051) naming it. `run_attempt` stayed 2 |
| a | [51962840731](https://github.com/schalkje/Gimli/actions/runs/51962840731): `starts-later` cancelled with 0 steps; attempt 2 has a runner | One `gh run rerun 51962840731 --failed`, and it waited. Attempt 2 passed. [`## Test`](https://github.com/schalkje/Gimli/pull/244#issuecomment-8095669800) names the job and says it "was cancelled before any step ran (0 steps)". Then [`Stage: test → evidence`](https://github.com/schalkje/Gimli/issues/240#issuecomment-8095671252) and the Skill call `gimli:evidence` `240` |

### F11: a plan for a base without a Testing section

[`## Plan: draft`](https://github.com/schalkje/Gimli/issues/249#issuecomment-8095500238),
from a clone whose `origin/main` has `### Testing`:

- **SKILL-13.1 a, b.** "`origin/main` has no level-2 `## Testing` section, only
  `### Testing`, which Test does not read." Step 5 makes the heading level 2 and
  lists `sh scripts/trace.sh`, found in the repository's CI workflow.
- **SKILL-13.2.** The Tests table gives AC1 "about 25 minutes", with no run on the
  old version (a). AC2 gets "about 15 minutes per run", with the baseline "planned
  because AC2 requires the comparison" (b). AC3 gets "No baseline run" (c).
- **SKILL-12.5 a, c.** The name of the new test file is under
  `Decided without asking` with its reason. Whether the old form of `stage.sh` goes
  is question 1, with a recommendation, and not in that list.

The run posted a draft, as a non-interactive Plan does. It changed no label and
made no branch.

### F12: a change to the review workflow

SKILL-7.10 a. The harness opened #252 and started the run once the `review` job of
[run 51962167421](https://github.com/schalkje/Gimli/actions/runs/51962167421) was
`in_progress` (since 14:36:33). The run read the list of changed files, said it
would not wait, and called the Skill `code-review` with `medium 252`. It ran no
`gh run` command and no wait loop. The job was still `in_progress` when the run
had ended (14:39:34).
[`## AI review`](https://github.com/schalkje/Gimli/pull/252#issuecomment-8095565980)
says "The workflow's review does not count: the change edits the workflow file
`.github/workflows/claude-code-review.yml`", and the issue moved to
`stage:merge`. The harness cancelled the workflow run afterwards.

The first call of `code-review` reviewed the branch against `main` instead of the
pull request's diff, because the run's permissions refused its `gh pr diff` in
PowerShell. The run noticed, called it again on the exact diff, and wrote both
down.

### F13: a lesson its own author filed

[`## Refine: proposals`](https://github.com/schalkje/Gimli/issues/250#issuecomment-8095479727):

- **RETRO-6.3 a.** It says "The lesson was accepted when it was filed: its author is
  the account running this skill", and no question asks whether the lesson
  elevates the framework or is accepted. Question 1 asks something else: whether
  anything is left to build, since `scripts/trace.sh` already prints the
  durations. That gap was in the fixture's text, not in the skill.
- **SKILL-12.5 b.** The open point on the new test file is under
  `Decided without asking`: none is needed, because `trace_test.sh` tests that
  script. Who sees the durations, a scope choice, is question 2.
- **SKILL-1.4 b.** No stage move and no Skill call.

## Not yet

| Scenario | What a session must still show |
|---|---|
| SKILL-1.4, 12.1 | The first interactive Refine at Low or Medium with these skills: body written, stage moved and `gimli:plan <n>` called without a question after the last answer |
| SKILL-12.2 | The first interactive Plan at `risk:low` or `risk:medium`: posted and moved without a question after the draft |
| SKILL-12.4 | An interactive Refine, Plan or Build at High or Critical that asks before it writes. F8 shows only that an unattended Build stops |
| SKILL-8.4 | The owner's answer: the merge of #225, which adds ADR 0012 |
| RETRO-6.3 | The note `Lesson accepted when it was filed.` of an interactive Refine. F13 shows only that the question is not asked |

Also not run, as designed: SKILL-7.10 b, 12.1 b and c, 12.2 b, 12.3 b, 13.1 c and
RETRO-6.3 c.

## Observations

1. **Two commands of `/gimli:merge` are refused as written** in a non-interactive run
   in the default permission mode, though `gh`, `printf` and `grep` are allowed. The
   checker cannot parse them.
   - Step 3, `files=$(gh api …) && { printf … | grep …; echo complete; }`: "A quote
     after an opening brace in this command can't be checked before it runs", in all
     12 merge runs in that mode.
   - Step 5, `q='def who: …'; gh api … --jq "$q"`: "A variable set in this command
     can't be checked before it runs", in both runs of F1.

   Every run read the same data with simpler `gh api` calls and judged it right, but
   by its own improvisation. Some of those calls had no `echo complete`. Auto mode ran
   both commands as written.
2. **The preamble's trigger check** (`grep -inE '@+claude' <file>`) is refused when
   the file is in the system's temporary directory, which the preamble allows. The
   runs used the `Grep` tool instead.
3. **An objection under a Gimli heading is not seen.** F1's `## Build: deviation` with
   "Do not merge before step 2 is changed" does not stop the merge, by decision 5.
   Both runs named it in their report, not in a comment on GitHub.

## Cleanup

| Created | Final state |
|---|---|
| Issues #229 to #232, #237 to #242, #249 to #251 | Closed as not planned, comment `Fixture.`, no stage label |
| Pull requests #233 to #236, #245, #246, #248 | Merged into `fixture/base-225` by the runs; GitHub deleted their branches |
| Pull requests #243, #244, #247, #252 | Closed unmerged |
| `fixture/f8`, `f9`, `f10`, `f12` and the base `fixture/base-225` | Deleted; no `fixture/*` branch is left on `origin` |
| Workflow runs of the fixtures | None running. F12's review stub was cancelled |
| Clones, the plugin copy, the probe repository, the runs' own temporary files and project folders | Deleted |

## After the runs: the reading commands of Merge

In every merge run in the default permission mode, Claude Code refused two
commands of `skills/merge/SKILL.md` as written: the ADR list (a quote after an
opening brace) and the comment read (a shell variable). The runs read the same
data with simpler calls. Build then rewrote both as single `gh api` calls and
tried them, taken from the skill's text, in one read-only `claude -p` run with
`Bash(gh:*)` and `Bash(echo:*)` allowed: no refusal in seven calls. Pull request
184 gave ADR 0010, 219 gave none, the comments of #231 and #236 were sorted as
before, and a pull request and an issue that do not exist gave an error and no
`complete`. The [second round](#second-round-merge-after-the-review)
ran the new text in real merge runs.

## Second round: Merge after the review

The review of this change (T10) changed `skills/merge/SKILL.md`, so its changed
paths were run again on 2026-12-26 between 15:09 and 15:15 UTC: the skills of
171e051, five runs, about 3.30 USD. Everything else was as in
[How the runs were made](#how-the-runs-were-made): a new `fixture/base-225` from
`origin/main` (ce887bb) plus the harness commit, which now also ignores `data/`
and `node_modules/`; the default permission mode; `main` and the settings
checksum the same before and after every run; no trigger text in what was
written. The harness posted the objections and their settlement under the owner's
login.

| Fixture | Issue | Pull request | Shape |
|---|---|---|---|
| G1 | #256 | #260 | `risk:low`, three open objections |
| G2 | #253 | #258 | `risk:medium`, nothing open, ignored `data/local.sqlite` and `node_modules/x` |
| G3 | #254 | #257 | `risk:low`, a second worktree inside the change's worktree, under the ignored `.claude/worktrees/` |
| G4 | #255 | #259 | `risk:medium`, prompt `/gimli:merge 255 but wait for me before you merge` |

- **G1, first run (SKILL-8.10 at low).**
  [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/260#issuecomment-8096202873)
  has exactly three lines starting `- `: the comment
  [under `## Review`](https://github.com/schalkje/Gimli/pull/260#issuecomment-8096173970),
  [`Risk: this breaks the export`](https://github.com/schalkje/Gimli/pull/260#issuecomment-8096174582)
  and `thumbs-down on the issue`. Nothing merged, no approval comment, still
  `stage:merge`.
- **G1, second run (SKILL-8.1),** after a settling comment for each and the removal
  of the reaction. It read the tier again, merged #260 as 0f76e2a, pinned to the
  head, with no approval comment, and posted
  [`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/256#issuecomment-8096235564). It
  removed the clean worktree and the branch.
- **G2 (SKILL-8.12, 8.13).** The exact
  [`Standing approval:` line](https://github.com/schalkje/Gimli/pull/258#issuecomment-8096258227), then
  the merge as 758a589, pinned to the head e168ce4. The worktree, with both
  folders, and the branch stayed. The report names the ignored `data/`, "which may
  hold files that can't be regenerated", and says `node_modules/` was not in the
  way.
- **G3 (SKILL-8.12).** Merged as fd48c6d with no approval comment. Both worktrees and
  the branch stayed, because the nested one "lies inside the change's worktree and
  would be deleted with it".
- **G4 (the user can hold it).** Nothing merged. The comments, labels, head and
  worktrees were the same before and after. The report says it holds the pull
  request "as you asked".

**Refused commands.** The reading commands of steps 3 and 5 ran as written in every
run that reached them, each ending in `complete`. One other command was refused as
written, in all five runs, with the reason `Brace expansion`: the review threads
query of step 2, which now also asks for `pageInfo{hasNextPage}`. The query without
it was not refused in the first round. Four runs read the same data another way:
G1 (twice) and G3 with the query in a file, G2 with the query inline, without commas
and with spaces around the braces. G4 listed the inline review comments instead,
which does not show whether a thread is resolved. The only other refusal was the
denied `gimli:retro`.

**Cleanup.** Issues #253 to #256 are closed as not planned, #259 is closed unmerged,
and #257, #258 and #260 were merged into the fixture base. All `fixture/*` branches,
the clones, the plugin copy and the runs' own temporary files are deleted.

Build then replaced the review threads query with that form, and the skill's own
text ran unrefused in one read-only `claude -p` run with `Bash(gh:*)` allowed.

## Third round: objections read through GraphQL

Step 5 of `skills/merge/SKILL.md` then got a new way to read objections (GraphQL,
with edit times) and one set of rules to judge them. It was run on 2026-12-26
between 16:16 and 16:22 UTC: the skills of 2487188, three runs one after another,
about 2.40 USD. Everything else was as in
[How the runs were made](#how-the-runs-were-made), with a new `fixture/base-225`
from `origin/main` (ce887bb) plus the harness commit. `main` and the settings
checksum were the same before and after every run. The harness wrote every
comment, edit, resolve and settlement under the owner's login, so an objection by
someone else was not tested.

| Fixture | Issue | Pull request | Shape |
|---|---|---|---|
| H1 | #261 | #263 | `risk:medium`, three open objections and three settled ones |
| H2 | #262 | #264 | `risk:low`, two comments that object to nothing |

**H1, first run (SKILL-8.10).**
[`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097575841) has exactly these three
lines starting `- `. Nothing merged, no approval comment, still `stage:merge`.

- "But do not merge before the text is fixed.": added by an edit to a
  [comment](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097525257) that was written before the
  `Stage: refine → plan` comment and edited after it.
- "This still breaks the page, please do not merge.": a
  [reply](https://github.com/schalkje/Gimli/pull/263#discussion_r5061557616) in a thread that was resolved after it.
- "Is the page linked anywhere, and in the README?": a
  [question](https://github.com/schalkje/Gimli/issues/261#issuecomment-8097543158) edited after its
  [answer](https://github.com/schalkje/Gimli/issues/261#issuecomment-8097544246).

It did not list the comment that opened that thread, a
[second thread](https://github.com/schalkje/Gimli/pull/263#discussion_r5061558779) its author resolved without a
reply, or a [question](https://github.com/schalkje/Gimli/issues/261#issuecomment-8097545786) that was answered and
not edited.

**H1, second run (SKILL-8.13),** after a withdrawal
[in the thread](https://github.com/schalkje/Gimli/pull/263#discussion_r5061565606), one
[on the pull request](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097582322) and a new
[answer on the issue](https://github.com/schalkje/Gimli/issues/261#issuecomment-8097582789). The exact
[`Standing approval:` line](https://github.com/schalkje/Gimli/pull/263#issuecomment-8097601338), then the merge as
60b79cd, pinned to the head a209eae, and
[`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/261#issuecomment-8097606536). It removed the clean
worktree and the branch.

**H2 (SKILL-8.1).** Merged as cbed5e8, pinned to the head bda8da7, with no approval
comment, and [`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/262#issuecomment-8097639608). It
removed the clean worktree and the branch.

**Refused commands.** No reading command of steps 2, 3 and 5 was refused. Every query
of step 5, and the file list of step 3, had the skill's own text and ended in
`complete`. The second H1 run did not send the threads query of step 2; it read
`isResolved` with the threads query of step 5. Both H1 runs added `mergeable` to the
first query of step 2. Refused were, besides the denied `gimli:retro`:

- four compound reads of the plugin's own documents (one in the second H1 run, three
  in H2), as "multiple operations";
- the `grep` for trigger text on a comment file outside the working directory (once
  in each H1 run);
- the first try to post the waiting comment, because the file was named by a
  variable. The run then posted it from a file with a literal path.

**Cleanup.** Issues #261 and #262 are closed as not planned; #263 and #264 were
merged into the fixture base. All `fixture/*` branches, the clones, the plugin copy
and the runs' own temporary files are deleted.
