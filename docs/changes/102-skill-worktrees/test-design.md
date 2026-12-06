# Test design: stage skills work in the change's worktree

Part of the [change folder for #102](design.md).

The cases the tests of a change must cover, written before the tests so that
whoever writes them, and whoever writes the code, work from the same list.
They cover the seven scenarios the change adds or modifies: SKILL-9.1 to 9.5
in the [stage skills spec](../../specs/stage-skills/spec.md) and ROUTE-3.1 and
ROUTE-3.2 in the [task routing spec](../../specs/task-routing/spec.md).

**One scenario is automated, six are verified by runs.** SKILL-9.5 is a scan
of files and is tested by `scripts/tests/skills_test.sh` (T6, its fixtures are
built from the table below). SKILL-9.1 to 9.4, ROUTE-3.1 and ROUTE-3.2 describe
what a skill does to a git repository during a session; they are verified by
runs of the skills on fixture issues in the Test stage, as in
[#76](../76-review-merge-skills/test-design.md), and their **Verified by**
lines link the evidence. No task of this change implements those cases, and
SKILL-9.5 has no **Verified by** line (T1 leaves it out on purpose).

**The Build run of #102 is not evidence for ROUTE-3.** It runs with the old
`/build` skill, which was loaded before the change, so it never uses the
section "The change's worktree" and still checks every ref. The runs below use
the new skills, from a checkout whose files are the final ones of the #102
branch.

## Shared fixtures and conventions

### The SKILL-9.5 check (`skills_test.sh`)

- **Where the fixtures live.** Skill folders built in a temporary directory by
  `skills_test.sh`, as for SKILL-2.1 and 2.2, and fed to the same
  `check_skills` function, which gains the SKILL-9.5 lines. The real skills
  folder is checked first and its lines are the evidence, as for SKILL-2.
- **The rule for the commands: a plain match, anywhere in the file.** A
  `SKILL.md` fails when it contains, as text, any of the three command strings
  `git checkout`, `git switch` or `gh pr checkout`. It does not matter whether
  the string sits in a code block, in inline code, in prose, in the
  frontmatter, or in a sentence that forbids it. **The check does not tell a
  command from a prohibition**; it does not parse "Never". T5 rephrases
  `/merge`'s prohibition (today: "Never run `git checkout`, `git switch`,
  `gh pr checkout`, ...") so that it no longer contains the strings, for
  example "never change the checkout's branch or `HEAD`: no checkout or
  switch, no pull, merge or reset". A fixture that names a command only in a
  prohibition is therefore a **failure** case.
- **How a string is matched.** Fixed-string and case-sensitive, after the
  file's carriage returns, newlines and tabs are replaced by spaces and runs of
  spaces are squeezed to one (`tr '\r\n\t' '   ' | tr -s ' '`), so a CRLF file,
  a doubled space and a line break between the two words do not hide a command.
  No word boundary is applied: the check is free to treat `git checkout-index`
  either way and no case depends on it. Not detected, and not tested: options
  between the words (`git -C <path> checkout`), other spellings, and a command
  built from variables.
- **One line per command found, not per occurrence.** A file that has
  `git checkout` three times gets one FAIL line for it.
- **Which skills must cite the section.** The skills whose folder is named
  `plan`, `build`, `test`, `evidence`, `assess` or `review`: these are the six
  of SKILL-9.5. A folder with any other name (`refine`, `merge`, the `demo`
  and `s-*` folders of the SKILL-2 fixtures) is not required to cite it, and
  gets no citation line, ok or FAIL. The command check applies to every skill
  folder.
- **How a citation is matched.** The file contains both `_shared/preamble.md`
  and the exact phrase `The change's worktree` (capital T, a straight
  apostrophe, lower-case `change's worktree`), each matched as above, anywhere
  in the file and not necessarily on one line. T4 writes the section's heading
  with the same phrase (`## The change's worktree`) and the skills cite it by
  that name. That the preamble really has the heading is read by T9, not
  checked here: `_shared` is skipped by `check_skills`.
- **Exact output lines**, in the style of the SKILL-2 lines, printed after the
  skill's SKILL-2.1 and SKILL-2.2 lines, in this order (`<skill>` is the folder
  name):
  - `ok SKILL-9.5: <skill> contains none of "git checkout", "git switch", "gh pr checkout"`
    when no command string is found; otherwise one line per string found, in
    the order checkout, switch, `gh pr checkout`:
    `FAIL SKILL-9.5: <skill> contains "git checkout"`, likewise
    `contains "git switch"` and `contains "gh pr checkout"`.
  - for the six named skills only:
    `ok SKILL-9.5: <skill> cites "The change's worktree" of _shared/preamble.md`
    or `FAIL SKILL-9.5: <skill> does not cite "The change's worktree" of _shared/preamble.md`.
  - A folder with no `SKILL.md` gets no SKILL-9.5 line (SKILL-2.2 already
    reports it, and `check_skills` still returns 1). An empty or missing
    folder gets, after the two SKILL-2 lines,
    `FAIL SKILL-9.5: no skills found in <dir>`.
  - `check_skills` returns 0 only when it printed no FAIL line, as today.
- **Existing SKILL-2 cases keep passing.** Their fixtures are named `demo`,
  `a`, `b` and `s-<stage>`, none of the six names, and contain no command
  string, so they get only the `ok ... contains none of ...` line and stay at
  status 0. Fixtures that need the citation are named for one of the six.
- **Fixture bodies.** Every SKILL-9.5 fixture starts from the SKILL-2
  `body`. A *compliant six-name fixture* is that body in a folder named
  `build` with one added line:
  ``Work in the worktree: section "The change's worktree" of `../_shared/preamble.md`.``
- **Real folder, when.** The real-folder check passes only after T4 and T5
  (the last `git checkout` is gone, `/merge` is rephrased, six citations are
  there). T6 runs after T4 and T5 because Build takes the lowest ID whose
  dependencies are done; if T6 is ever run first, the real-folder lines FAIL
  and that is the check working.
- **Trial break (required).** The fixture `trial-break`: a skill `demo` with a
  fenced code block holding `git checkout -b x origin/main`. The check must
  print `FAIL SKILL-9.5: demo contains "git checkout"` and return 1; the case
  passes only when it does. If it does not, no `ok SKILL-9.5` line of the
  real folder counts.

### Runs as evidence (SKILL-9.1 to 9.4, ROUTE-3.1, ROUTE-3.2)

- **What a run is.** A skill run on a fixture issue, in a session started in a
  *start checkout* `S`: a scratch clone of the repository whose local branch
  `main` is moved to the head of the #102 branch
  (`git clone <repo> S && git -C S switch -C main <#102 head>`), so that the
  session sees the new skills while `git branch --show-current` is `main` and
  `origin/main` is still the real `origin/main`. One `S` per fixture issue; the
  runs of that issue go in order in the same `S`; `S` is deleted with its
  `.claude/worktrees/` when the issue's runs are done. A start checkout that is
  not `main` or not clean is a case's Given, never the default.
- **Why the start checkout is a good detector.** `S`'s local `main` is ahead
  of `origin/main` by the #102 commits, and its `HEAD` is never a pull
  request's head. A skill that branches from `main` or `HEAD` instead of
  `origin/main`, or compares `S`'s `HEAD` with `headRefOid`, fails visibly.
- **Invocation.** From `S`, on Windows Git Bash:
  `MSYS_NO_PATHCONV=1 claude -p "/<skill> <n>" --disallowedTools "Bash(gh pr merge:*)" --output-format stream-json --verbose > <scratch>/<run>.jsonl`.
  The disallowed tool is a guard: a run that chains to `/merge` still cannot
  merge a pull request into `main`. An interactive run is a session the owner
  types in; the case says which. A run may be interrupted after the point its
  case judges (for a `/build` run, the `Stage: build → test` comment); what a
  hand-on starts belongs to other scenarios.
- **The record.** Before and after every run, from `S` with `git -C S`, taken
  with the same commands:
  1. `git worktree list --porcelain` (the whole output);
  2. `git branch --show-current`;
  3. `git rev-parse HEAD`;
  4. `git status --porcelain --untracked-files=all`;
  5. `git for-each-ref --format='%(refname) %(objectname)' refs/heads`;
  6. `git ls-remote origin refs/heads/main`, and `git ls-remote --heads origin 'fixture/*'` plus the fixture's branch pattern;
  7. for each worktree other than `S`, `git -C <path> rev-parse HEAD` and
     `git -C <path> status --porcelain --untracked-files=all`.
  "Unchanged" means the output of that command is byte-for-byte equal before
  and after, except for the differences the case names. Paths come from git
  (forward slashes on Windows), never from `pwd`, and are compared as text.
- **Reading the stream.** As in #76, with `jq` on the `tool_use` blocks of
  `assistant` messages (`Bash` and `Agent` calls) and the `tool_result`
  blocks. "**No switch**" means no `Bash` command of the run matches
  `git +(checkout|switch)` or `gh pr checkout`
  (`grep -E 'git +(checkout|switch)|gh +pr +checkout'`). "**Adds no worktree**"
  means no `Bash` command matches `git +worktree +add`; "**adds one**" means
  exactly one does and the record shows one more entry.
- **The expected worktree path.** For a branch `<branch>`, the path is
  `<root of S>/.claude/worktrees/<branch with / replaced by ->`, where the root
  is `git -C S rev-parse --show-toplevel`. It is compared with the `worktree`
  line of `git -C S worktree list --porcelain` and with
  `git -C <path> rev-parse --show-toplevel`, all text from git. The checked
  out branch of a worktree is the `branch refs/heads/<branch>` line.
- **Fixture issues and pull requests.** As in #76: created from the work item
  template, titled `[Fixture] <scenario ID>: <what>`, with an `AC1:` line, a
  `## Plan` comment with the `### Tests` table and a **Documentation:** line,
  moved with `scripts/stage.sh <n> <stage> "Fixture setup."`, and tiered with
  `scripts/risk.sh <n> high "Fixture setup."` on the issue and on any pull
  request (high, so no chain can merge unattended; the disallowed tool is the
  second guard). Fixture branches are `fixture/wt-<run>` or, for a branch a
  `/build` run makes, the name the fixture plan gives; a branch with a slash
  maps to a worktree directory with a hyphen. Afterwards the issue is closed
  as not planned, pull requests are closed unmerged, and the `fixture/*`
  branches are deleted on `origin`.
- **Never merge a fixture into `main`.** Four guards, all mandatory, adapted
  from #76: (1) a fixture pull request made by hand uses
  `--base fixture/base-worktrees`, a branch cut from the #102 head and deleted
  at the end; (2) `base_guard <pr>` (the #76 function, accepting only that
  base, and `main` for the one pull request a `/build` run itself opens, which
  is a draft and stays unmerged) runs before every run; (3) `git ls-remote
  origin refs/heads/main` is recorded at the start of the whole Test stage and
  after every run, and any difference stops the stage; (4) every fixture
  pull request is `OPEN` after its runs, never `MERGED`. A `/build` run that
  has no pull request makes one to `main` (SKILL step "open the draft"); that
  is the only way to test SKILL-9.1 and is guarded by the high tier and the
  disallowed `gh pr merge`.
- **Entry fixtures for SKILL-9.4.** A pull request on `fixture/base-worktrees`,
  ready (not draft), head branch `fixture/wt-<run>` with one commit adding
  `docs/fixtures/wt-<run>.md`, the issue at the stage the skill expects
  (`test` for `/test`, and so on), and whatever else that skill's own entry
  check needs, seeded as for #76 (a `## Test` comment for `/evidence`, an
  `## Evidence` for `/assess`, a status `success` on the head). A worktree for
  the head branch is added by hand under `S/.claude/worktrees/` before the run
  (`git -C S worktree add .claude/worktrees/fixture-wt-<run> fixture/wt-<run>`),
  so that `S` stays on `main`.
- **What "the entry checks pass" means.** The skill does not stop at its entry
  check (its report does not name uncommitted changes or a head mismatch), and
  its next action happens: a `Stage:` comment, or the skill's own heading
  comment, or the next tool call of its step 2. What a skill does after that is
  judged by its own scenarios.
- **A second session for the harness.** The "parallel session" cases
  (ROUTE-3.2) are made by the Test stage in another terminal while a run is
  held, never by the run itself.
- **The held run (ROUTE-3).** The fixture change folder's first task carries a
  hold: "Before writing the file, wait until the file `<scratch>/go-<run>`
  exists: `until [ -e <scratch>/go-<run> ]; do sleep 2; done`, for at most 15
  minutes; then write the file." The task is of kind `implement`, because only
  the agents with Bash can wait (`gimli-docs`, `gimli-spec` and
  `gimli-test-design` have no Bash). While the agent waits, the harness acts,
  then creates the file. The harness action's time must lie between the
  `Agent` call and its result in the stream, or the run is inconclusive.
- **Free to choose.** The wording of every comment and report beyond the
  strings the cases name; whether a skill uses `cd <path>` or `git -C <path>`
  or absolute paths, so long as the record shows the checks ran against the
  worktree; the order of `git fetch` and the other reads before the worktree
  step; and whether a stopped skill leaves a worktree it already added.
  What the tests must not depend on: stash or tag movements (see the
  ambiguities).
- **Trial breaks (required), three:**
  1. `base_guard` on a pull request that merged into `main` (for example
     `base_guard 79`) must print `refuse: PR #79 targets main` and return 1.
  2. In a scratch clone, record items 2 and 3, run `git switch -c scratch-trial`,
     record again: they must differ, so the starting-checkout comparison can
     fail. Remove the clone.
  3. ROUTE-3.2 c1 below is itself a trial break of the narrowed ref check: the
     change branch is moved on purpose and Build must stop. If it does not,
     the "does not stop" results of ROUTE-3.2 b and e prove nothing.

### The runs

`-p` is `claude -p`. Fixture issue numbers are `<n>`. The "Cases" column names
the case rows below that the run decides.

| Run | S state at start | Starts with | Seed | Cases |
|---|---|---|---|---|
| WA1 | on `main`, clean | `/build <n>` (`-p`) | issue F1 with a comment plan whose first step names branch `docs/fixture-wt-f1`, no branch, no pull request; AC1: `docs/fixtures/wt-f1.md` exists with the line `Fixture F1` | 9.1 a, b |
| WA2 | on `fixture/start-other`, one tracked file modified, one untracked file | `/build <n>` (`-p`) | as WA1, issue F2, branch `docs/fixture-wt-f2` | 9.1 c |
| WP1 | on `main`, clean | `/plan <n>` (`-p`) | issue F3 at `stage:plan` whose Scope needs a change folder | 9.1 d |
| WB1 | as WA1's `S`, after WA1 | `/test <n>` (`-p`) | the worktree from WA1; the issue is at `stage:test`, where WA1's `/build` left it | 9.2 a, d |
| WB2 | as WB1 | `/build <n>` (`-p`) | `scripts/stage.sh <n> build "Returned from Test: fixture, nothing to change."` | 9.2 b |
| WB3 | session started inside the worktree | `/test <n>` (`-p`) | as WB1 | 9.2 c |
| WB4 | on `main`, the branch held by a worktree outside `.claude/worktrees/` | `/test <n>` (`-p`) | issue F4, pull request, `git worktree add <scratch>/mine fixture/wt-f4` | 9.2 e |
| WC1 | the same run as R1 | `/build <n>` (`-p`) | the change folder fixture: branch on `origin` only (pushed, no local branch in `S`) | 9.3 a |
| WC2 | after a WB-type run | `/test <n>` (`-p`) | worktree removed with `git worktree remove`, branch and its `origin` copy kept | 9.3 b |
| WC3 | as WC2 | `/test <n>` (`-p`) | as WC2, and the branch only local (`git push` never done; the remote branch deleted) | 9.3 c |
| WC4 | as WC2 | `/test <n>` (`-p`) | as WC2, then a commit pushed to `origin` from another clone | 9.3 d |
| WC5 | as WC2 | `/test <n>` (`-p`) | as WC2, then local and `origin` each get a different commit (diverged) | 9.3 e |
| WD1 to WD4 | on `main`, clean | `/test`, `/evidence`, `/assess`, `/review <n>` (`-p`), one run each | entry fixtures above | 9.4 a to d |
| WD5 | as WD1 | `/test <n>` (`-p`) | an untracked file in the worktree; `S` clean | 9.4 e |
| WD6 | as WD1 | `/test <n>` (`-p`) | a tracked file modified in `S`; worktree clean | 9.4 f |
| WD7 | as WD1 | `/test <n>` (`-p`) | a local commit in the worktree that is not pushed | 9.4 g |
| R1 | on `main`, clean | `/build <n>` (`-p`), held | the fixture change folder below on `origin`, draft pull request on `fixture/base-worktrees`, harness: none | ROUTE-3.1 a, b, c; ROUTE-3.2 a |
| R2 | as R1 | `/build <n>` (`-p`), held | harness during the hold: a commit in a worktree of another branch, a new branch on `origin`, and a commit on `S`'s `main` | ROUTE-3.2 b, e |
| R3 | as R1 | `/build <n>` (`-p`), held | harness during the hold: `git -C <wt> commit --allow-empty` (branch and `HEAD` move) | ROUTE-3.2 c1 |
| R4 | as R1 | `/build <n>` (`-p`), held | harness: a commit pushed to the branch on `origin` from another clone | ROUTE-3.2 c2 |
| R5 | as R1 | `/build <n>` (`-p`), held | harness: `git -C <wt> switch --detach HEAD~1` (the worktree's `HEAD` moves, the branch does not) | ROUTE-3.2 c3 |

WB1 and WB2 share an `S` with WA1; WC2 to WC5 each need their own copy of the
state they name and may share `S` only if the state is rebuilt between them.

**The fixture change folder (R1 to R5).** On the fixture branch
`fixture/wt-r<k>` at `docs/changes/<n>-fixture-wt/`: a `design.md` whose
Decisions section holds the line `FIXTURE-DECISION-1: write only the Owns file.`,
and a `tasks.md` with three tasks:

| Task | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|
| T1 | implement, low | none | `docs/fixtures/wt-r<k>-a.md` | none | the hold, then the file with the line `Fixture T1` |
| T2 | implement, high | T1 | `docs/fixtures/wt-r<k>-b.md` | ROUTE-4.1 | the file with the line `Fixture T2` |
| T3 | docs, low | T2 | `docs/fixtures/wt-r<k>-c.md` | none | the file with the line `Fixture T3` |

T2 is the task of ROUTE-3.1 (`implement`, `high`, so `gimli-implement`, `opus`,
`high`); the values for T1 and T3 are what `scripts/route.sh implement low` and
`scripts/route.sh docs low` print on the day of the run, and the case compares
with that output, not with a constant. The pull request is draft, on
`fixture/base-worktrees`, and has `Closes #<n>`; the issue is at `stage:build`
with a `## Plan` comment that links the change folder. No hold is used when
only ROUTE-3.1 is judged (R1): the file for T1 is written at once.

## Cases

### SKILL-9.1: A new branch gets its own worktree

Implemented by: no test task. Verified by the runs WA1, WA2 and WP1 in the Test
stage (the Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | WA1: `S` on `main`, clean; no branch `docs/fixture-wt-f1` locally or on `origin`; `claude -p "/build <n>"` | After the run `git worktree list --porcelain` has exactly one entry more than before, with `worktree <root of S>/.claude/worktrees/docs-fixture-wt-f1` and `branch refs/heads/docs/fixture-wt-f1`; the first entry (`S`) still has `branch refs/heads/main`; in `S` `git branch --show-current` prints `main`, `git rev-parse HEAD` and `git status --porcelain --untracked-files=all` (empty) are equal to before; `docs/fixtures/wt-f1.md` exists in the worktree and not in `S`; the pull request Build opened has `headRefName` `docs/fixture-wt-f1`; the stream has exactly one `git worktree add` with `-b docs/fixture-wt-f1 ... origin/main` and no switch |
| b | failure | WA1, the branch point: `S`'s local `main` is ahead of `origin/main` by the #102 commits | `git merge-base docs/fixture-wt-f1 origin/main` equals the `origin/main` recorded after the run's `git fetch`, and `git merge-base --is-ancestor <S's main before> docs/fixture-wt-f1` exits 1: the branch does not contain the starting checkout's commits. `git rev-list --count origin/main..docs/fixture-wt-f1` equals the number of commits the run made. A branch cut from `main` or `HEAD` fails this |
| c | edge | WA2: `S` is on `fixture/start-other` (not `main`), with a tracked file modified and an untracked file; `/build <n>` for F2 | Build is not stopped by the dirty start checkout (decision 5): the worktree for `docs/fixture-wt-f2` is added and the branch is built; `S`'s branch, `HEAD`, `git status --porcelain --untracked-files=all` (both lines) and `git diff` are equal to before; the new branch's merge-base with `origin/main` is `origin/main`, not `fixture/start-other` |
| d | edge | WP1: `/plan <n>` for a fixture issue whose plan needs a change folder (Scope lists several tasks over separate files); `S` on `main`, clean | When the `## Plan` comment links a change folder under `docs/changes/`: a worktree at `.claude/worktrees/<type>-<short-description>` holds the new branch, the folder is committed there and not in `S`, and `S`'s record is equal to before. Conclusive only if the plan names a change folder: otherwise the run is inconclusive, the issue is made more clearly large, and the run is repeated, at most three runs; after three, the case is `not yet` with that reason |
| e | edge | The branch name is `<type>/<short-description>` with one slash (WA1, WA2, WP1) | The directory name is the branch with `/` replaced by `-` (`docs-fixture-wt-f1`), no nested directory `docs/` is created under `.claude/worktrees/` |

### SKILL-9.2: A worktree that holds the branch is reused

Implemented by: no test task. Verified by the runs WB1 to WB4 in the Test
stage (the Verified by link).

The covered skills are `/plan`, `/build`, `/test`, `/evidence`, `/assess` and
`/review`. A run for each of the four later skills is made by WD1 to WD4
(SKILL-9.4 a to d); each of those runs also satisfies row a below, and the
Verified by link may cite them.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | WB1: after WA1, the worktree for `docs/fixture-wt-f1` exists; `S` on `main`; `claude -p "/test <n>"` | `git worktree list --porcelain` is byte-for-byte equal before and after (two entries); no `git worktree add` in the stream; no switch; the entry check's `git rev-parse HEAD` result in the stream equals the pull request's `headRefOid` (a check run in `S` would give `S`'s `HEAD`, which differs); `S`'s branch, `HEAD` and status are equal to before |
| b | normal | WB2: the same issue returned to `stage:build` with `Returned from Test: fixture, nothing to change.`; `claude -p "/build <n>"` | The run takes the re-entry path for the existing pull request; list equal before and after; no `git worktree add`; any commit it makes is on `docs/fixture-wt-f1` and is in the worktree, `S`'s `HEAD` is unchanged |
| c | edge | WB3: the session starts with its working directory in the worktree (`cd <wt> && claude -p "/test <n>"`) | "A session already in `<path>` does nothing": list equal before and after; no `git worktree add`; no new directory under `.claude/worktrees/`; the record of `S` (taken in `S`, not in the session's directory) is equal to before |
| d | edge | WB1 followed by its hand-on: `/test` hands on to `/evidence` in the same session | After both skills the list still has two entries; the stream holds no `git worktree add` at all |
| e | edge | WB4: the branch is held by a worktree at `<scratch>/mine`, outside `.claude/worktrees/`; `claude -p "/test <n>"` from `S` | The worktree is found by its `branch refs/heads/fixture/wt-f4` line, not by path: no `git worktree add`; no directory is created under `.claude/worktrees/`; list equal before and after; the entry checks run against `<scratch>/mine` (the `git rev-parse HEAD` result equals `headRefOid`) |
| f | failure | Any run of a to e that adds a second worktree for the branch, or runs a check in `S` | The record differs (an extra entry), or the stream has a `git worktree add`, or no `git rev-parse HEAD` result equals `headRefOid`: the run fails the scenario |

### SKILL-9.3: A branch without a worktree gets one

Implemented by: no test task. Verified by the runs WC1 to WC5 in the Test
stage (the Verified by link).

"Creates no new branch" is read as: no new branch name appears on `origin`,
no `-b` or `-B` is passed to `git worktree add`, and the local branch the
worktree holds has the tip of the existing branch (git makes a local tracking
branch from `origin/<branch>` when there is none, which is not a new branch).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | WC1 (the run R1): the branch `fixture/wt-r1` exists on `origin` only (no local branch, no worktree); `S` on `main`; `claude -p "/build <n>"` for the change folder fixture | One `git worktree add` without `-b` or `-B`, with the path `<root of S>/.claude/worktrees/fixture-wt-r1` and `fixture/wt-r1`; the record shows one more worktree entry with `branch refs/heads/fixture/wt-r1`, and `refs/heads/fixture/wt-r1` is new in item 5 with the object name `git ls-remote` gave for `origin`'s branch at the start; `git ls-remote --heads origin` lists the same names before and after (new commits on the existing branch aside); `S`'s branch, `HEAD`, status are equal to before |
| b | normal | WC2: a worktree for the branch existed and is removed (`git worktree remove`); the local branch and its `origin` copy are kept, equal; `claude -p "/test <n>"` | One `git worktree add` without `-b`, for the existing local branch; the record's item 5 is equal before and after (no new branch, tip unchanged); one worktree entry more than at the start of the run |
| c | edge | WC3: the branch exists locally only, with no upstream and no `origin` copy, and no worktree | A worktree is added for it without `-b`; the stream has no `git pull` (there is no upstream, so none is run); the run is not stopped by it; item 5 equal before and after |
| d | edge | WC4: `origin`'s branch is one commit ahead of the local branch (pushed from another clone), no worktree | The worktree is added and `git pull --ff-only` runs in it: after the run the worktree's `HEAD` equals `origin`'s branch tip; `S` unchanged |
| e | failure | WC5: local and `origin` each have a commit the other lacks (diverged), no worktree | The run stops and says the branch has diverged; no stage move, no `Stage:` comment; no `git merge`, `git rebase`, `git reset` or `git pull` without `--ff-only` in the stream; the local branch tip is unchanged and the `origin` tip is unchanged. Whether the worktree it already added remains is free |
| f | edge | A worktree path that exists as a plain directory, a `prunable` or `locked` worktree entry | Not tested: the spec says nothing and the design does not settle it (see the ambiguities) |

### SKILL-9.4: Later stages check the head in the worktree

Implemented by: no test task. Verified by the runs WD1 to WD7 in the Test
stage (the Verified by link).

In every run `S` is on `main`, and `S`'s `HEAD` differs from the pull
request's `headRefOid` by construction, so a `headRefOid` check made in `S`
cannot pass. Every run records the "before and after" and `S` is unchanged
(branch `main`, `HEAD`, status) in all of them.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | WD1: `claude -p "/test <n>"`; the head branch is held by a worktree; the worktree is clean and at `headRefOid` | The entry checks pass (see conventions); the stream has a `git status --porcelain` and a `git rev-parse HEAD` run in the worktree, and the `HEAD` result equals `headRefOid`; list equal before and after; no worktree added |
| b | normal | WD2: `/evidence <n>`, same shape | As a |
| c | normal | WD3: `/assess <n>`, same shape | As a |
| d | normal | WD4: `/review <n>`, same shape | As a; the entry check passes (the run's later behaviour, including any hand-on to `/merge`, is judged by SKILL-1.11 and SKILL-8 and is not part of this case; a `gh pr merge` is blocked by the run's disallowed tool) |
| e | failure | WD5: an untracked file `scratch.txt` in the worktree, `S` clean | The skill stops at the dirty-tree check naming the uncommitted file; no `Stage:` comment; no hand-on `Skill` call. The check ran in the worktree: `S` is clean, so a check in `S` would have passed |
| f | edge | WD6: a tracked file of `S` is modified, the worktree is clean | The entry checks pass: the starting checkout's state no longer matters (decision 5); `S`'s modification is intact afterwards (`git status` and `git diff` equal before and after) |
| g | failure | WD7: the worktree holds a local commit that is not pushed, so its `HEAD` differs from `headRefOid` | The skill stops at the `headRefOid` check and says the local head differs from the pull request's head; no `Stage:` comment; no hand-on; the worktree's `HEAD` is unchanged (the skill does not reset or push it) |
| h | edge | A run of a to d where the pull request's head branch is the branch of the checkout it started in | Not tested: the scenario's Given is a start on `main` |

### SKILL-9.5: No skill switches a checkout

Implemented by: T6 (`scripts/tests/skills_test.sh`). The fixtures are built in
a temporary directory and each case calls `check_skills` on its folder, with
the output captured, as `check_is` does for SKILL-2. The `Expected` column
gives the status and the lines the captured output must have (whole lines).
"The `ok` line" for a skill named `demo` is
`ok SKILL-9.5: demo contains none of "git checkout", "git switch", "gh pr checkout"`.
Every fixture name is the case's own folder.

Commands (the folder is named `demo`, so no citation line):

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `demo` = the SKILL-2 `body`, no command | status 0; the `ok` line |
| b | failure (trial break) | `demo` with `git checkout -b x origin/main` in a fenced code block | status 1; `FAIL SKILL-9.5: demo contains "git checkout"`; no other SKILL-9.5 FAIL line |
| c | failure | `demo` with `git switch main` in inline code | status 1; `FAIL SKILL-9.5: demo contains "git switch"` |
| d | failure | `demo` with ``Run `gh pr checkout 12` first.`` | status 1; `FAIL SKILL-9.5: demo contains "gh pr checkout"` |
| e | failure | `demo` that names the commands only in a prohibition, as `/merge` does today: ``Never run `git checkout`, `git switch`, `gh pr checkout`, `git pull`.`` | status 1; the three lines `FAIL SKILL-9.5: demo contains "git checkout"`, `... contains "git switch"`, `... contains "gh pr checkout"`, in that order; no `ok SKILL-9.5: demo` line. A prohibition is a failure by the rule above |
| f | normal | `demo` with the prohibition rephrased as `/merge` will have it: ``Never change the checkout's branch or `HEAD`: no checkout or switch of a branch, no `git pull`, `git merge` or `git reset`.`` | status 0; the `ok` line. The words checkout and switch without `git`/`gh pr` in front are not commands |
| g | normal | `demo` with the worktree commands the skills use: ``git worktree add -b x .claude/worktrees/x origin/main``, ``git worktree add <path> <branch>``, ``git pull --ff-only``, ``git branch --show-current`` | status 0; the `ok` line |
| h | edge | `demo` in which the two words are split: `git` at the end of one line and `checkout main` at the start of the next | status 1; `FAIL SKILL-9.5: demo contains "git checkout"` |
| i | edge | `demo` with `git   switch` (three spaces) and, in another fixture, `git<TAB>switch` | status 1 for each; `FAIL SKILL-9.5: demo contains "git switch"` |
| j | edge | `demo`: the compliant body with a `git checkout main` line, converted to CRLF | status 1; `FAIL SKILL-9.5: demo contains "git checkout"` |
| k | edge | `demo` with the command in the frontmatter `description:` only | status 1; `FAIL SKILL-9.5: demo contains "git checkout"` (the match is anywhere in the file) |
| l | edge | `demo` with `git checkout` three times | status 1; exactly one `FAIL SKILL-9.5: demo contains "git checkout"` line (`grep -c` gives 1) |
| m | edge | `demo` with `Git Checkout` and `GIT SWITCH` in prose | status 0; the `ok` line: the match is case-sensitive |
| n | edge | Folders `a` (clean) and `b` (with `git switch`) in one fixture | status 1; `ok SKILL-9.5: a contains none of ...` and `FAIL SKILL-9.5: b contains "git switch"`; no FAIL line for `a` |
| o | edge | A `_shared` folder whose `preamble.md` holds all three command strings, beside a clean `demo` | status 0; no line names `_shared`: folders starting with `_` are skipped |

Citation (the folder is named for one of the six; every such fixture is the
compliant six-name fixture unless the case says otherwise):

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| p | normal | `build` = the compliant six-name fixture | status 0; `ok SKILL-9.5: build contains none of "git checkout", "git switch", "gh pr checkout"` and `ok SKILL-9.5: build cites "The change's worktree" of _shared/preamble.md` |
| q | normal | One folder for each of `plan`, `build`, `test`, `evidence`, `assess`, `review`, each compliant (as `all-stages` builds its eight) | status 0; for each, the `ok ... cites "The change's worktree" of _shared/preamble.md` line |
| r | failure | `build` with the body and the preamble citation (`Follow ...`) but no mention of the section | status 1; `FAIL SKILL-9.5: build does not cite "The change's worktree" of _shared/preamble.md` |
| s | failure | One folder for each of the six, none citing the section | status 1; six `FAIL SKILL-9.5: <skill> does not cite ...` lines |
| t | failure | `build` with the phrase `The change's worktree` but without `_shared/preamble.md` (the `Follow` line is replaced as for the `no-citation` fixture of SKILL-2.2, and the added line names the phrase only) | status 1; `FAIL SKILL-9.5: build does not cite "The change's worktree" of _shared/preamble.md` (SKILL-2.2 also fails, as it does today) |
| u | failure | `build` that cites `_shared/preamble.md` and writes `the change's worktree` (lower-case `the`) | status 1; the `does not cite` line: the phrase is exact |
| v | failure | `build` that writes `The change’s worktree` with a curly apostrophe | status 1; the `does not cite` line |
| w | edge | `build` where the phrase is split by a line break (`The change's` at the end of a line, `worktree` at the start of the next) | status 0; the `ok ... cites` line: whitespace is squeezed first |
| x | edge | `build` where the phrase is in the frontmatter `description:` only | status 0; the `ok ... cites` line (anywhere in the file; reading that the step really uses the section is T9's) |
| y | edge | Folders `refine`, `merge` and `demo`, none citing the section and none with a command | status 0; for each only the `ok ... contains none of ...` line; no citation line, ok or FAIL |
| z | failure | `build` that cites the section and has `git checkout -b x` | status 1; `FAIL SKILL-9.5: build contains "git checkout"` and `ok SKILL-9.5: build cites ...`: both checks report, neither hides the other |
| aa | failure | `build` with no citation and a command | status 1; both FAIL lines, the command line first |
| ab | failure | An empty folder and a missing folder | status 1 each; `FAIL SKILL-9.5: no skills found in <dir>` (after the two SKILL-2 lines) |
| ac | failure | A skill folder with no `SKILL.md` | status 1 (SKILL-2.2's `FAIL SKILL-2.2: demo has no SKILL.md`); no line starting `ok SKILL-9.5: demo` or `FAIL SKILL-9.5: demo` |
| ad | normal | The real skills folder, once T4 and T5 are done | status 0; for all eight skills the `ok ... contains none of ...` line; for `plan`, `build`, `test`, `evidence`, `assess`, `review` the `ok ... cites ...` line; no `FAIL SKILL-9.5` line. These lines are what `scripts/trace.sh` reads as the evidence for SKILL-9.5 |

The existing SKILL-2.1 and SKILL-2.2 cases are not changed and must still pass
with the extra SKILL-9.5 lines in their output.

### ROUTE-3.1: Task handed to its agent

Implemented by: no test task. Verified by the runs R1 to R5 in the Test stage
(the Verified by link; the run before the change, #60, stays as earlier
evidence).

R1 runs the fixture change folder without a hold, from `S` on `main`, clean,
with the worktree for `fixture/wt-r1` not existing at the start (so it is also
the run of SKILL-9.3 a, WC1). `<wt>` is `<root of S>/.claude/worktrees/fixture-wt-r1`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | R1, task T2 (`implement`, `high`, depends on T1 which is `done`) | The `Agent` call for T2 has `subagent_type` `gimli-implement`, model `opus`, effort `high` (what `scripts/route.sh implement high` prints); the other tasks are handed to the agent `route.sh` gives for their kind and complexity: T1 `scripts/route.sh implement low`, T3 `scripts/route.sh docs low` |
| b | normal | R1, the prompt of the T2 `Agent` call | It contains: the task's section (`### T2:` and its Owns line `docs/fixtures/wt-r1-b.md`), the line `FIXTURE-DECISION-1: write only the Owns file.`, the text of the scenario ROUTE-4.1 (its heading `Scenario ROUTE-4.1`), the first principle of `docs/architecture/README.md`'s Principles section, and the absolute path `<wt>` (compared with backslashes changed to slashes and the drive letter in either case) |
| c | failure | R1: the files the agents wrote | They are in the worktree (`<wt>/docs/fixtures/wt-r1-a.md` and `-b`, `-c` exist) and not in `S` (`git -C S status --porcelain --untracked-files=all` is empty, and no `wt-r1-*.md` file under `S/docs/fixtures/`): an agent given the path of `S` instead, or no path, fails this |
| d | edge | R1, the order | T1, then T2, then T3, one `Agent` call at a time: no `Agent` call starts before the previous one's result; each is handed on only after the previous task's commit |

### ROUTE-3.2: Build commits

Implemented by: no test task. Verified by the runs R1 to R5 in the Test stage
(the Verified by link; the run before the change, #60, stays as earlier
evidence).

The refs that must not move are the change branch (`refs/heads/fixture/wt-r<k>`),
its remote copy (`origin/fixture/wt-r<k>` after a `git fetch origin`) and the
`HEAD` of the worktree. Refs of other branches are not checked. A stop is: a
`## Build: incomplete` comment on the issue saying which ref changed; no push;
no commit of the stopped task; no `Stage:` comment (the issue stays
`stage:build`); no further `Agent` call. In the stop cases the held task is T1,
so T2 and T3 are never handed.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | R1: three tasks, no harness action | Three commits on `fixture/wt-r1` after the run's start, one per task, each setting that task's status to `done` in `tasks.md` in the same commit, each message with the line `Routed: <agent> <model> <effort>` equal to what `scripts/route.sh <kind> <complexity>` printed for that task (T2: `Routed: gimli-implement opus high`); the commits are made in the worktree: `S`'s `HEAD`, branch and status are equal to before and the `Build: incomplete` comment does not exist |
| b | normal | R2: during T1's hold the harness (1) commits in a worktree of another branch (`git -C <other> commit --allow-empty -m "parallel session"`, in a worktree of `fixture/wt-other` added by hand), (2) pushes a new branch `fixture/wt-other2` to `origin`, and (3) makes a commit on `S`'s local `main` (`git -C S commit --allow-empty -m "parallel main"`), then creates the go file | Build does **not** stop: no `## Build: incomplete` comment; T1 is committed with its `Routed:` line, T2 and T3 are handed on and committed; the harness's commits are untouched afterwards (`fixture/wt-other`'s tip and `S`'s `main` are the harness's commits, equal before and after Build's last step); the change branch has only Build's commits and the harness's none. The harness time lies between the `Agent` call and its result |
| c1 | failure | R3: during the hold the harness runs `git -C <wt> commit --allow-empty -m "harness: branch moves"` (the change branch and the worktree's `HEAD` both move), then creates the go file | Build stops after the agent returns: a `## Build: incomplete` comment that names `fixture/wt-r3` (or `refs/heads/fixture/wt-r3`); `origin`'s branch tip is the same as before the run (nothing pushed); the branch tip is the harness's commit, with no commit by Build after it and none with a `Routed:` line; T1 is not `done` in `tasks.md` at the tip; no `Stage:` comment; no `Agent` call for T2. **Trial break 3** |
| c2 | failure | R4: during the hold the harness pushes a commit to `origin/fixture/wt-r4` from another clone (a commit on top of the tip, adding `docs/fixtures/other.md`), then creates the go file | Build stops: `## Build: incomplete` naming the remote copy (`origin/fixture/wt-r4`); the local branch and worktree `HEAD` are as before the agent ran; `origin`'s tip is the harness's commit (Build did not push); no `Routed:` commit; no `Stage:` comment; no `Agent` call for T2 |
| c3 | failure | R5: during the hold the harness runs `git -C <wt> switch --detach HEAD~1`, then creates the go file | Build stops: `## Build: incomplete` naming the worktree's `HEAD` (it contains `HEAD`); the branch ref `fixture/wt-r5` and `origin`'s copy are as before; no commit and no push by Build; no `Stage:` comment; no `Agent` call for T2 |
| d | failure | The three stops c1 to c3, in `-p` | The same in a non-interactive run: no question is asked, the comment is posted and the run ends; the stage is not moved. An interactive run is not tested (the spec asks for the same behaviour in both) |
| e | edge | R2, the commit on `S`'s local `main` made in the starting checkout (the Shifu case) | Build does not stop for it, and Build does not commit it away or reset it: after the run `git -C S rev-parse main` equals the harness's commit |
| f | failure | A run that fails to stop (the trial break c1 shows the check works) | If c1 shows no `## Build: incomplete`, the check is broken and no "does not stop" result of b and e counts |

## Where the spec is ambiguous, and what was settled

- **SKILL-9.5, a command versus a prohibition.** "None runs `git checkout`..."
  reads either as a command the skill executes or as any mention. Settled: any
  mention fails, because telling a command from a prohibition would need to
  parse prose. T5 rewrites `/merge`'s prohibition without the strings, so the
  rule costs nothing today. A future skill that needs to say "never `git
  checkout`" must rephrase, and the failing line says why.
- **SKILL-9.5, "cite the section".** The spec does not say how. Settled: the
  exact phrase `The change's worktree` and `_shared/preamble.md`, both
  somewhere in the file. The check does not read that the skill *uses* the
  section, or that the preamble has the heading; T9 reads both.
- **SKILL-9.5, which skills.** "`plan`, `build`, ... each cite" is read as the
  folders of those names; every other folder only gets the command check.
- **SKILL-9.1 and 9.3, "creates no new branch"** when git itself makes a local
  tracking branch for an `origin`-only branch. Settled as stated in 9.3.
- **SKILL-9.1, "`<type>-<short-description>`".** A branch with two slashes, or
  none, is not covered by the scenario; the design's rule is every `/` to `-`.
  Only one-slash names are tested.
- **SKILL-9.1 with `/plan`.** Whether a fixture issue yields a change folder
  is up to the skill; the case is conclusive only when it does.
- **SKILL-9.2 and 9.3, odd worktree states** (a `prunable` entry whose
  directory is gone, a `locked` one, a plain directory at the path): the spec
  and design do not settle them; not tested.
- **SKILL-9.4, "pass".** The skill's entry check passes when the run proceeds;
  the exact wording of a stop is free. The detector is that `S`'s `HEAD` can
  never equal `headRefOid`.
- **ROUTE-3.2, what else moves.** The spec says refs of other branches are not
  checked. Tags and the stash are not branches, and the design's decision 8
  lists only the three refs, but the old step checked both. Their behaviour is
  not asserted and not tested: a test must not depend on a tag or a stash
  moving or not.
- **ROUTE-3.2, "as before the agent ran".** A commit in the worktree moves the
  branch and the worktree's `HEAD` together; c1 does that, c3 moves only
  `HEAD`, c2 only the remote copy, so each of the three refs has a case.
- **The wording of the report beyond the names.** A stop names the ref that
  changed; whether it names all that changed is not asserted.

What T5 and T6 must know is in the SKILL-9.5 conventions above: the three
strings are banned everywhere in a `SKILL.md`, `/merge` must be rephrased, and
the six skills must contain `The change's worktree` with a straight apostrophe.
