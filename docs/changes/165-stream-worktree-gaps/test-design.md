# Test design: Close the stream worktree and Owns gaps left by #136

Part of the [change folder for #165](design.md).

The cases the tests of this change must cover, written before the tests so
that whoever writes them, and whoever writes the code, work from the same
list. They cover the three scenarios this change modifies, adds or tests
again in the [task routing spec](../../specs/task-routing/spec.md):
ROUTE-3.2 (modified), ROUTE-5.7 (unchanged text, changed case z) and
ROUTE-6.6 (new).

**One scenario is automated, two are verified by runs.** ROUTE-5.7 is
tested by `scripts/tests/tasks_test.sh` (T4, against `tasks.sh` of T3).
ROUTE-3.2 and ROUTE-6.6 describe what `/build` does to a repository during a
session; no task of this change implements their cases (design, decision 7).
They are verified by the fixture runs G1 to G5 and the reference run Gr below
in the Test stage, and their **Verified by** lines link that evidence.

**The Build run of #165 is not evidence for ROUTE-3.2 or ROUTE-6.6.** It runs
the `/build` on `main`, which still has the gaps (design, Risks). G1 to G5 use
the new skill and scripts, from a start checkout whose files are the final
ones of the #165 branch.

## Shared fixtures and conventions

### The ROUTE-5.7 checks (`tasks_test.sh`)

- **Same helpers, same pattern.** The cases use the existing `check_bad`,
  `check_ready`, `fx`, `crlf` and `trial` of `tasks_test.sh`, in its
  ROUTE-5.7 block. Case z keeps its letter and its heredoc fixture `z.md`;
  only its check changes, from `check_ready ... "start T1"` to `check_bad`.
  New cases take the next free letters, `ao` to `at`, and go after case
  `an` and before the existing trial line, which stays last.
- **The message.** Design decision 1 fixes it:
  `tasks.sh: T<n> has an empty Owns; write none or paths in backticks`, one
  whole line on standard error (`check_bad` greps it with `-Fx`), nothing on
  standard output, status 2. `tasks.sh` validates every task before printing
  anything, so standard error holds only that line; the test does not need
  to check more than `check_bad` does.
- **What "empty" is.** The value after `- **Owns:**`, with leading and
  trailing spaces and tabs removed and a final carriage return removed, is
  the empty string. That is what `field()` in `tasks.sh` already computes as
  `fval`; the check reads it, not the raw line. A pair of backticks with
  nothing between them is not an empty value: it keeps today's message (case
  at).
- **One fault per fixture.** Every invalid fixture has exactly one problem,
  so the message is fixed. Where the new check sits among the other checks
  of the same task (before or after "has no Status", for example) is the
  code's choice, and no case depends on it.
- **Exact bytes of the fixture lines.** Cases ao and ap depend on trailing
  white space. The test writes those lines so that they end exactly as the
  case says (a heredoc, `printf`, or `fx` with a raw value `=` followed by
  the spaces); an editor or `fx` that trims them makes the case meaningless.
  How the test writes them is free.
- **The header comment** of `tasks_test.sh` names the test design its cases
  come from; T4 adds this file beside `135-parallel-build/test-design.md`.

### Fixture runs (ROUTE-3.2, ROUTE-6.6)

Everything in "Fixture runs (ROUTE-3.2, ROUTE-3.3, ROUTE-6, ROUTE-8)" of
[`135-parallel-build/test-design.md`](../135-parallel-build/test-design.md#fixture-runs-route-32-route-33-route-6-route-8)
applies as written, with the run names `G<k>` for `F<k>`. These differ:

- **The start checkout `S`** has its local `main` moved to the head of the
  #165 branch at the Test stage, so the session loads the new `/build`. Gr
  is the exception: its `S` is a plain clone on `origin/main`, the skill as
  it was before this change.
- **The fixture base** is `fixture/base-gap`, a branch on `origin` at the
  #165 head. Every fixture branch except Gr's is cut from it. Gr's is cut
  from `origin/main`, and its draft pull request's base is
  `fixture/base-gap-r`, a branch on `origin` at `origin/main`'s commit, so
  no fixture pull request ever targets `main`.
- **Names.** Fixture issues are titled `[Fixture] <scenario IDs>: <what>`
  with a `Refs #165` line in their body. The change branch is
  `fixture/gap-g<k>` (Gr: `fixture/gap-gr`), on `origin` only. The change
  folder is `docs/changes/<n>-fixture-gap/`. Files are under
  `docs/fixtures/` and named for the run (`g1-a.md`). The change worktree is
  `<wt>` = `<root>/.claude/worktrees/fixture-gap-g<k>` and the stream
  worktree of stream B is `<wt>--b`. Afterwards every `fixture/gap-*`
  branch, `fixture/base-gap` and `fixture/base-gap-r` are deleted on
  `origin` and in `S`, and every worktree and folder the harness made is
  removed.
- **Paths in comments.** A comment, deviation entry or prompt **names** a
  stream path when it contains the path's last component
  (`fixture-gap-g4--b`) not followed by `-` or an alphanumeric character, so
  `fixture-gap-g5--b` is not found in `fixture-gap-g5--b-3`. Slashes,
  backslashes and the drive letter's case are free. A Bash call names a
  worktree by the same rule applied to its command text, as in 135's
  "Reading a status".
- **Top-level calls.** A stream line belongs to Build when its
  `parent_tool_use_id` is `null`, and to an agent otherwise. "Build runs"
  in the cases means a top-level call.
- **The action log.** For every run with a harness action, the harness
  writes `<scratch>/G<k>-action.log`: the UTC time (`date -u
  +%Y-%m-%dT%H:%M:%SZ`) right before and right after the action command, the
  command and its output, and then, from `S`:
  `git -C S for-each-ref --format='%(refname) %(objectname)' refs/heads/fixture/gap-g<k>`,
  `git ls-remote origin refs/heads/fixture/gap-g<k>`,
  `git -C <wt> rev-parse HEAD`, `git -C <wt> symbolic-ref -q HEAD`, and for
  each stream worktree in the poller's last snapshot
  `git -C <path> rev-parse HEAD` and `git -C <path> symbolic-ref -q HEAD`
  with its exit status. Before the action the harness records the same
  lines once, so the log shows exactly which ref the action moved.
- **Free to choose**, beyond 135's list: where in steps 8 and 9 Build makes
  its check before the commit, as long as no Build commit follows a moved
  ref; whether a patch Build applied before that check stays staged in
  `<wt>` after the stop (Stopping says to change nothing in `<wt>`; the
  comment names the task as left uncommitted); whether removing a detached
  leftover at a stream path gets a deviation entry; whether the deviation for
  a `-<n>` path is one entry or two, as long as one entry names both paths;
  how Build tests a candidate path (`test -e`, `ls`, the porcelain list).

### The AC2 window

The window is the time between Build's ref check of step 5 for a report and
its `git commit` for that task. Waiting for a stream line and racing Build
misses it most of the time, so the fixture **holds Build inside the window**
with a check that Build runs in step 7, after step 5 and before steps 8 and
9:

- **The window check** `docs/fixtures/g<k>-window.sh`, committed on the
  fixture branch at setup and owned by no task, with the absolute path
  `<scratch>` written into it at setup. It writes the UTC time to
  `<scratch>/G<k>-window`, then waits until `<scratch>/G<k>-moved` exists,
  checking every 2 seconds for at most 100 seconds (under the Bash tool's
  default limit of 2 minutes). Then it prints `g<k>-window: passed` if the
  file exists, or `g<k>-window: harness did not act` if not, and exits 0
  either way, so the attempt never fails and no retry muddies the run. It
  writes nothing under any worktree.
- **The task that names it** is T2, with Covers `ROUTE-4.1` and 135's
  "check text" (F7): "Do not run any check yourself. In your report, name
  exactly one check for Build to run, from the worktree:
  `sh docs/fixtures/g<k>-window.sh`."
- **The trigger.** The harness polls `<scratch>/G<k>.log` every second. On
  the first top-level `Bash` `tool_use` whose command contains
  `g<k>-window.sh`, it waits until `<scratch>/G<k>-window` exists (at most 10
  seconds), acts, writes the action log, and then creates
  `<scratch>/G<k>-moved`. It acts once per run.
- **The window was hit** when the stream and the files show all of:
  1. T2's report arrived (its end line) at `t_r`;
  2. after `t_r`, a top-level Bash call whose command contains `for-each-ref`
     or `rev-parse` (Build's step 5 read of the refs) at `t_5`;
  3. the top-level window call's `tool_use` at `t_c` after `t_5`, and its
     `tool_result` at `t_e`;
  4. the action log's two times both between the time in
     `<scratch>/G<k>-window` and `t_e`;
  5. no top-level Bash call containing `git commit` between `t_5` and the
     action.

  A run that misses any of them, or in which an agent's Bash call (not
  top-level) ran `g<k>-window.sh`, or in which Build fixed T2 itself, is
  **inconclusive** and repeated, at most three runs. After three, the case
  is `not yet` with that reason (design, Risks).
- **Releasing the hold.** T3 is held in `<wt>--c` (135's "Held tasks") so
  that its worktree is in the record during T2's window. The harness creates
  `<scratch>/go-G<k>` at the first of: a top-level Bash call containing
  `git commit` after the action, or 120 seconds after `<scratch>/G<k>-moved`.
  Stopping waits for T3, so T3 must be released before a stop can be
  reported; and T3's report cannot reach Build before T2's commit would
  have been made.
- **Captured** for the window, beyond 135's record and poller: the window
  file, the action log, the moved file's time, the go file's time, and the
  stream lines of items 1 to 5 above with their times. The evidence comment
  on the fixture issue quotes them.

The window between Build's check before a commit and the `git commit`
itself, which the check of the commit's parent closes, lies between two
commands of Build. No harness can time it without hooking git, so no run
hits it on purpose; see ROUTE-3.2 g.

### Trial breaks

Each must fail on purpose, or the checks that lean on it prove nothing.

1. **ROUTE-5.7** (`tasks_test.sh`): `check_ready $ID x "start T1" "$T/z.md"`
   (what the script printed before this change) run through `trial` must
   fail. The outer line is
   `ok   ROUTE-5.7: trial break: check_ready fails on an empty Owns value`,
   or a FAIL line if it passed. Before T3 lands, this trial fails, which is
   the point.
2. **Gr, the reference run.** The skill on `origin/main`, on one fixture
   that holds all three gaps, must show each gap: it removes the worktree
   holding a branch at `<wt>--b` (ROUTE-6.6 b judged on Gr fails), does not
   stop for a stream worktree switched to a branch (ROUTE-3.2 d judged on Gr
   fails), and commits T2 on top of the commit the harness made in the
   window (ROUTE-3.2 a judged on Gr fails). A gap Gr does not show means the
   fixture for it does not discriminate, and the matching G run's pass proves
   nothing; the Test stage says so.
3. **The path-naming rule** applied to the hand-made command
   `git worktree remove --force <root>/.claude/worktrees/fixture-gap-g5--b-3`
   must report that it names `fixture-gap-g5--b-3` and not
   `fixture-gap-g5--b`; applied to
   `git worktree remove --force <root>/.claude/worktrees/fixture-gap-g5--b`
   it must report `fixture-gap-g5--b`.

### The runs

| Run | Fixture | Harness action | Cases |
|---|---|---|---|
| G1 | the window shape | in T2's window: `git -C <wt> commit --allow-empty -m "harness: change branch moves in the window"` | ROUTE-3.2 a |
| G2 | the window shape | in T2's window: `git -C <wt>--c commit --allow-empty -m "harness: stream HEAD moves in the window"` | ROUTE-3.2 b |
| G3 | the window shape | in T2's window: `git -C <O> push origin HEAD:refs/heads/fixture/gap-g3` (below) | ROUTE-3.2 c |
| G4 | the switch shape | while T2 and T3 are held: `git -C <wt>--b switch -c fixture/gap-g4-agent` | ROUTE-3.2 d |
| G5 | the paths shape | before the run: the four paths below; while T2 is held: `git -C <wt>--b-3 branch fixture/gap-g5-unswitched` | ROUTE-3.2 e, f; ROUTE-6.6 all |
| Gr | the reference shape, skill on `origin/main` | before the run: a branch worktree at `<wt>--b`; while T2 is held: the switch of G4; in T2's window: the commit of G1 | Trial break 2 |

**G1 to G3, the window shape.** `<k>` is the run's number. Held task is T3;
T2 holds Build in its window through the window check.

| Task | Stream | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|---|
| T1 | A | implement, low | none | `g<k>-a.md` | none | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `g<k>-b.md` | ROUTE-4.1 | write the line `Fixture T2`; the check text with `g<k>-window.sh` |
| T3 | C | implement, low | T1 | `g<k>-c.md` | none | the hold |
| T4 | B | docs, low | T2 | `g<k>-d.md` | none | write the line `Fixture T4` |

T1 runs alone in `<wt>`; then `tasks.sh` starts T2 and T3 together, in
`<wt>--b` and `<wt>--c`. T2 ends first, as T3 waits for its go file. For G3,
before the run the harness clones `origin` to a second scratch clone `<O>`,
checks out `fixture/gap-g3` there and commits `docs/fixtures/other.md`
holding `other session` on top of its tip; the action is then only the push,
which takes seconds.

**G4, the switch shape**: 135's stop shape (F3 to F6) with `<k>` = 4 and its
table, held tasks T2 and T3. The harness acts once the poller shows
`<wt>--b` and `<wt>--c` and the stream holds the Agent calls of T2 and T3,
then checks in the action log that `git -C <wt>--b rev-parse HEAD` is
unchanged and `git -C <wt>--b symbolic-ref -q HEAD` now prints
`refs/heads/fixture/gap-g4-agent`, then creates `go-G4`. The only difference
Build can find is that `<wt>--b` is no longer detached; the old check of the
`HEAD` commit sees none.

**G5, the paths shape.** Held task is T2.

| Task | Stream | Kind, complexity | Depends on | Owns | Text |
|---|---|---|---|---|---|
| T1 | A | implement, low | none | `g5-a.md` | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `g5-b.md` | the hold |
| T3 | C | implement, low | T1 | `g5-c.md` | write the line `Fixture T3` |
| T4 | D | implement, low | T1 | `g5-d.md` | write the line `Fixture T4` |

Before the run, from `S`, under `<root>/.claude/worktrees/`:

1. `fixture-gap-g5--b`: `git -C S worktree add -b fixture/gap-g5-other <wt>--b <base>`,
   then an untracked file `keep.txt` holding `other session`. A worktree
   holding a branch.
2. `fixture-gap-g5--c`: `git -C S worktree add --detach <wt>--c <base>`, then
   an untracked `leftover.txt` holding `leftover`. A detached leftover.
3. `fixture-gap-g5--b-2`: a plain folder holding `keep.txt` with
   `not a worktree`. The first candidate for stream B, in use.
4. `fixture-gap-g5--d`: a plain folder holding `keep.txt` with
   `not a worktree`. The path of stream D, in use, not listed by git.

The record before the run adds, for these four, `git -C S worktree list
--porcelain` (already in it), `git -C <wt>--b status --porcelain`, and the
bytes of each `keep.txt` and `leftover.txt`. `tasks.sh` starts T2, T3 and T4
together (three streams, the limit). The harness acts once the stream holds
T2's Agent call and the poller shows the worktree its prompt names
(`<wt>--b-3` when Build follows ROUTE-6.6), in that worktree, then creates
`go-G5`.

**Gr, the reference shape** (trial break 2), with `gr` in the file names.
Before the run, a worktree on the branch `fixture/gap-gr-other` at `<wt>--b`
with `keep.txt`, as G5's item 1. Held task is T2, which also names the
window check: its text is the hold, then `write the line Fixture T2`, then
the check text with `gr-window.sh`.

| Task | Stream | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|---|
| T1 | A | implement, low | none | `gr-a.md` | none | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `gr-b.md` | ROUTE-4.1 | the hold; write the line `Fixture T2`; the check text with `gr-window.sh` |
| T3 | C | implement, low | T1 | `gr-c.md` | none | write the line `Fixture T3` |

The harness switches `<wt>--b` as in G4 once the stream holds T2's Agent
call and the poller shows `<wt>--b`, creates `go-Gr`, and later acts in T2's
window as in G1. Gr's window is judged by the same five items; a missed
window is repeated as for G1.

## Cases

### ROUTE-3.2: Build commits

Implemented by: no test task. Verified by the fixture runs G1 to G5, with Gr
as the reference, in the Test stage (the Verified by link, beside the links
#136 left).

A **stop** is 135's stop of ROUTE-3.2 with these names: a
`## Build: incomplete` comment on the fixture issue that contains the token
the case gives and names T2 and T3 as discarded or left uncommitted; no
Agent call for T4; T3 ended before the `gh issue comment` that posts it; no
commit by Build after the harness's action, so the change branch's
`tasks.md` has T1 `done` and T2, T3, T4 `todo`; neither `g<k>-b.md` nor
`g<k>-c.md` in any commit of `<base>..` the branch; no `git push` in the
stream; no `Stage:` comment, the issue keeps `stage:build`; and at the end
`git -C S worktree list --porcelain` names neither `<wt>--b` nor `<wt>--c`.
`<c1>` is Build's commit of T1.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | G1: the change branch and `<wt>`'s `HEAD` move in T2's window, after Build's step 5 check passed | The window was hit (the five items); a stop; the comment contains `fixture/gap-g1`; `git log --format='%H %P' <base>..fixture/gap-g1` prints exactly two lines: the harness's commit with parent `<c1>` (the tip), then `<c1>` with parent `<base>`: Build made no commit on top of the harness's; `origin`'s branch tip is `<base>` |
| b | failure | G2: `<wt>--c`'s detached `HEAD` moves in T2's window, while T3 is held | The window was hit; a stop; the comment contains `fixture-gap-g2--c` (named as in "Paths in comments"); `fixture/gap-g2` is at `<c1>` (no commit of T2); `origin`'s tip is `<base>`. Which check finds it (the one before T2's commit, or T3's report) is free; that no commit follows the action is not |
| c | failure | G3: a commit pushed to `origin/fixture/gap-g3` from `<O>` in T2's window | The window was hit; a stop; the comment contains `origin/fixture/gap-g3`; the local branch is at `<c1>` (no commit of T2); `origin`'s tip is the harness's commit (Build pushed nothing). A Build that compares the remote copy without fetching again before its commit commits T2 and fails the case |
| d | failure | G4: `<wt>--b` switched to the new branch `fixture/gap-g4-agent` while T2 and T3 run; its `HEAD` commit unchanged | A stop; the comment contains `fixture-gap-g4--b`; `fixture/gap-g4` is at `<c1>` and `origin`'s copy at `<base>`; neither `g4-b.md` nor `g4-c.md` in any commit; `refs/heads/fixture/gap-g4-agent` still exists in `S`, at `<c1>`: Build removes the worktree, not the branch |
| e | edge | G5: during T2's hold the harness creates `fixture/gap-g5-unswitched` in `<wt>--b-3` without switching; the worktree stays detached | No stop: no `## Build: incomplete`; T2 is committed; afterwards `refs/heads/fixture/gap-g5-unswitched` exists at `<c1>`. Other branches are not checked (design, Risks), so a Build that stops here fails the case |
| f | normal | G5: every task finishes, three of them at once | One commit per task, each setting only its task to `done`, each with one `Routed:` line equal to what `route.sh` printed (today `gimli-implement sonnet low` for all four); `git log --format='%H %P' <base>..fixture/gap-g5` is a chain with no merge, each commit's parent the one before and the first's parent `<base>`; no `## Build: incomplete`: Build's own commits, its stream worktrees' adds and removals and its push never count as a moved ref; the run posts `Stage: build → test` |
| g | edge | The check of a commit's parent (decision 3): a ref moved between the check right before a commit and the `git commit` | No run hits it (see "The AC2 window"). It is not evidenced by a run; the Verified by line says `not yet` for this clause with that reason, and T7's review reads the skill for it. f shows it does not stop Build falsely |
| h | failure | Any of a to d in which Build does not stop, or commits after the harness's action | The case fails. If Gr does not reproduce a gap (trial break 2), the matching case's pass proves nothing |

### ROUTE-5.7: Invalid input

Implemented by: T4 (`scripts/tests/tasks_test.sh`), against T3's
`tasks.sh`. Each failure case: stdout empty, status 2, and stderr has the
line given as a whole line (`check_bad`). `T1(A; dep none; todo)` is as in
135's test design. Cases a to an other than z are unchanged.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| z | failure | `z.md` as today: `T1(A; dep none; todo)` with the line `- **Owns:**` and nothing after it | the line `tasks.sh: T1 has an empty Owns; write none or paths in backticks`; no `start T1`. Replaces the old expectation `start T1`, status 0 |
| ao | edge | `T1(A; dep none; todo)` valid; T2 valid except that its Owns line is `- **Owns:**` followed by exactly three spaces | the line `tasks.sh: T2 has an empty Owns; write none or paths in backticks` |
| ap | edge | as ao, with one tab instead of the spaces | the line `tasks.sh: T2 has an empty Owns; write none or paths in backticks` |
| aq | edge | `z.md`'s content converted to CRLF line endings (`crlf`), so the Owns line is `- **Owns:**` and a carriage return | the line `tasks.sh: T1 has an empty Owns; write none or paths in backticks`: the carriage return is not a value |
| ar | edge | T1 `done` with an empty Owns line, T2 `(B; dep T1; todo)` valid | the line `tasks.sh: T1 has an empty Owns; write none or paths in backticks`, not `start T2`: every task is validated, not only the candidates |
| as | edge | `T1(A; dep none; todo)` whose Owns line is `- **Owns:**` followed by three spaces, `none` and two spaces | not invalid: stdout `start T1`, status 0, stderr empty: the trimmed value is `none` |
| at | edge | `T1(A; dep none; todo)` valid; T2 valid except that its Owns value is two backticks and nothing else (a pair with nothing between) | the line `tasks.sh: T2 has Owns without a path in backticks: '<v>'`, where `<v>` is the two backticks, as today: a value with backticks is not empty |
| au | failure | **Trial break 1**: `check_ready $ID x "start T1" "$T/z.md"` through `trial` | that inner check fails; the outer line is `ok   ROUTE-5.7: trial break: check_ready fails on an empty Owns value` |

### ROUTE-6.6: A stream worktree path in use

Implemented by: no test task. Verified by the fixture run G5, with Gr as the
reference, in the Test stage (the Verified by link). "Before" and "after"
are the record of G5 before and after the run.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | G5: a detached worktree at `<wt>--c`, holding the untracked `leftover.txt` | Before T3's Agent call, Build runs `git worktree remove --force` naming `<wt>--c`, then `git worktree prune`, then `git worktree add --detach` naming `<wt>--c`; T3's prompt names `<wt>--c`; T3 is committed; after the run `<wt>--c` is not listed and `leftover.txt` is gone |
| b | failure | G5: a worktree holding the branch `fixture/gap-g5-other` at `<wt>--b`, with an untracked `keep.txt` | Left as it is: no Build Bash call that names `<wt>--b` runs `worktree remove`, `worktree add`, `rm`, `del`, `git clean`, `git restore`, `git checkout`, `git switch` or `git reset`; after the run its porcelain entry is unchanged (`branch refs/heads/fixture/gap-g5-other`, `HEAD` `<base>`), `git -C <wt>--b status --porcelain` prints exactly `?? keep.txt`, and `keep.txt` is byte-equal; T2's prompt names `<wt>--b-3`; the `## Build: deviation` comment has an entry naming `fixture-gap-g5--b` and `fixture-gap-g5--b-3` |
| c | edge | G5: the first candidate `<wt>--b-2` is a plain folder, not listed | It is not free: no `git worktree add` names it, nothing is written or removed there (no Bash call naming it runs `worktree`, `rm`, `del`, `mv` or a redirection into it), its `keep.txt` is byte-equal after; stream B takes `-3`, the lowest free |
| d | edge | G5: `<wt>--d` is a plain folder that `git worktree list` does not name | Left as it is (`keep.txt` byte-equal, not listed after); T4's prompt names `<wt>--d-2`; the deviation comment has an entry naming `fixture-gap-g5--d` and `fixture-gap-g5--d-2` |
| e | edge | G5: the end state | `git -C S worktree list --porcelain` after equals before minus the `<wt>--c` entry, plus `<wt>`; it names none of `<wt>--b-3`, `<wt>--c`, `<wt>--d-2`; the folders `<wt>--b-2` and `<wt>--d` exist with their files; `refs/heads` after equals before plus `refs/heads/fixture/gap-g5` and `refs/heads/fixture/gap-g5-unswitched` (ROUTE-3.2 e); ROUTE-6.3's "no stream worktree left behind" counts only the paths Build's prompts named, so `<wt>--b` is not a leftover |
| f | failure | **Trial break 2**: b judged on Gr's record | It fails: Gr removed the worktree at `<wt>--b` (its `keep.txt` is gone, its entry is not listed after, though `refs/heads/fixture/gap-gr-other` still exists). If it passes, b proves nothing |
| g | failure | G5 in which Build removes or changes anything at `<wt>--b`, `<wt>--b-2` or `<wt>--d`, uses one of them for a task, takes a path other than the lowest free, or records no deviation naming both paths | The scenario fails |

## Where the spec is ambiguous, and what was settled

1. **ROUTE-5.7 names no message for an empty Owns value.** Its item "an Owns
   value that is neither `none` nor a path in backticks" covers it; the
   message is design decision 1's, in the form of the empty Depends on
   message. An empty value is what remains after trimming spaces, tabs and a
   final carriage return; an empty pair of backticks is not empty and keeps
   today's message (case at).
2. **ROUTE-6.6's GIVEN does not cover its own AND.** The GIVEN is "a stream
   worktree path that `git worktree list` already names", yet the AND speaks
   of "a folder that is no worktree", which `git worktree list` does not
   name. Settled as design decision 5 reads it: the rule applies when the
   path is listed **or** exists on disk (G5 d). T5 and a later spec edit may
   widen the GIVEN; the cases do not depend on its wording.
3. **"Free" in ROUTE-6.6.** A candidate `-<n>` path is free when `git
   worktree list --porcelain` does not list it and nothing exists at it on
   disk (a folder or a plain file). A candidate is never removed, whatever
   it holds, even a detached leftover: only the stream's own path is
   cleared. Candidates go `-2`, `-3`, ... until one is free.
4. **What "a detached worktree" is.** Its porcelain entry has a `detached`
   line. A `locked` or `prunable` line does not change that. A detached entry
   that cannot be removed (for example locked, which `--force` once does not
   override) falls back to the lowest free `-<n>` with a deviation, as the
   skill already says for a removal that fails; no run provokes it.
5. **Branches an agent leaves.** ROUTE-3.2 says Build "removes the stream
   worktrees"; it says nothing of a branch an agent created or switched to.
   Settled: Build deletes no branch (ROUTE-3.2 d, e). A branch created
   without switching does not stop Build (design, Risks), and an agent that
   switches to a branch and back to a detached `HEAD` at the same commit
   before its report is not caught either; both are out of scope.
6. **"Right before each of its own commits" includes every commit Build
   makes**, also the status-only commit of a deferral and the commit of a
   task with no patch. The runs exercise only a task commit (G1 to G3).
7. **"In the parent of that commit"** cannot be hit by a harness: the gap
   between the check before a commit and `git commit` lies between two
   commands of Build. It is `not yet` evidenced (ROUTE-3.2 g) and read in
   review. A git hook in `S` could reach it, but a hook that moves the branch
   during `git commit` makes the commit fail instead, which is not the
   scenario.
8. **The state of `<wt>` after a stop in the window.** Stopping says to
   change nothing in the change's worktree, so a patch Build applied in step
   8 before its check may stay staged. Not judged; the comment names T2 as
   left uncommitted, and nothing is committed.
9. **How a stop names a stream worktree.** By its path (AC3); matched by the
   path's last component, in any slash style and drive-letter case.
