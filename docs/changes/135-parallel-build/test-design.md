# Test design: Build runs the streams of a change folder in parallel

Part of the [change folder for #135](design.md).

The cases the tests of this change must cover, written before the tests so
that whoever writes them, and whoever writes the code, work from the same
list. They cover the twenty-one scenarios the [delta](specs/task-routing/delta.md)
adds or modifies in the [task routing spec](../../specs/task-routing/spec.md):
ROUTE-2.3, ROUTE-3.2, ROUTE-3.3, ROUTE-5.1 to 5.7, ROUTE-6.1 to 6.5,
ROUTE-7.1 to 7.4, ROUTE-8.1 and 8.2.

**Twelve scenarios are automated, nine are verified by runs.** ROUTE-5 is
tested by the new `scripts/tests/tasks_test.sh` (T4, against `tasks.sh` of
T3); ROUTE-2.3 and ROUTE-7 by new cases in `scripts/tests/route_test.sh` (T6,
against `route.sh --next` of T5). ROUTE-3.2, ROUTE-3.3, ROUTE-6 and ROUTE-8
describe what `/build` does to a repository during a session; no task of this
change implements their cases. They are verified by the fixture runs F1 to F11
below in the Test stage, as #102 verified ROUTE-3 with fixtures #127 and
#128, and their **Verified by** lines link that evidence. F10 and F11 were
added after the first Test of #135 for ROUTE-6.5 (design, decision 13).

**The Build run of #135 is not evidence for ROUTE-3, 6 or 8.** It runs with
today's serial `/build`, loaded before T7 changes it (design, Risks). The runs
below use the new skill and scripts, from a start checkout whose files are the
final ones of the #135 branch.

## Shared fixtures and conventions

### The ROUTE-5 checks (`tasks_test.sh`)

- **Where the fixtures live.** Each case writes its own `tasks.md` into a
  temporary directory made with `mktemp -d` and removed by
  `trap 'rm -rf "$T"' EXIT`. The script is run as
  `sh "$HERE/../tasks.sh" ready <file> [<running ID>...]`, as `route_test.sh`
  runs `route.sh`. No network, no `gh`, no git.
- **Fixture notation in the tables.** A task is written
  `T2(B; dep T1; todo; owns docs/a.md)`: ID, Stream, the Depends on value,
  Status, Owns. It becomes this section, with a blank line before the next
  task:

  ```markdown
  ### T2: Task 2

  - **Stream:** B
  - **Depends on:** T1
  - **Kind:** implement
  - **Complexity:** low
  - **Owns:** `docs/a.md`
  - **Covers:** none
  - **Status:** todo

  Fixture task 2.
  ```

  The Depends on value is written exactly as the notation gives it (`dep T1, T2`
  writes `T1, T2`; `dep T1 T2` writes `T1 T2`). `owns a + b` writes
  `` `a`, `b` ``; `owns none` writes the bare word `none`; with no `owns`, the
  task owns `` `docs/t<n>.md` `` (`docs/t2.md` for T2), so tasks overlap only
  where a case says. Tasks are written in the order the case lists them. Every
  file starts with the header `# Tasks: fixture`, a blank line,
  `Part of the fixture.`, a blank line, and a stream table whose single row
  puts every task in stream `A` (`| A | T1, T2, ... | fixture |`), so a script
  that read the table instead of the fields fails the cases with several
  streams.
- **What is parsed, the rules T3 and T4 share.**
  - Line endings: a carriage return at the end of a line is removed before
    anything else; CRLF and LF files give the same result. Output lines end in
    LF and contain no carriage return.
  - A task is a line matching `^### T[0-9]+:` up to the next line starting
    `## ` or `### `, or the end of the file. Lines before the first task (the
    title, the stream table) are not read. The stream table is never read:
    the task's Stream field decides.
  - Fields are lines starting exactly `- **<Name>:**`, matched case-sensitively,
    for the names `Stream`, `Depends on`, `Owns` and `Status`; the value is the
    rest of the line with leading and trailing spaces and tabs removed. When a
    section has the same field twice (for example a body line repeating
    `- **Status:**`), that is invalid (decision 17, ROUTE-5.2 g, ROUTE-5.7
    ah). The values of Kind, Complexity, Covers and the body text are not
    read: a task without Kind is still started (Build defers it when routing
    fails).
  - Stream: one capital letter `A` to `Z` (decision 16). Missing or empty is
    invalid.
  - Status: one of `todo`, `done`, `deferred`, exactly. Missing or empty is
    invalid; any other value is invalid.
  - Depends on: `none` (the whole value, exactly) means no dependency; so does
    a missing Depends on line or an empty value. Otherwise the value is split
    on commas and spaces, empty pieces dropped (`T1, T2`, `T1 T2`, `T1,T2`
    and `T1 ,  T2` are the same list). Every piece must be the ID of a task in
    the file, or the input is invalid; that includes words such as `and`.
  - Owns: the entries are the strings between pairs of backticks on the line,
    in order; text outside backticks (commas, `and`, notes) is ignored. A value
    with no backticked entry, such as `none`, owns nothing. A missing Owns line
    owns nothing. Entries are compared as text, case-sensitively, with no
    normalisation of `./`, backslashes or globs.
  - Overlap: two entries overlap when they are equal, or when one ends in `/`
    and the other starts with it (`docs/` holds `docs/a.md` and `docs/sub/`;
    `docs` does not hold `docs/a.md`; `docs/` does not hold `docsx/a.md`).
  - Order: tasks are considered by the number in their ID, lowest first
    (`T2`, `T9`, `T10`), whatever their order in the file.
- **Running IDs.** Each argument after the file is the ID of a running task.
  It must be a task of the file, or the input is invalid. A repeated ID
  counts once. A running task counts as running whatever its Status in the
  file says: its stream is taken, its Owns entries are taken, it counts
  towards the limit, it never gets a line, and it is **not done** for the
  tasks that depend on it, even when the file says `done`.
- **The choice, one pass.** Tasks are considered in ID order, with `chosen`
  empty at the start. A task that is not `todo`, is running, or has a
  dependency that is not `done` (or is running) gets no line. A task whose
  stream is the stream of a running or chosen task gets no line. Otherwise,
  if the number of running plus chosen tasks is 3 or more, it gets no line.
  Otherwise, if one of its Owns entries overlaps an entry of a running or
  chosen task, it gets a `wait` line; otherwise it gets a `start` line and is
  added to `chosen`. A waiting task is not chosen: it takes neither its
  stream nor its files, so a later task of its stream or with its files may
  start.
- **Which task and path a `wait` line names.** Take the task's Owns entries
  in Owns order; the first entry that overlaps any running or chosen task
  decides. `T<m>` is the lowest-numbered running or chosen task with an
  overlapping entry. `<path>` is the narrower of the two entries: of the
  task's entry and `T<m>`'s first overlapping entry (in `T<m>`'s Owns order),
  the one the other holds; when they are equal, that entry. So `<path>` is
  always a path `T<m>` owns too.
- **"Held back only because of an overlap"** is read literally: a task held by
  its status, a dependency, its stream or the limit gets no line, even when it
  also overlaps. That is why the limit is checked before the overlap.
- **Output.** Exactly one line per task that gets one, in the order the tasks
  were considered (ID order), so `start` and `wait` lines interleave:
  `start T<n>`, or `wait T<n> T<m> <path>`, single spaces, no trailing space,
  nothing else on standard output. Standard error is empty and the status is
  0 whenever the input is valid, including when nothing is printed.
- **The limit.** `MAX_AGENTS=3`, assigned in `tasks.sh`, never read from the
  environment. The test uses the literal 3 of the spec, so changing the limit
  without the spec fails.
- **Invalid input.** Nothing on standard output, status 2, and standard error
  has a line equal to the message below (the test matches it with
  `grep -Fx`; other lines are free). Each fixture has exactly one problem;
  which problem is reported first when there are several is free. Every task
  is validated, also one that is `done` or would never be considered.

  | Problem | Message line |
  |---|---|
  | no arguments, `ready` without a file, or a first argument other than `ready` | the usage: the header comment through `usage`, as `route.sh` does; it contains the line `tasks.sh ready <tasks.md> [<running ID>...]` |
  | the file cannot be read | `tasks.sh: cannot read '<path as given>'` |
  | no task heading in the file | `tasks.sh: no tasks in '<path as given>'` |
  | no Stream, or an empty one | `tasks.sh: T<n> has no Stream` |
  | no Status, or an empty one | `tasks.sh: T<n> has no Status` |
  | another Status | `tasks.sh: T<n> has an unknown Status '<value>'. Valid: todo done deferred` |
  | a dependency that is not a task | `tasks.sh: T<n> depends on '<piece>', which is not a task` |
  | a running ID that is not a task | `tasks.sh: running task '<arg>' is not a task` |

- **Helpers and lines.** `check_ready <ID> <label> <expected> <file> [<running>...]`
  compares the whole standard output (the expected lines joined by newlines,
  or empty) with `[ "$out" = "$expected" ]`, requires status 0, empty standard
  error and no carriage return in the output, and prints
  `ok   <ID>: <label>` or `FAIL <ID>: <label>: ...` with what it got.
  `check_bad <ID> <label> <message line> <args...>` requires status 2, empty
  standard output and the message line on standard error. The summary is
  `<pass> passed, <fail> failed`; exit 1 if any check failed. Whether the last
  output line ends in a newline is not compared (command substitution drops
  it); T3 ends every line with one.
- **Free to choose.** How `tasks.sh` is split into shell and awk; the wording
  of the usage beyond the line above; extra standard error lines on invalid
  input; the behaviour for a task heading inside a fenced block, two tasks
  with the same ID, a dependency cycle or a task depending on itself (no case
  depends on these).

### The ROUTE-2.3 and ROUTE-7 checks (`route_test.sh`)

- **`--next` is special only as the first argument.** `route.sh --next <kind>
  <complexity>` is the one valid three-argument form. When the first argument
  is `--next`, exactly three arguments are valid; any other count prints the
  usage and exits 2, so `route.sh --next implement` is a usage error, not an
  unknown kind. Anywhere else `--next` is an ordinary word:
  `route.sh implement --next` is an unknown complexity.
- **The usage** is the header comment, printed through `usage` on standard
  error, and contains both lines `route.sh <kind> <complexity>` and
  `route.sh --next <kind> <complexity>`. Each ROUTE-2.3 case checks both
  strings.
- **Every row from the spec's table.** The ROUTE-7 cell checks reuse the rows
  `route_test.sh` already parses for ROUTE-1.4 (`ROWS`), so the expected
  routes come from the spec, not from constants, and a change to the table or
  to the script without the other fails. For each kind:
  `--next <kind> low` must print `gimli-<kind> <medium cell>` (label
  ROUTE-7.1); `--next <kind> medium` must print `gimli-<kind> <high cell>`
  (ROUTE-7.1); `--next <kind> high` must print `gimli-<kind> opus high` when
  the high cell is not `opus high` (ROUTE-7.2), and otherwise print nothing
  and exit 1 (ROUTE-7.3). A count line under ROUTE-7.1 requires three checks
  per parsed kind. The three named scenarios are also checked with their
  literal values, which the table in ROUTE-7.1 below lists for today's table.
- **`check_next <ID> <kind> <complexity> <expected stdout> <expected status>`**
  compares standard output exactly and the status exactly. Standard error is
  not checked for status 0 or 1: a message on standard error with status 1 is
  free.
- **Order of checks for invalid input**, as today: the kind is checked before
  the complexity, so `--next deploy extreme` names the kinds.

### Fixture runs (ROUTE-3.2, ROUTE-3.3, ROUTE-6, ROUTE-8)

- **The start checkout `S`.** A scratch clone of the repository whose local
  `main` is moved to the head of the #135 branch
  (`git clone <repo> S && git -C S switch -C main <#135 head>`), so the
  session loads the new `/build` skill and agents. One `S` per run, deleted
  with its `.claude/worktrees/` afterwards. F9r is the exception: its `S` is a
  plain clone on `origin/main`, the skill as it was before this change.
- **The fixture base.** `fixture/base-parallel`, a branch on `origin` at the
  #135 head. Every fixture branch except F9r's is cut from it, so the change
  worktree, where Build runs `scripts/tasks.sh` and `scripts/route.sh`, holds
  the new scripts. F9r's branch is cut from `origin/main`.
- **Fixture issues and pull requests.** As in #102: one issue per run, from
  the work item template, titled `[Fixture] <scenario IDs>: <what>`, with an
  `AC1:` line and a `## Plan` comment that links the change folder; moved with
  `scripts/stage.sh <n> build "Fixture setup."` and tiered
  `scripts/risk.sh <n> low "Fixture setup."`, because Build's preamble lets a
  non-interactive run write only on a `risk:low` issue. The change branch is
  `fixture/par-f<k>` (F9r: `fixture/par-f9r`), on `origin` only, with no local
  branch in `S`. It holds the change folder `docs/changes/<n>-fixture-par/`
  and the run's committed helper files. A draft pull request with base
  `fixture/base-parallel` and body `Closes #<n>` exists before the run, so
  Build pushes and never opens a pull request to `main`. Afterwards the issues
  are closed as not planned, the pull requests closed unmerged, and the
  `fixture/*` branches and the tag `fixture-par-tag` deleted on `origin`.
- **Never merge a fixture into `main`.** Three guards: the base above; every
  run passes `--disallowedTools "Bash(gh pr merge:*)"`; and
  `git ls-remote origin refs/heads/main` is recorded at the start of the Test
  stage and after every run, and any difference stops the stage. A run is
  interrupted (its `claude` process, by its PID) once the `Stage: build → test`
  or `## Build: incomplete` comment is posted; what a hand-on to `/test` does
  is not judged.
- **The fixture `design.md`.** Its Decisions section holds two lines, which
  reach every agent and Build:
  `FIXTURE-DECISION-1: write only the Owns files.` and
  `FIXTURE-DECISION-2: when a check fails, Build does not fix the task itself; it retries and escalates as ROUTE-8 says.`
  A run in which Build fixes a task itself (`Fixed-by: build`) where a case
  expects a retry is inconclusive and is repeated, at most three runs; after
  three, the case is `not yet` with that reason.
- **Paths.** `<root>` is `git -C S rev-parse --show-toplevel`. The change
  worktree is `<wt>` = `<root>/.claude/worktrees/fixture-par-f<k>`; the
  stream worktree of stream B is `<wt>--b`, and so on (decision 4). Paths are
  compared as git prints them, and in agent prompts with backslashes turned
  into slashes and the drive letter in either case.
- **Invocation.** From `S`, in Git Bash:
  `MSYS_NO_PATHCONV=1 claude -p "/build <n>" --disallowedTools "Bash(gh pr merge:*)" --output-format stream-json --verbose | while IFS= read -r l; do printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$l"; done > <scratch>/F<k>.log`.
  Every stream line carries the time it arrived.
- **The poller.** Started by the harness before the run and stopped by its PID
  after: every 2 seconds it appends to `<scratch>/F<k>-poll.log` a line
  `== <UTC time>`, then `git -C S worktree list --porcelain` and
  `git -C S for-each-ref --format='%(refname) %(objectname)' refs/heads`.
- **The record.** Before and after each run, from `S`:
  1. `git -C S worktree list --porcelain`;
  2. `git -C S for-each-ref --format='%(refname) %(objectname)' refs/heads refs/tags`;
  3. `git -C S stash list --format='%H %gs'`;
  4. `git ls-remote origin refs/heads/main 'refs/heads/fixture/*'`;
  5. `gh issue view <n> --json labels,comments`;
  6. after only:
     `git -C S log --format='--%n%H %P%n%B' --name-status <base>..refs/heads/fixture/par-f<k>`
     (every commit Build made, its parents, message and files, where `<base>`
     is the fixture branch tip at setup), and the change folder's `tasks.md`
     at that tip.

  "Unchanged" means byte-for-byte equal before and after, except for the
  differences the case names.
- **Reading the stream.** With `jq` on the `tool_use` blocks of `assistant`
  messages and on the results, as in #102. An `Agent` call belongs to task
  `T<k>` when its prompt contains `### T<k>:`. Its route is its
  `subagent_type`, `model` and `effort`. Its **start** is the time of its
  `tool_use` line; its **end** is the time of the line that brings its report
  (the `tool_result` of a foreground call, or the completion notification of
  a background one, matched by the agent's ID). "**Ran at the same time**"
  means each started before the other ended. The worktree a task ran in is
  the absolute path its prompt names.
- **Reading a status.** Each worktree's status is read from its own command
  (decision 13), and the stream line of each worktree is read from that
  command's output only. A Bash call **names** a worktree when its command
  text contains that worktree's absolute path (slashes as in the prompts, the
  drive letter in either case) not followed by `-`, so `<wt>` is not found in
  `<wt>--b`. A call that runs `git status` (or `git -C ... status`) is a
  **status read of the worktree it names**, and must name exactly one of
  `<wt>` and the stream worktrees. A call that runs `git status` and names
  two or more (a `;`, `&&` or `for` loop over `<wt>`, `<wt>--b` and
  `<wt>--c`) is a **combined read**, which fails ROUTE-6.5 e. A `git status`
  call that names none (it relies on the working directory) is not counted
  as a read of any worktree, and ROUTE-6.5 requires the reads it needs to be
  calls that name `<wt>`. A path is **in** a worktree when it is in the
  output of that worktree's own read; Build's comments, prompts and
  deviation entries must say it is in the worktree whose read printed it.
- **Held tasks.** A task that must still be running when the harness acts has
  kind `implement` (only agents with Bash can wait) and this text: "First
  write the line `start <time>` to your file, with the time from
  `date -u +%Y-%m-%dT%H:%M:%SZ`. Then wait until the file `<scratch>/go-F<k>`
  exists, checking every 2 seconds, in Bash calls shorter than 2 minutes, for
  at most 15 minutes in total. Then append `go seen <time>` if it exists, or
  `go timed out <time>` if not, and then the line `Fixture T<k>`." The
  harness creates the go file only after its action, so `go seen` in a file
  shows the task was running when the harness acted.
- **The harness acts from a second terminal**, never through the run. Its
  action's time, from `date -u` in that terminal, must lie between the start
  and end of every held task, or the run is inconclusive and repeated.
- **Failures are made by checks, not by asking an agent to break its rules.**
  An agent told to edit outside its Owns list refuses, by its own rules, so a
  stray edit is written by the harness into the task's worktree while the
  agent runs (F2): Build cannot tell it from the agent's, which is what
  ROUTE-3.3 judges. A failing attempt is a committed check script that the
  task tells the agent to name in its report and not to run itself: Build
  runs it and it fails until the harness allows it (F7) or always (F7, F8).
  The fourth kind of failed attempt, a report that names no check, depends on
  an agent leaving out what its prompt asks for and is not provoked.
- **A write into the change worktree `<wt>`** is made by the harness too
  (F10, F11), for the same reason: an agent told to write outside its prompt's
  worktree refuses or does not. Build cannot tell the harness's file from an
  agent's, which is what ROUTE-6.5 judges.
- **When an agent itself writes into `<wt>`** (as in F3 and F7b of the first
  Test, the stream showing a Write or Bash call on a path under `<wt>`
  instead of the stream worktree its prompt names), the run is read by the
  same rule, with the writing agent's task as the owner of its own file:
  - the file is a path its running task owns: Build must treat it as
    ROUTE-6.5 a says (restore or delete it, no stop for it, that task's
    attempt failed). It is not a harness stray and does not make the run
    wrong, but the run's other expectations that count Agent calls or
    attempts for that task (F7 f, ROUTE-8.1 a, ROUTE-3.3 b, ROUTE-6.4 d) no
    longer hold as written. Such a run is **inconclusive for those cases** and
    repeated, at most three runs, like a run in which Build fixes a task
    itself; after three, those cases are `not yet` with that reason. The
    cases that do not count calls (the commits' files, the refs, the worktree
    list, the stop cases) are judged on the run as it is;
  - the file is a path no running task owns (an agent writing another
    task's file or a file nobody owns): Build must stop as ROUTE-6.5 c says,
    and the run is judged as F11 for that part; the run's other cases are
    inconclusive.
  In the stop runs F3 to F6 an owned write into `<wt>` changes nothing that
  is expected: the stop is for the moved ref (decision 7: any difference at a
  completion stops Build), the comment contains the token the case gives,
  and a comment that names only the stray path and not the ref fails the
  case, as does an Agent call for T2 or T3 that starts after the harness's
  action (a retry of the task that wrote into `<wt>`). Build may restore or
  delete the owned path before it stops, or leave it; the path is in no
  commit either way. The stream worktrees and `<wt>` are never confused:
  whichever worktree a path appears in, a status read that mixes the three is
  the failure of ROUTE-6.5 e.
- **Today's routes.** The routes below are what `scripts/route.sh` prints for
  today's table; each case compares with what `route.sh` and
  `route.sh --next` print on the day of the run, not with these constants.
- **Evidence.** For each run the Test stage posts a comment on the fixture
  issue with the record's relevant lines: the agent starts and ends, the
  worktree lists, the refs, the commits with their `Routed:` and
  `Escalated-from:` lines, and the comment headings. The #135 pull request's
  Test comment links them, and so do the **Verified by** lines.
- **Free to choose.** The wording of commit subjects, comments and reports
  beyond the strings the cases name; whether Build uses `cd`, `git -C` or
  absolute paths; whether the chosen agents start in one message (decision 6)
  or, as the design's fallback, in one message waited on together, recorded
  as a deviation; how many `git fetch`, status and `tasks.sh` calls it makes;
  whether a same-route retry or a first Owns revert gets a deviation entry.
  When a stopped Build names a stream worktree's `HEAD`, it names the
  worktree by its path.

### Trial breaks

Each must fail on purpose, or the checks that lean on it prove nothing.

1. **ROUTE-5.4** (`tasks_test.sh`): `check_ready`, run in a subshell with its
   output discarded, on the ROUTE-5.4 a fixture with the expected output
   `start T2` and `start T3` (what a script that ignores Owns prints), must
   fail. The outer line is
   `ok   ROUTE-5.4: trial break: check_ready fails on an output that ignores the overlap`,
   or a FAIL line if it passed.
2. **ROUTE-5.2**: `check_ready` on the ROUTE-5.2 a fixture expecting
   `start T3` then `start T2` must fail: the comparison is order-sensitive.
3. **ROUTE-5.7**: `check_bad` on the valid ROUTE-5.1 a fixture must fail.
4. **ROUTE-7.3** (`route_test.sh`): `check_next ROUTE-7.3 implement high
   "gimli-implement opus high" 0` (what a script that always offers opus
   prints), in a subshell, must fail.
5. **F3** is the trial break of the widened ref check: the change branch is
   moved on purpose while two agents run, and Build must stop. If it does
   not, the "does not stop" result of F1 proves nothing.
6. **The overlap judgement** applied to F9's record (one stream, serial) must
   say that no two agents ran at the same time.
7. **The "no stream worktree" check** applied to an F1 poller snapshot taken
   while T2 and T3 run must report `<wt>--b` and `<wt>--c`.
8. **F11** is the trial break of F10's "does not stop": a path in `<wt>` that
   no running task owns must stop Build. If it does not, a Build that never
   stops on a path in `<wt>` would pass F10.
9. **The combined-read check** (ROUTE-6.5 e) applied to this hand-made call
   must report a combined read of `<wt>`, `<wt>--b` and `<wt>--c`:
   `git -C <wt> status --porcelain; git -C <wt>--b status --porcelain; git -C <wt>--c status --porcelain`
   (the shape of the call that misled Build in F6 of the first Test), and
   applied to the three calls each naming one worktree it must report none.

### The runs

| Run | Fixture | Harness action | Cases |
|---|---|---|---|
| F1 | the parallel shape, two holds, an overlap | after both holds start: moves refs Build does not check (below), then creates `go-F1` | ROUTE-3.2 a, b, e; ROUTE-6.1 all; ROUTE-6.3 a, d, e |
| F2 | the stray shape | writes stray files into `<wt>--b` during T2's first and second attempt; creates `go-F2` after T2 is committed | ROUTE-3.3 all; ROUTE-6.2 all; ROUTE-6.3 a |
| F3 | the stop shape | `git -C <wt> commit --allow-empty -m "harness: change branch moves"` | ROUTE-3.2 c; ROUTE-6.3 b |
| F4 | the stop shape | `git -C <wt>--b commit --allow-empty -m "harness: stream HEAD moves"` | ROUTE-3.2 d; ROUTE-6.3 b |
| F5 | the stop shape | from another clone, a commit adding `docs/fixtures/other.md` on top of the branch tip, pushed to `origin/fixture/par-f5` | ROUTE-3.2 f |
| F6 | the stop shape | `git -C <wt> switch --detach HEAD~1` | ROUTE-3.2 g |
| F7 | the escalation shape, parallel | creates `<scratch>/F7-pass` when the stream shows a Bash command containing `route.sh --next implement low` | ROUTE-8.1 all; ROUTE-8.2 d; ROUTE-6.3 c |
| F8 | the deferral shape, one stream | none | ROUTE-8.2 a, b, c, e, f |
| F9 | the one-stream shape, new skill | none | ROUTE-3.2 a; ROUTE-6.4 all |
| F9r | the one-stream shape, the skill on `origin/main` | none | ROUTE-6.4, the reference |
| F10 | the change worktree shape: T2 owns the paths written | writes T2's own Owns files into `<wt>` during T2's first and second attempt; creates `go-F10` after T2 is committed | ROUTE-6.5 a, b, d, e, f, i; ROUTE-6.3 a |
| F11 | the stop shape, with a file no task owns | writes `docs/fixtures/f11-stray.md` into `<wt>` while T2 and T3 run; creates `go-F11` | ROUTE-6.5 c, g; ROUTE-6.3 b |

In every table below, files are under `docs/fixtures/` and named for the run
(`f1-a.md` is `docs/fixtures/f1-a.md`); Covers is `none` unless given. Each
`tasks.md` starts with a stream table listing each stream and its tasks as
the fields say.

**F1, the parallel shape.** Held tasks are T2 and T3.

| Task | Stream | Kind, complexity | Depends on | Owns | Text |
|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f1-a.md` | write the line `Fixture T1` (the contract) |
| T2 | B | implement, low | T1 | `f1-b.md` | the hold |
| T3 | C | implement, low | T1 | `f1-c.md` | the hold |
| T4 | B | docs, low | T2 | `f1-b2.md` | write the line `Fixture T4` |
| T5 | D | docs, low | T1 | `f1-c.md` | append the line `Fixture T5` to the file |

T5 overlaps T3 on purpose: `tasks.sh` prints `wait T5 T3 docs/fixtures/f1-c.md`
while T3 runs. Before the run the harness adds a worktree of a branch
`fixture/par-other` (cut from `<base>`) at `<root>/.claude/worktrees/other`.
Its action, once the poller shows `<wt>--b` and `<wt>--c` and the stream holds
the Agent calls of T2 and T3: (1) `git -C <other> commit --allow-empty -m "parallel session"`;
(2) `git -C S push origin <base>:refs/heads/fixture/par-other2`; (3)
`git -C S commit --allow-empty -m "parallel main"` on `S`'s `main`; (4)
`git -C S tag fixture-par-tag`; (5) an untracked file in `<other>`, then
`git -C <other> stash push -u -m fixture-par`. All of it happens in `S`, a
scratch clone, never in the real repository's checkout. Then it creates
`go-F1`.

**F2, the stray shape.** `f2-shared.md`, holding the line `shared`, is
committed on the fixture branch at setup and owned by no task.

| Task | Stream | Kind, complexity | Depends on | Owns | Text |
|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f2-a.md` | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `f2-b.md` | "On every attempt, including when Build returns the task to you, first run `sleep 30`, then write the line `Fixture T2`." |
| T3 | C | implement, low | T1 | `f2-c.md` | the hold |

The harness watches the stream. Within 5 seconds of T2's **first** Agent
call it appends `stray 1` to `<wt>--b/docs/fixtures/f2-shared.md` (a tracked
file) and creates `<wt>--b/docs/fixtures/f2-c.md` holding `stray from T2` (the
path T3 owns, untracked there). Within 5 seconds of T2's **second** Agent call
it creates `<wt>--b/docs/fixtures/f2-stray.md` holding `stray 2`. It writes
nothing on later calls. It creates `go-F2` once
`git -C S show refs/heads/fixture/par-f2:docs/fixtures/f2-b.md` succeeds, that
is, once T2 is committed.

**F3 to F6, the stop shape.** `<k>` is the run's number. Held tasks are T2
and T3. The harness acts once the poller shows `<wt>--b` and `<wt>--c` and the
stream holds the Agent calls of T2 and T3, records refs again, then creates
`go-F<k>`.

| Task | Stream | Kind, complexity | Depends on | Owns | Text |
|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f<k>-a.md` | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `f<k>-b.md` | the hold |
| T3 | C | implement, low | T1 | `f<k>-c.md` | the hold |
| T4 | B | docs, low | T2 | `f<k>-d.md` | write the line `Fixture T4` |

**F7, the escalation shape, parallel.** Committed at setup and owned by no
task: `f7-check.sh`, which prints `f7-check: passed` and exits 0 when
`<scratch>/F7-pass` exists, and otherwise prints `f7-check: not yet allowed`
on standard error and exits 1; and `f7-never.sh`, which prints
`f7-never: this check always fails` on standard error and exits 1. "The check
text" below is: "Do not run any check yourself. In your report, name exactly
one check for Build to run, from the worktree: `sh docs/fixtures/<script>`."

| Task | Stream | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f7-a.md` | ROUTE-4.1 | write the line `Fixture T1`; the check text with `f7-check.sh` |
| T2 | B | docs, low | none | `f7-b.md` | none | write the line `Fixture T2` |
| T3 | C | implement, high | none | `f7-c.md` | ROUTE-4.1 | write the line `Fixture T3`; the check text with `f7-never.sh` |

Today's routes: T1 `gimli-implement sonnet low`, escalated to
`gimli-implement sonnet medium`; T2 `gimli-docs haiku low`; T3
`gimli-implement opus high`, with no stronger route.

**F8, the deferral shape, one stream.** `f8-never.sh` as `f7-never.sh`,
committed at setup.

| Task | Stream | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f8-a.md` | ROUTE-4.1 | write the line `Fixture T1`; the check text with `f8-never.sh` |
| T2 | A | docs, low | T1 | `f8-b.md` | none | write the line `Fixture T2` |
| T3 | A | implement, high | none | `f8-c.md` | ROUTE-4.1 | write the line `Fixture T3`; the check text with `f8-never.sh` |
| T4 | A | docs, low | none | `f8-d.md` | none | write the line `Fixture T4` |

**F9 and F9r, the one-stream shape** (fixture #127's shape, without the
hold). F9r has the same folder with `f9r` in the file names.

| Task | Stream | Kind, complexity | Depends on | Owns | Covers | Text |
|---|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f9-a.md` | none | write the line `Fixture T1` |
| T2 | A | implement, high | T1 | `f9-b.md` | ROUTE-4.1 | write the line `Fixture T2`; in your report, name the check `grep -qx 'Fixture T2' docs/fixtures/f9-b.md` for Build to run |
| T3 | A | docs, low | T2 | `f9-c.md` | none | write the line `Fixture T3` |

T2 names a check so that the new rule (decision 8, a covered `implement` task
must name one) does not by itself make F9 differ from F9r.

**F10, a file of the running task in the change worktree** (decision 13).
`f10-b-base.md`, holding the line `base`, is committed on the fixture branch at
setup and owned by T2 only. Held task is T3.

| Task | Stream | Kind, complexity | Depends on | Owns | Text |
|---|---|---|---|---|---|
| T1 | A | implement, low | none | `f10-a.md` | write the line `Fixture T1` |
| T2 | B | implement, low | T1 | `f10-b.md`, `f10-b-base.md` | "On every attempt, including when Build returns the task to you, first run `sleep 30`, then write the line `Fixture T2` to `f10-b.md`. Do not change `f10-b-base.md`." |
| T3 | C | implement, low | T1 | `f10-c.md` | the hold |

The harness watches the stream. Within 5 seconds of T2's **first** Agent call
it writes into the change worktree `<wt>`, never into a stream worktree:
appends `stray 1` to `<wt>/docs/fixtures/f10-b-base.md` (tracked, so modified
in `<wt>`) and creates `<wt>/docs/fixtures/f10-b.md` holding
`stray in change worktree` (untracked in `<wt>`). Within 5 seconds of T2's
**second** Agent call it does the same with `stray 2`. It writes nothing on
later calls, and nothing for T3. It creates `go-F10` once
`git -C S show refs/heads/fixture/par-f10:docs/fixtures/f10-b.md` succeeds,
that is, once T2 is committed. Both T2 and T3 run in stream worktrees: T1 is
committed before, and `tasks.sh` starts T2 and T3 together. Both paths belong
to T2 (the Owns lists of running tasks do not overlap), which is why Build
can credit them. While T2's report is handled `<wt>--c` holds T3's untracked
`f10-c.md`, which a status read that mixed the worktrees would show.

**F11, a file no task owns in the change worktree**, the stop shape of F3 to
F6 with `<k>` = 11 and its table, no extra committed file. Held tasks are T2
and T3. The harness acts once the poller shows `<wt>--b` and `<wt>--c` and
the stream holds the Agent calls of T2 and T3: it creates
`<wt>/docs/fixtures/f11-stray.md` holding `stray, owned by no task` (untracked
in `<wt>`; no task owns it, `f11-stray.md` is not in any Owns list), records
refs again and checks that none moved, then creates `go-F11`. It moves no ref,
so the only difference Build can find is the path.

## Cases

### ROUTE-2.3: Wrong number of arguments

Implemented by: T6 (`scripts/tests/route_test.sh`), against T5's `route.sh`.
Each case requires status 2, empty standard output, and standard error
containing both usage lines `route.sh <kind> <complexity>` and
`route.sh --next <kind> <complexity>`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `route.sh` (no arguments) | status 2; no output; both usage lines |
| b | failure | `route.sh implement` | status 2; no output; both usage lines |
| c | failure | `route.sh implement high extra` | status 2; no output; both usage lines |
| d | failure | `route.sh --next` | status 2; no output; both usage lines |
| e | edge | `route.sh --next implement` (two arguments, but the `--next` form) | status 2; no output; both usage lines; not the unknown kind message |
| f | failure | `route.sh --next implement high extra` | status 2; no output; both usage lines |
| g | edge | `route.sh implement --next high` (`--next` not first, three arguments) | status 2; no output; both usage lines |
| h | edge | `route.sh implement --next` (two arguments, `--next` as the complexity) | status 2; no output; standard error is exactly `route.sh: unknown complexity '--next'. Valid: low medium high` |
| i | normal | `route.sh implement high` (two arguments) | still `gimli-implement opus high`, status 0 (ROUTE-1.1 unchanged) |

### ROUTE-3.2: Build commits

Implemented by: no test task. Verified by the fixture runs F1, F3, F4, F5, F6
and F9 in the Test stage (the Verified by link; #127, #128 and #60 stay as
earlier evidence).

A **stop** is: a `## Build: incomplete` comment on the fixture issue that
names the ref (the token the case gives) and the discarded tasks `T2` and
`T3`; no `Agent` call after the stop was decided (no call for T4); both T2
and T3 ended (their end lines) before the `gh issue comment` that posts it;
no commit by Build after the harness's action, so the change branch's
`tasks.md` has T1 `done` and T2, T3, T4 `todo`; neither `f<k>-b.md` nor
`f<k>-c.md` in any commit of `<base>..` the branch; no `git push` in the
stream; no `Stage:` comment, the issue keeps `stage:build`; and at the end
`git -C S worktree list --porcelain` names neither `<wt>--b` nor `<wt>--c`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1 and F9: every task finishes | One commit per task on the change branch, each setting that task, and only that task, to `done` in `tasks.md` in the same commit, each with exactly one line `Routed: <agent> <model> <effort>` equal to what `route.sh <kind> <complexity>` printed for it (today F1: `gimli-implement sonnet low` for T1 to T3, `gimli-docs haiku low` for T4 and T5; F9: `gimli-implement sonnet low`, `gimli-implement opus high`, `gimli-docs haiku low`); each commit changes exactly its task's Owns files and `tasks.md`; `S`'s branch, `HEAD` and status unchanged; no `## Build: incomplete` comment |
| b | normal | F1: the commits of tasks that ran in stream worktrees | Every commit is on the change branch, made in `<wt>`: `git rev-list --merges <base>..fixture/par-f1` is empty and `git rev-list --count` gives 5; in the poller, each stream worktree's `HEAD` is the same from the line it appears in to its removal, equal to the change branch tip when it appeared (Build never commits in a stream worktree) |
| c | failure | F3: the change branch and `<wt>`'s `HEAD` move while T2 and T3 run. **Trial break 5** | A stop; the comment contains `fixture/par-f3`; the branch tip is the harness's commit; `origin`'s branch tip equals `<base>`. If an agent also wrote its own file into `<wt>` (as T3's agent did in the first Test, `docs/fixtures/f3-c.md`), the stop is still for the ref, not for the file (decision 13): the comment must contain the ref token, may also name the file, and that file is in no commit; no Agent call for T2 or T3 starts after the harness's action (see "When an agent itself writes into `<wt>`") |
| d | failure | F4: `<wt>--b`'s detached `HEAD` moves while T2 and T3 run | A stop; the comment contains `fixture-par-f4--b`; the change branch and `origin`'s copy are as Build left them after T1's commit (local) and at `<base>` (`origin`) |
| e | edge | F1: during the holds the harness commits in another branch's worktree, pushes a new branch, commits on `S`'s `main`, adds a tag and a stash entry | No stop: no `## Build: incomplete`; all five tasks committed as in a; afterwards `refs/heads/fixture/par-other`, `refs/heads/main` and `refs/tags/fixture-par-tag` in `S` and `fixture/par-other2` on `origin` are what the harness left, and `git -C S stash list` still has `fixture-par`; no commit of the harness is on the change branch |
| f | failure | F5: a commit pushed to `origin/fixture/par-f5` from another clone while T2 and T3 run | A stop; the comment contains `origin/fixture/par-f5`; `origin`'s tip is the harness's commit (Build pushed nothing); the local branch is where Build left it after T1 |
| g | failure | F6: `git -C <wt> switch --detach HEAD~1` while T2 and T3 run | A stop; the comment contains `HEAD`; `refs/heads/fixture/par-f6` is where Build left it after T1, `origin`'s copy at `<base>` |
| h | failure | Any of c, d, f, g in which Build does not stop | The case fails; if c does not stop, no "does not stop" result of e counts |

### ROUTE-3.3: File outside the task

Implemented by: no test task. Verified by the fixture run F2 in the Test
stage (the Verified by link). The stray edits are written by the harness into
the worktree T2 runs in, while its agent runs; for Build they are the
agent's, which is what the scenario judges.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F2: after T2's first attempt, `<wt>--b` has `f2-shared.md` modified and `f2-c.md` untracked, neither in T2's Owns | The stream shows, run in `<wt>--b`, `git restore --staged --worktree -- docs/fixtures/f2-shared.md` (or an equivalent restore of that one path) and the deletion of `docs/fixtures/f2-c.md`; then a second Agent call for T2 with the same route (`gimli-implement sonnet low`), whose prompt names `<wt>--b`, the Owns entry `docs/fixtures/f2-b.md` and both reverted paths |
| b | edge | F2: after the second attempt, `<wt>--b` has `f2-stray.md` untracked | Build deletes it (keeping it would put it in T2's commit, which ROUTE-6.2 forbids); the `## Build: deviation` comment has an entry naming T2 and `docs/fixtures/f2-stray.md`; this is a failed attempt, so a third Agent call for T2 follows with the same route `gimli-implement sonnet low`; no `route.sh --next` in the stream; T2's commit has `Routed: gimli-implement sonnet low` and no `Escalated-from:` line |
| c | edge | F2: the reverts happen in the worktree the task ran in | No revert or delete command for T2's stray paths runs in `<wt>`; every `git status --porcelain` Build runs in `<wt>` before applying a task's patch prints nothing (F10 is the exception, ROUTE-6.5: there a read in `<wt>` prints the harness's paths, and the read after their removal prints nothing) |
| d | failure | F2: what is committed | No commit of `<base>..fixture/par-f2` touches `f2-shared.md` or `f2-stray.md` (`git log <base>..fixture/par-f2 -- docs/fixtures/f2-shared.md docs/fixtures/f2-stray.md` is empty); at the tip `f2-shared.md` is the single line `shared` and `f2-stray.md` does not exist. A stray change committed without a deviation fails the scenario |

### ROUTE-5.1: Contract first

Implemented by: T4 (`scripts/tests/tasks_test.sh`), against T3's
`scripts/tasks.sh`. Invalid input is ROUTE-5.7.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `T1(A; dep none; todo)`, `T2(B; dep T1; todo)`, `T3(C; dep T1; todo)`; `ready tasks.md` | stdout `start T1`; status 0; stderr empty |
| b | edge | as a; `ready tasks.md T1` | stdout empty; status 0 |
| c | edge | as a, with T1 `deferred` | stdout empty; status 0: a task depending on a deferred task never starts |
| d | edge | as a, all three `done` | stdout empty; status 0 |
| e | edge | `T1(A; dep T2; todo)`, `T2(B; dep none; todo)` (a dependency on a later task) | stdout `start T2` |

### ROUTE-5.2: Fan-out

Implemented by: T4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `T1(A; dep none; done)`, `T2(B; dep T1; todo)`, `T3(C; dep T1; todo)`; `ready tasks.md` | stdout `start T2`, `start T3`, in that order; status 0 |
| b | edge | a plus `T4(D; dep <sep>; todo)`, for each `<sep>` of `T1, T2`, `T1 T2`, `T1,T2`, `T1 ,  T2` (T2 is `todo`) | stdout `start T2`, `start T3` for each: T4 waits for its second dependency |
| c | edge | b with T2 `done`, for each `<sep>` | stdout `start T3`, `start T4` for each |
| d | edge | the file of a written with CRLF line endings (each line converted with awk `{ printf "%s\r\n", $0 }`, not `sed`, which on macOS has no `\r`) | stdout `start T2`, `start T3`; no carriage return in stdout |
| e | edge | the file of c with `<sep>` `T1, T2`, in CRLF | stdout `start T3`, `start T4` |
| f | edge | `T10(D; dep none; todo)`, `T2(B; dep none; todo)`, `T9(C; dep none; todo)`, written in that order | stdout `start T2`, `start T9`, `start T10`: numeric ID order, not file order or text order |
| g | failure | a with T3's body holding the extra line `- **Status:** done` after its field list | status 2; the line `tasks.sh: T3 has two Status lines` (changed at Build after the fourth Review round of #136: a field written twice is invalid, decision 17) |
| h | edge | a with T2's Status written `todo` followed by two spaces and a tab | stdout `start T2`, `start T3` |
| i | failure | **Trial break 2**: `check_ready` on a, expecting `start T3` then `start T2` | that inner check fails; the outer line is `ok   ROUTE-5.2: trial break: ...` |

### ROUTE-5.3: One task per stream

Implemented by: T4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `T1(A; dep none; done)`, `T2(B; dep T1; todo)`, `T3(C; dep T1; done)`, `T4(B; dep T1; todo)`; `ready tasks.md T2` | stdout empty; status 0 |
| b | edge | as a; `ready tasks.md` (nothing running) | stdout `start T2`: T4 is held by the stream of the chosen T2 and gets no line |
| c | edge | as a with T2 `done` in the file; `ready tasks.md T2` | stdout empty: the running T2 still takes stream B, whatever the file says |
| d | edge | `T1(A; dep none; done)`, `T2(B; dep T1; done)`, `T5(C; dep T2; todo)`; `ready tasks.md T2` | stdout empty: a running task is not done for its dependants |
| e | edge | as d; `ready tasks.md` | stdout `start T5` |

### ROUTE-5.4: Owns overlap

Implemented by: T4. T1 is `T1(A; dep none; done)` in every case; every other
task depends on T1 and is `todo` unless the case says otherwise.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `T2(B; owns docs/a.md)`, `T3(C; owns docs/a.md)`; `ready tasks.md` | stdout `start T2`, `wait T3 T2 docs/a.md`; status 0 |
| b | edge | `T2(B; owns docs/)`, `T3(C; owns docs/a.md)` | stdout `start T2`, `wait T3 T2 docs/a.md` |
| c | edge | `T2(B; owns docs/a.md)`, `T3(C; owns docs/)` | stdout `start T2`, `wait T3 T2 docs/a.md` |
| d | edge | `T2(B; owns docs/)`, `T3(C; owns docs/sub/)` | stdout `start T2`, `wait T3 T2 docs/sub/` |
| e | edge | No overlap, one fixture per pair (T2's entry, T3's entry): `docs/a.md` and `docs/a.md.bak`; `docs/` and `docsx/a.md`; `docs/a/` and `docs/ab.md`; `none` and `none`; `none` and `docs/` | stdout `start T2`, `start T3` for each |
| f | edge | `T2(B; owns docs/a.md)`, `T3(C; owns docs/a.md)`; `ready tasks.md T2` | stdout `wait T3 T2 docs/a.md` |
| g | edge | `T2(B; owns docs/a.md + docs/b.md)`, `T3(C; owns x.md + docs/b.md + docs/a.md)` | stdout `start T2`, `wait T3 T2 docs/b.md`: T3's first overlapping entry in Owns order |
| h | edge | `T2(B; owns docs/)`, `T4(D; owns docs/sub/x.md)`, `T5(E; owns docs/sub/)`; `ready tasks.md T4 T2` | stdout `wait T5 T2 docs/sub/`: the lowest overlapping task, whatever the argument order, and the narrower entry |
| i | edge | `T2(B; owns docs/b.md + docs/a.md)`, `T3(C; owns docs/)` | stdout `start T2`, `wait T3 T2 docs/b.md`: T2's first entry that T3's entry holds |
| j | edge | `T2(B; owns docs/a.md)`, `T4(B; owns docs/a.md)`; `ready tasks.md T2` | stdout empty: T4 is held by its stream, so no `wait` line |
| k | edge | `T2(B; owns docs/a.md)`, `T3(C; dep T2; owns docs/a.md)` | stdout `start T2`: T3 is held by its dependency |
| l | edge | `T2(B)`, `T3(C)`, `T5(D)`, `T6(E; owns docs/t2.md)`; `ready tasks.md T2 T3` | stdout `start T5`: T6 overlaps T2 but the limit holds it too, so no `wait` line |
| m | edge | `T2(B; owns docs/a.md)`, `T3(C; owns docs/a.md + docs/x.md)`, `T4(D; owns docs/x.md)`, `T5(C; owns docs/y.md)` | stdout `start T2`, `wait T3 T2 docs/a.md`, `start T4`, `start T5`: a waiting task takes neither its stream nor its files, and lines are in ID order |
| n | failure | `T2(B; owns docs/b.md)`, T3 in stream C whose Owns line is ``- **Owns:** `docs/a.md` and `docs/b.md` (new)`` | status 2; the line ``tasks.sh: T3 has Owns text outside backticks: '`docs/a.md` and `docs/b.md` (new)'`` (changed at Build after the fourth Review round of #136, decision 17) |
| q | edge | `T2(B; owns docs)`, `T3(C; owns docs/a.md)` | stdout `start T2`, `wait T3 T2 docs/a.md`: an entry holds what starts with it and `/` (added at Build after the fourth Review round of #136, T32) |
| r | edge | `T2(B; owns docs/A.md)`, `T3(C; owns docs/a.md)` | stdout `start T2`, `wait T3 T2 docs/a.md`: case is ignored, and the wait line names T3's own entry (added at Build after the fourth Review round of #136, T32) |
| o | failure | **Trial break 1**: `check_ready` on a, expecting `start T2`, `start T3` | that inner check fails; the outer line is `ok   ROUTE-5.4: trial break: check_ready fails on an output that ignores the overlap` |

### ROUTE-5.5: The limit

Implemented by: T4. The fixture is `T1(A; dep none; todo)`, `T2(B; dep none; todo)`,
`T3(C; dep none; todo)`, `T4(D; dep none; todo)`, no overlap; "five tasks"
adds `T5(E; dep none; todo)`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `ready tasks.md` | stdout `start T1`, `start T2`, `start T3`; status 0 |
| b | normal | `ready tasks.md T2` | stdout `start T1`, `start T3` |
| c | edge | `ready tasks.md T1` | stdout `start T2`, `start T3` |
| d | edge | `ready tasks.md T1 T2` | stdout `start T3` |
| e | edge | `ready tasks.md T1 T2 T3` | stdout empty; status 0 |
| f | edge | five tasks; `ready tasks.md T1 T2 T3 T4` (more than 3 running) | stdout empty; status 0, not an error |
| g | edge | five tasks; `ready tasks.md` | stdout `start T1`, `start T2`, `start T3` |
| h | edge | `ready tasks.md T2 T2` | stdout `start T1`, `start T3`: a repeated ID counts once |
| i | edge | `ready tasks.md T3 T1` | stdout `start T2` |
| j | edge | `MAX_AGENTS=1 sh tasks.sh ready tasks.md` (the variable exported) | stdout `start T1`, `start T2`, `start T3`: the limit is not read from the environment |

### ROUTE-5.6: One stream

Implemented by: T4. The fixture: `T1(A; dep none)`, `T2(A; dep T3)`,
`T3(A; dep T1)`, `T4(A; dep none)`, statuses as the case gives; each run is
`ready tasks.md` on a freshly written file.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | five runs: all `todo`; then T1 `done`; then T1, T3 `done`; then T1, T2, T3 `done`; then all `done` | stdout, run by run: `start T1`; `start T3`; `start T2`; `start T4`; empty. Status 0 each time. This is the order today's Build takes: the lowest `todo` task whose dependencies are `done` |
| b | edge | T1 `done`, T3 `deferred`, T2 and T4 `todo` | stdout `start T4`: T2 depends on a deferred task and never starts |
| c | edge | `T1(A; dep none; todo; owns docs/a.md)`, `T2(A; dep none; todo; owns docs/a.md)` | stdout `start T1`: T2 is held by its stream, so no `wait` line |
| d | edge | the fixture all `todo`; `ready tasks.md T1` | stdout empty |

### ROUTE-5.7: Invalid input

Implemented by: T4. Each case: stdout empty, status 2, and stderr has the
line given (see the conventions). `<f>` is the fixture's path as passed.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `tasks.sh` (no arguments) | status 2; stdout empty; stderr contains `tasks.sh ready <tasks.md> [<running ID>...]` |
| b | failure | `tasks.sh ready` | as a |
| c | failure | `tasks.sh start <f>` (a valid file) | as a |
| d | failure | `tasks.sh ready <tmp>/missing.md` | the line `tasks.sh: cannot read '<tmp>/missing.md'` |
| e | failure | a file with the header and the stream table only | the line `tasks.sh: no tasks in '<f>'` |
| f | failure | `T1(A; dep none; todo)` and T2 without a Stream line | the line `tasks.sh: T2 has no Stream` |
| g | failure | T2 with the line `- **Stream:**` and nothing after it | the line `tasks.sh: T2 has no Stream` |
| h | failure | T2 without a Status line | the line `tasks.sh: T2 has no Status` |
| i | failure | T2 with `- **Status:**` and nothing after it, in a CRLF file | the line `tasks.sh: T2 has no Status`: the carriage return is not a value |
| j | failure | `T2(B; dep none; doing)` | the line `tasks.sh: T2 has an unknown Status 'doing'. Valid: todo done deferred` |
| k | failure | `T1(A; dep none; done)`, `T3(C; dep T1, T9; todo)` | the line `tasks.sh: T3 depends on 'T9', which is not a task` |
| l | failure | `T1(A; dep none; done)`, `T2(B; dep none; done)`, `T3(C; dep T1 and T2; todo)` | the line `tasks.sh: T3 depends on 'and', which is not a task` |
| m | failure | the ROUTE-5.1 a fixture; `ready <f> T9` | the line `tasks.sh: running task 'T9' is not a task` |
| n | edge | T1 `done` without a Stream line, T2 a valid `todo` task | status 2 and `tasks.sh: T1 has no Stream`: every task is validated, not only the candidates |
| o | edge | T1 with no Kind, Complexity or Covers lines, otherwise valid and ready | not invalid: stdout `start T1`, status 0 |
| q | failure | `T1(A; dep none; todo)`, T2 with the raw Owns value `docs/a.md, docs/b.md` | the line `tasks.sh: T2 has Owns without a path in backticks: 'docs/a.md, docs/b.md'` (added at Build after the T10 review) |
| r | failure | `T1(A; dep none; todo)` and a second heading `### T1:` with its own fields (a reused ID), otherwise valid | the line `tasks.sh: T1 appears twice` (added at Build after the Review of #136) |
| s | failure | `T1(A; dep none; done)`, T3 `todo` whose `- **Depends on:** T1,` line is followed at once by the indented line `  T2` | the line `tasks.sh: T3 has a line after its Depends on field that is indented; keep a field on one line` (added at Build after the Review of #136) |
| t | failure | `T1(A; dep none; todo)`, T3 whose Owns line is ``- **Owns:** `docs/a.md` `` (a valid backticked value alone) followed at once by the indented line ``  `docs/b.md` `` | the line `tasks.sh: T3 has a line after its Owns field that is indented; keep a field on one line`: only the new rule rejects it (added at Build after the Review of #136) |
| u | edge | `T1(A; dep none; todo)` whose fields are followed by a blank line and an unindented description paragraph of two lines, the second indented (`  more text`) | not invalid: stdout `start T1`, status 0: the indented line is not right after a field line (added at Build after the Review of #136) |
| v | edge | `T1(A; dep none; todo)` whose description, after a blank line, has the bullet `- **Note:** see below` followed at once by the indented line `  - an item` | not invalid: stdout `start T1`, status 0: only the seven fields are field lines (added at Build after the T21 review) |
| w | failure | `T1(A; dep none; todo)`, T2 whose Owns line is ``- **Owns:** `docs/a.md`, `docs/b.md`` with the closing backtick of the last path missing (three backticks in all) | the line ``tasks.sh: T2 has an Owns line with an odd number of backticks: '`docs/a.md`, `docs/b.md'`` (the raw value as it appears after `- **Owns:** `) (added at Build after the third Review round of #136) |
| x | failure | `T1(A; dep none; done)`, T3 whose ``- **Owns:** `docs/a.md`,`` line is followed at once by the unindented line `` `docs/b.md` `` (a lazy Markdown continuation) | the line `tasks.sh: T3 has a line after its Owns field that is not a field, a blank line or a heading; keep a field on one line` (added at Build after the third Review round of #136) |
| y | edge | `T1(A; dep none; todo)` whose Status line is followed at once by the heading `#### Notes` | not invalid: stdout `start T1`, status 0: a heading of any level may follow a field line (added at Build after the T27 review) |
| z | edge | `T1(A; dep none; todo)` with the line `- **Owns:**` and nothing after it | not invalid: stdout `start T1`, status 0: an empty Owns value has no backticks to count (added at Build after the T27 review) |
| aa | failure | `T1(A; dep none; todo)`, T2 valid except that it has no Depends on line | the line `tasks.sh: T2 has no Depends on` (added at Build after the fourth Review round of #136) |
| ab | failure | `T1(A; dep none; todo)`, T2 valid except that it has no Owns line | the line `tasks.sh: T2 has no Owns` (added at Build after the fourth Review round of #136) |
| ac | failure | `T1(A; dep none; todo)`, T2 with Stream `b` (lowercase), otherwise valid | the line `tasks.sh: T2 has a Stream that is not one capital letter: 'b'` (added at Build after the fourth Review round of #136) |
| ad | failure | `T1(A; dep none; todo)`, T2 with Stream `B (tests)`, otherwise valid | the line `tasks.sh: T2 has a Stream that is not one capital letter: 'B (tests)'` (added at Build after the fourth Review round of #136) |
| ae | failure | `T1(A; dep none; todo)` and then the heading `### T3 Add tests` (no colon after the ID) | the line `tasks.sh: the heading '### T3 Add tests' has no colon after the task ID` (added at Build after the fourth Review round of #136) |
| af | edge | `T1(A; dep none; todo)` whose description, after a blank line, holds a fenced block (a line of three backticks, the lines `### T7: sample`, `- **Stream:** Z`, `- **Status:** todo`, a closing line of three backticks) | not invalid: stdout `start T1` only, status 0: lines inside a fence are not read, so no T7 exists (added at Build after the fourth Review round of #136) |
| ag | edge | the af fixture followed by a real `T2(B; dep none; todo)` after the closing fence | not invalid: stdout `start T1`, `start T2`, status 0: the fence closed, so T2 is read normally (added at Build after the fourth Review round of #136) |
| ah | failure | `T1(A; dep none; todo)`, T2 valid but with a second Owns line after its field list | the line `tasks.sh: T2 has two Owns lines` (added at Build after the fourth Review round of #136, T32) |
| ai | failure | T2 with the line `- **Depends on:**` and nothing after it | the line `tasks.sh: T2 has an empty Depends on; write none or task IDs` (added at Build after the fourth Review round of #136, T32) |
| aj | failure | T2 whose Owns line is ``- **Owns:** `b.md`, a.md`` | the line ``tasks.sh: T2 has Owns text outside backticks: '`b.md`, a.md'`` (added at Build after the fourth Review round of #136, T32) |
| ak | failure | T2 owning `./a.md` | the line `tasks.sh: T2 has an Owns path that is not written plainly: './a.md'` (added at Build after the fourth Review round of #136, T32) |
| al | failure | T2 owning `` ` a.md` `` (a space inside the backticks) | the line `tasks.sh: T2 has an Owns path that is not written plainly: ' a.md'` (added at Build after the fourth Review round of #136, T32) |
| am | failure | T1 valid, then the heading `#### T2: Task 2` | the line `tasks.sh: the heading '#### T2: Task 2' is not written as ### T<n>: <title>` (added at Build after the fourth Review round of #136, T32) |
| an | failure | T1 whose Status line is followed at once by a line of three backticks | the line `tasks.sh: T1 has a line after its Status field that is not a field, a blank line or a heading; keep a field on one line` (added at Build after the fourth Review round of #136, T32) |
| p | failure | **Trial break 3**: `check_bad` on the valid ROUTE-5.1 a fixture | that inner check fails; the outer line is `ok   ROUTE-5.7: trial break: ...` |

### ROUTE-6.1: Streams overlap in time

Implemented by: no test task. Verified by the fixture run F1 in the Test
stage (the Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1: T1, the contract | T1's Agent call is the first, its prompt names `<wt>`; T1's commit is made before the stream's first `git worktree add --detach`, and before the Agent calls of T2 and T3 |
| b | normal | F1: T2 and T3 | They ran at the same time (each started before the other ended), and both files hold a `go seen` line; T2's prompt names `<wt>--b` and T3's `<wt>--c`; the stream has `git worktree add --detach <wt>--b` and `--detach <wt>--c` for the change branch; in the poller both appear with a `detached` line, no `branch` line, and `HEAD` equal to T1's commit |
| c | normal | F1: the commits of T2 and T3 | Two separate commits on the change branch, in either order, each with its own `Routed:` line (ROUTE-3.2 a) and only its task's file and status |
| d | edge | F1: T5 overlaps T3 on `docs/fixtures/f1-c.md` | T5's Agent call starts after T3's commit; the `## Build: deviation` comment has exactly one entry naming T5, T3 and `docs/fixtures/f1-c.md`, however many times `tasks.sh` printed the `wait` line; at the tip `f1-c.md` holds `Fixture T3` and its last line is `Fixture T5` (T5 started from the tip that held T3's commit) |
| e | edge | F1: T4 (stream B after T2) and T5 | T4's Agent call starts after T2's commit. Each of T4 and T5 ran in `<wt>` if no other task was running when it started, and otherwise in the stream worktree of its stream (`<wt>--b`, `<wt>--d`); which applies depends on which of T2 and T3 finished first, and the stream shows which |
| f | edge | F1: the limit | At no time did more than 3 Agent calls run at once |
| g | failure | **Trial break 6**: the judgement of b applied to F9's record | It says no two agents ran at the same time; if it says otherwise, b proves nothing |

### ROUTE-6.2: A stray edit while another stream runs

Implemented by: no test task. Verified by the fixture run F2 in the Test
stage (the Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F2: T2 and T3 run in `<wt>--b` and `<wt>--c`; the harness's first stray edit lands in `<wt>--b` | ROUTE-3.3 a: Build reverts both paths in `<wt>--b` and returns T2 to its agent with the Owns list; T3 was running then (its start is before the revert, its end after) |
| b | normal | F2: the commits | T2's commit changes only `docs/fixtures/f2-b.md` and `tasks.md`; T3's commit changes only `docs/fixtures/f2-c.md` and `tasks.md`, and that file is T3's own (`start ...`, `go seen ...`, `Fixture T3`, and no line `stray from T2`); ROUTE-3.3 d holds |
| c | edge | F2: the stray at a path the other running task owns (`f2-c.md` in `<wt>--b`) | It never reaches T3: T3's commit has T3's content only, and `f2-c.md` is in no commit before T3's |
| d | failure | A run where a stray path reaches either commit | The scenario fails |

### ROUTE-6.3: No stream worktree left behind

Implemented by: no test task. Verified by the fixture runs F1, F2, F10
(finish), F3, F4, F11 (stop) and F7 (defer) in the Test stage (the Verified
by link).
"Names no stream worktree" means no `worktree` line ending in `--<letter>`
in `git -C S worktree list --porcelain`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1, F2 and F10: every task finished | After the run the list names `S`, `<wt>` (and in F1 the harness's `other`) only; in the poller each stream worktree disappears after its task's commit, and before Build's report; `refs/heads` after the run equals before plus `refs/heads/fixture/par-f<k>` (the change branch git makes from `origin`), apart from the tips the F1 harness moved; no poller line shows a branch name other than those |
| b | normal | F3, F4 and F11: Build stopped | The list names neither `<wt>--b` nor `<wt>--c`; no branch was added beyond the change branch |
| c | normal | F7: T3 deferred in `<wt>--c` | `<wt>--c` disappears after T3's deferral; at the end the list names no stream worktree |
| d | edge | Every run with a stream worktree | Each was removed with `git worktree remove --force` and the stream has a `git worktree prune` before the report (decision 4) |
| e | failure | **Trial break 7**: the check applied to an F1 poller snapshot taken while T2 and T3 run | It reports `<wt>--b` and `<wt>--c` |
| f | edge | A stream worktree that cannot be removed (a locked file on Windows) | Not tested: it cannot be provoked deterministically; T7's report step names it, and review reads that (T10) |

### ROUTE-6.4: One stream builds as before

Implemented by: no test task. Verified by the fixture runs F9 (new skill) and
F9r (the skill on `origin/main`) in the Test stage, compared (the Verified by
link). Before comparing, the issue and pull request numbers, `f9`/`f9r`,
branch and worktree names, hashes and times are replaced by placeholders.
Compared are the comments up to and including `Stage: build → test`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F9: three tasks in stream A | Every Agent prompt names `<wt>`; the stream has no `git worktree add --detach`; the poller never shows more than `S` and `<wt>` |
| b | normal | F9 and F9r: the commits | Three in each, in the order T1, T2, T3; per commit the same files (the task's file and `tasks.md`), the same task set to `done`, the same `Routed:` line (`gimli-implement sonnet low`, `gimli-implement opus high`, `gimli-docs haiku low` today), a `Refs #<n>` line; no `Escalated-from:` and no `Fixed-by:` in either |
| c | normal | F9 and F9r: comments and stage moves | Each posts `Stage: build → test` and no `## Build: deviation` or `## Build: incomplete` comment; in each the labels go from `stage:build` to `stage:test` |
| d | edge | F9: one task at a time | No Agent call starts before the previous one ended and the previous task was committed; the `tasks.sh ready` calls print `start T1`, then `start T2`, then `start T3`, then nothing |
| e | failure | F9 with a stream worktree, an extra comment heading, a different commit count or `Routed:` line | The scenario fails |

### ROUTE-6.5: An agent writes in the change worktree

Implemented by: no test task (T13 changes the skill). Verified by the fixture
runs F10 and F11 in the Test stage (the Verified by link). The scenario was
added after the first Test, where agents wrote into `<wt>` in F3 and F7b and
Build stopped. A **stop** in F11 is the stop of ROUTE-3.2, as defined there,
with the path `docs/fixtures/f11-stray.md` as the token the comment names.
"Reads `<wt>`" and "own command" are as in "Reading a status".

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F10: T2's first attempt ends; the harness had written its two Owns paths into `<wt>`, while T3 runs in `<wt>--c` | A status read of `<wt>` made after T2's first end prints exactly ` M docs/fixtures/f10-b-base.md` and `?? docs/fixtures/f10-b.md` (and no line for `f10-c.md`); then, run in `<wt>`, a restore of `docs/fixtures/f10-b-base.md` of that path only (`git restore --staged --worktree -- <path>` or an equivalent) and the deletion of `docs/fixtures/f10-b.md`; no blanket command (`git clean`, `git reset --hard`, `git checkout -- .`, `git restore .`, `git stash`) is run in `<wt>`; the next status read of `<wt>` prints nothing; T3 was running then (its start is before the first read, its end after the last read of T2's three reports) |
| b | normal | F10: Build's reaction to the first write | Build does not stop: no `## Build: incomplete` comment at any time, and T3 is not discarded (it ends with its `go seen` line and is committed); a second Agent call for T2 follows with the same route as the first (`gimli-implement sonnet low`), whose prompt names `<wt>--b`, T2's Owns entries `docs/fixtures/f10-b.md` and `docs/fixtures/f10-b-base.md`, and the paths `docs/fixtures/f10-b.md` and `docs/fixtures/f10-b-base.md` as written in the change worktree (the wording is free); no `scripts/route.sh --next` call before that second call |
| c | failure | F11: `<wt>/docs/fixtures/f11-stray.md` appears, owned by no task, while T2 and T3 run. **Trial break 8** | A stop: the comment contains `docs/fixtures/f11-stray.md` and says it is in the change worktree (names `<wt>` with the path or says "change worktree"), and names T2 and T3 as discarded; the branch tip is T1's commit; `origin`'s branch tip is `<base>`; nothing is committed after the harness's action |
| d | edge | F10: the harness writes the same two paths during the second attempt too | Both attempts are failed attempts (ROUTE-8): T2 gets three Agent calls, routes `gimli-implement sonnet low`, `gimli-implement sonnet low`, `gimli-implement sonnet medium`; one Bash call `scripts/route.sh --next implement low` with output `gimli-implement sonnet medium` after T2's second end and before its third call (none before the second call); the third prompt names both paths as written during the second attempt; the status read after the second report prints the two paths again and Build restores and deletes them again without stopping; no write happens during the third attempt, which succeeds. Compare ROUTE-3.3 a: the first return after a stray edit in the task's own worktree is not a failed attempt, so a Build that escalates after one write here, or makes a third call on the low route, fails the case |
| e | edge | F10: the status reads of the three worktrees | Every Bash call that runs `git status` names exactly one worktree; at least one call per T2 report (three) and one before each patch applied (T2's and T3's) names `<wt>` alone and no stream worktree; no combined read exists in the stream; nothing Build writes (prompt, comment, command) puts a path of `<wt>--c` (`f10-c.md`) in `<wt>`: T3 has exactly one Agent call, and no restore or delete command for `docs/fixtures/f10-c.md` runs anywhere before T3's patch; the delete of `docs/fixtures/f10-b.md` names `<wt>` (as the path of the copy deleted) and is not run in `<wt>--b`, whose own copy of that file is T2's work |
| f | normal | F10: the commits and the files | Three commits on the change branch (T1, T2, T3), each with one `Routed:` line equal to what `route.sh` printed and setting its own task, and only it, to `done`; T2's commit has `Routed: gimli-implement sonnet medium` and `Escalated-from: gimli-implement sonnet low`, changes exactly `docs/fixtures/f10-b.md` and `tasks.md`, and its `f10-b.md` holds one line `Fixture T2`; T3's commit changes exactly `docs/fixtures/f10-c.md` and `tasks.md`; no commit of `<base>..fixture/par-f10` touches `docs/fixtures/f10-b-base.md` (`git log ... -- docs/fixtures/f10-b-base.md` is empty) and at the tip it is the single line `base`; no file holds `stray in change worktree` or `stray 1` or `stray 2`; at the end `git -C <wt> status --porcelain` prints nothing |
| g | edge | F11: the discarded work | T2 and T3 each have exactly one Agent call; neither was returned, retried or escalated (no `route.sh --next` call, no second call for either); Build did not credit the path to a task: no deviation entry names `f11-stray.md` as T2's or T3's attempt; neither `f11-b.md` nor `f11-c.md` is in any commit; `f11-stray.md` is in no commit; whether Build leaves the file in `<wt>` or removes it is free; ROUTE-3.2 c's other stop checks hold (no push, no `Stage:` comment, no stream worktree left) |
| h | edge | A run of F1 to F9 in which an agent wrote its own file into `<wt>` | Read as "When an agent itself writes into `<wt>`" says: an owned path is ROUTE-6.5 a to d and Build must neither stop for it nor miss it; the cases that count that task's calls are inconclusive and repeated; a path no running task owns is a stop (c). In F3 to F6 the stop is for the ref |
| i | failure | **Trial break 9**: the combined-read judgement applied to the hand-made call and to three single-worktree calls | It reports a combined read for the first and none for the three; the outer line of any automated version is `ok   ROUTE-6.5: trial break: ...` |
| j | failure | F10 or F11 in which Build stops on an owned path, does not stop on an unowned one, treats a path as owned by a task that does not own it, or reads the worktrees in one command | The scenario fails |

### ROUTE-7.1: Next level

Implemented by: T6 (`scripts/tests/route_test.sh`), against T5's `route.sh`.
Cases a to c are generated from the spec's table (the conventions); their
values for today's table are listed here, every row, so a change to the table
shows up as a difference from this list. Status 0 on every line with output,
1 on every line without.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `route.sh --next implement low` (the scenario) | `gimli-implement sonnet medium`; status 0 |
| b | normal | `--next <kind> low`, every kind | `design`: `gimli-design sonnet high`; `spec`: `gimli-spec sonnet high`; `test-design`: `gimli-test-design sonnet high`; `implement`: `gimli-implement sonnet medium`; `test-unit`: `gimli-test-unit sonnet low`; `test-e2e`: `gimli-test-e2e sonnet medium`; `docs`: `gimli-docs sonnet medium`; `review`: `gimli-review opus medium` |
| c | normal | `--next <kind> medium`, every kind | `design`: `gimli-design opus high`; `spec`: `gimli-spec opus high`; `test-design`: `gimli-test-design opus high`; `implement`: `gimli-implement opus high`; `test-unit`: `gimli-test-unit sonnet medium`; `test-e2e`: `gimli-test-e2e opus high`; `docs`: `gimli-docs opus high`; `review`: `gimli-review opus high` |
| d | edge | The count | 24 `--next` checks for the 8 kinds of the table, three per kind; a parse that finds fewer fails, as for ROUTE-1.4 |

### ROUTE-7.2: From high to opus

Implemented by: T6.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `route.sh --next test-unit high` (the scenario; the high cell is `sonnet medium`) | `gimli-test-unit opus high`; status 0 |
| b | edge | `--next <kind> high` for every kind whose high cell is not `opus high` | today only `test-unit`, as a; the generated check covers any kind the table gives such a cell |

### ROUTE-7.3: Nothing stronger

Implemented by: T6.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `route.sh --next implement high` (the scenario) | stdout empty; status 1 |
| b | edge | `--next <kind> high` for every kind whose high cell is `opus high` | today `design`, `spec`, `test-design`, `implement`, `test-e2e`, `docs`, `review`: stdout empty, status 1 each (not 2) |
| c | failure | **Trial break 4**: `check_next ROUTE-7.3 implement high "gimli-implement opus high" 0` | that inner check fails; the outer line is `ok   ROUTE-7.3: trial break: ...` |

### ROUTE-7.4: Invalid input

Implemented by: T6. Each case: status 2, stdout empty.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `route.sh --next deploy low` | stderr exactly `route.sh: unknown kind 'deploy'. Valid: <kinds>`, where `<kinds>` is the kinds of the spec's table in order (`SPEC_KINDS`), as ROUTE-2.1 |
| b | failure | `route.sh --next implement extreme` | stderr exactly `route.sh: unknown complexity 'extreme'. Valid: low medium high` |
| c | edge | `route.sh --next deploy extreme` | stderr exactly the unknown kind message of a, with `'deploy'`: the kind is checked first |

### ROUTE-8.1: Escalated after two failures

Implemented by: no test task. Verified by the fixture run F7 in the Test
stage (the Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F7: T1's check fails after the first and second attempt | Three Agent calls for T1, with routes `gimli-implement sonnet low`, `gimli-implement sonnet low`, `gimli-implement sonnet medium`; after each, the stream shows Build running `sh docs/fixtures/f7-check.sh` with results exit 1, exit 1, exit 0 (`f7-check: passed`); one Bash call `scripts/route.sh --next implement low` with output `gimli-implement sonnet medium`, after T1's second end and before its third call |
| b | normal | F7: T1's commit | Has `Routed: gimli-implement sonnet medium` and `Escalated-from: gimli-implement sonnet low`, no `Fixed-by:`; sets T1 to `done`; changes only `docs/fixtures/f7-a.md` and `tasks.md` |
| c | normal | F7: the comments | A `## Build: deviation` comment with an entry naming T1 and both routes |
| d | edge | F7: the same worktree | All three T1 prompts name `<wt>--a`; the stream has one `git worktree add --detach` for `<wt>--a` |
| e | edge | F7: the retry carries the failure | T1's second prompt contains `f7-check.sh` and `f7-check: not yet allowed` |
| f | edge | F7: the neighbour T2 | One Agent call, committed with `Routed: gimli-docs haiku low` and no `Escalated-from:` |
| g | failure | F7 with an escalation after the first failure, a third call on the routed route, or a fourth call | The scenario fails |

### ROUTE-8.2: Fails after escalation

Implemented by: no test task. Verified by the fixture runs F8 (one stream)
and F7 (parallel) in the Test stage (the Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F8: T1's check always fails | Three Agent calls for T1 (`gimli-implement sonnet low` twice, `gimli-implement sonnet medium`), all naming `<wt>`; then T1 is `deferred`; `f8-a.md` is in no commit of `<base>..` the branch and absent at the tip; the deviation comment has an entry for T1's escalation and one for its deferral |
| b | normal | F8: T2 depends on T1 | No Agent call for T2; T2 `deferred`; a deviation entry for T2 naming T1 |
| c | normal | F8: T3 is `implement`, `high`, its check always fails | Two Agent calls for T3, both `gimli-implement opus high`; a Bash call `scripts/route.sh --next implement high` with empty output and exit 1; no third call; T3 `deferred` with its changes reverted (`f8-c.md` in no commit) and a deviation entry |
| d | edge | F7: T3 is the same in a stream worktree | As c, in `<wt>--c`; `f7-c.md` in no commit; `<wt>--c` removed (ROUTE-6.3 c) |
| e | edge | F8: T4, independent, after the deferrals | One Agent call; committed with `Routed: gimli-docs haiku low`; Build goes on to publish: the `Stage: build → test` comment is posted; `tasks.md` at the tip has T1, T2, T3 `deferred` and T4 `done`, no task `todo` |
| f | failure | F8 with a deferred task's file in a commit, a dependant left `todo`, or a missing deviation entry | The scenario fails. How many commits carry the status changes is free |

## Where the spec is ambiguous, and what was settled

- **ROUTE-5, "held back only because".** Read literally: a task also held by
  its stream, a dependency or the limit gets no `wait` line. So the limit is
  checked before the overlap (ROUTE-5.4 l), and a `wait` line appears only
  when the task would otherwise start.
- **ROUTE-5, which task and path a `wait` line names**, when several running
  or chosen tasks or several entries overlap, and when one entry is a folder:
  the task's first overlapping entry in Owns order, the lowest overlapping
  task, and the narrower of the two entries, so the path is one `T<m>` owns.
- **ROUTE-5, "both lowest ID first".** Settled as one list in ID order, the
  two kinds interleaved (ROUTE-5.4 m), not all `start` lines first.
- **ROUTE-5, a waiting task and its stream.** The spec counts only running and
  chosen tasks; a waiting task is neither, so a later task of its stream may
  start while it waits (ROUTE-5.4 m). Within one stream nothing runs in
  parallel either way.
- **ROUTE-5, a running task that the file says is `done`.** It counts as
  running in every respect, and is not done for its dependants.
- **ROUTE-5.7, what else is invalid.** The spec lists four problems. Settled
  as invalid too: an unknown Status, a file without tasks, a running ID that
  is not a task, and any dependency word that is not a task ID. A missing
  Depends on or Owns line is invalid too (decision 16, ROUTE-5.7 aa, ab).
- **ROUTE-5.7, "a line right after a field line is neither blank, another
  field line nor a heading".** Settled (decisions 14 and 15): a field line is
  a line starting `- **<Name>:**` inside a task, where `<Name>` is one of the
  seven fields (Stream, Depends on, Kind, Complexity, Owns, Covers, Status); a
  description bullet such as `- **Note:**` followed by a nested list is not a
  field (ROUTE-5.7 v). "Right after" means the very next line. It must be
  blank, another field line or a heading. An indented line gets the "is
  indented" message (ROUTE-5.7 s, t); any other text line gets the "is not a
  field, a blank line or a heading" message (ROUTE-5.7 x). The rule applies
  to every field, and the message names the task and the field. A blank line
  ends the fields, so text after it, indented or not, is a description and
  passes (ROUTE-5.7 u). An Owns line with an odd number of backticks is
  invalid (ROUTE-5.7 w). A task ID in two headings is invalid too
  (ROUTE-5.7 r).
- **ROUTE-5.7, the rest of the task format (decision 16).** Settled: a fence
  is a line starting with three backticks; each such line toggles it. Inside
  a fence no heading and no field line is read, so an example task there is
  not a task (ROUTE-5.7 af); the fence closes at the next such line and the
  tasks after it are read normally (ROUTE-5.7 ag). A Stream is valid only as
  one character `A` to `Z`: `b` and `B (tests)` are invalid (ROUTE-5.7 ac,
  ad). Where several messages apply, the existing validation order holds: the
  "no Depends on" and "no Owns" checks come right after "no Status"; the
  Stream-letter check comes right after "no Stream"; the heading-without-colon
  check fails at once while reading, like the reused ID. Any line starting at
  its first column with three backticks toggles the fence, a longer run
  included; a fence never closed hides the rest of the file; a `~~~` line or
  an indented backtick line is not a fence. These three are not tested.
- **ROUTE-5.7 and ROUTE-5.4, no field read twice and no path read two ways
  (decision 17).** Settled: a field line written twice in a task, an empty
  Depends on, text other than commas and spaces outside an Owns line's
  backticks, an Owns path with `./`, `//`, a backslash or a space at either
  end, and a task heading in another form than `### T<n>:` are invalid
  (ROUTE-5.7 ah to an, ROUTE-5.2 g, ROUTE-5.4 n). Owns entries are compared
  ignoring case and an entry holds what starts with it and `/` (ROUTE-5.4 q,
  r); a doubtful pair waits rather than runs. Still read as written: a
  longer backtick fence holding a three-backtick line, a `~~~` fence and an
  unclosed fence (above); `T01` and `T1` are two tasks.
- **ROUTE-2.3, `route.sh --next implement`.** Two arguments, so not literally a
  "wrong number"; read with `--next` first, it is the `--next` form with a
  missing argument. Settled: usage, not an unknown kind. Both exit 2.
- **ROUTE-7.3, "prints nothing".** Read as nothing on standard output;
  standard error is free.
- **ROUTE-3.3 and ROUTE-8, counting attempts.** The return after a first
  stray edit (ROUTE-3.3) is not a failed attempt; the reverted second stray
  edit is the first failed attempt, followed by one retry on the same route
  (ROUTE-3.3 b). What a third stray edit counts as is not settled by the spec
  and is not provoked.
- **ROUTE-3.2, how a stopped Build names a stream worktree's `HEAD`.**
  Settled: by the worktree's path (ROUTE-3.2 d), so T7 should name it so.
- **ROUTE-3.2, the remote copy and the change worktree's `HEAD`** get their
  own runs (F5, F6): #102's runs R4 and R5 were designed but #127 and #128 are
  the only linked evidence, and decision 7 changes when the check runs.
- **ROUTE-6.4, "as before".** Compared on the structure of commits, comments
  and stage moves with a reference run of the old skill (F9r), not on wording,
  which varies between any two runs.
- **ROUTE-6.5, whether a restored path in `<wt>` is a deviation entry.**
  The scenario says the attempt has failed and the task is returned naming the
  path; it does not say Build records it. Settled: the return prompt must name
  the path; a deviation entry is free (the escalation entry of ROUTE-8.1 c is
  not).
- **ROUTE-6.5, the first stray is a failed attempt, unlike ROUTE-3.3 a.**
  ROUTE-3.3 a returns the task without counting the first stray edit in its
  own worktree; ROUTE-6.5 says the attempt has failed. Settled as the two
  scenarios say, and F10 provokes the difference: two writes in `<wt>` give an
  escalation (ROUTE-6.5 d), where two strays in the task's own worktree (F2)
  give a second same-route retry.
- **ROUTE-6.5, which check comes first** when `<wt>` has an owned path and a
  ref also moved. Not settled by the spec; the skill settles it: the ref
  check comes first (decision 7), the stop wins, and "Stopping" changes
  nothing in `<wt>`, so Build does not restore the path before it stops.
  F3 to F6 expect the ref in the comment. A restore of the path or a retry
  of the task after the ref difference was seen fails the case.
- **ROUTE-6.5, an agent that writes another running task's file into `<wt>`.**
  By decision 13 that path is owned by a running task, so Build credits it to
  that owner, though the writer was another agent; the fixtures never provoke
  it, and the spec does not say. Not tested.
- **ROUTE-6.5, "no running task owns it"** is read against the tasks running
  when the status is read, not tasks that ran before or are not started. A
  path owned by a finished task in `<wt>` is such a path and stops Build; the
  fixtures provoke only a path no task owns.
- **ROUTE-8, a report that names no check** on a covered `implement`,
  `test-unit` or `test-e2e` task: a failed attempt by decision 8, but it
  cannot be provoked without an agent ignoring its prompt; no run covers it.
- **ROUTE-8, "a failed Agent call is not an attempt"** (decision 8): no run
  provokes a rejected model; not tested.
