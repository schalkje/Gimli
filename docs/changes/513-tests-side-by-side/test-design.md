# Test design: Run the test files side by side

Part of the [change folder for #513](design.md).

The cases for TRACE-7 in
[`scripts/tests/trace_test.sh`](../../../scripts/tests/trace_test.sh), and what the
[delta](specs/traceability/delta.md) leaves open, so that T3 and T4 decide the same.

## What the code does where the spec leaves room

Messages of `trace.sh`, each one line on standard error:

| When | Line |
|---|---|
| `TRACE_JOBS` is refused | `trace.sh: TRACE_JOBS must be a whole number above 0, got '<value>'` |
| A test file leaves no exit status | `trace.sh: <test file> gave no result` |
| A test file still runs 10 seconds after it was stopped | `trace.sh: <test file> still runs` |

- **Values.** Accepted: digits only, at least one of them not `0`. So `08` is eight, and
  must not be read as octal; `00`, `+2`, a space or a carriage return are refused. Of two
  faults in one call, a wrong value and wrong arguments, the code may name either.
- **Number of workers.** Never more than there are test files, however large the value,
  also when it is too large for the shell's arithmetic. There is no case for a huge value:
  on wrong code it could start thousands of processes.
- **`TRACE_JOBS=1`** is the same as unset in everything, standard error included.
- **The environment.** `TRACE_JOBS` is removed for the test files whatever its value: also
  when it is `1` or empty.
- **Order on standard error, side by side.** First the progress lines; then the messages
  about test files, in byte order, whatever their kind; then the messages about the specs.
- **A file without a result.**
  - Its message takes its place in byte order, followed by the last five lines of its
    standard error, as for a file that exits non-zero. It has no `finished` line.
  - It counts as a file that exits non-zero: the scenarios it names on standard output are
    `failing`, with that file as the source, also when it printed `ok`.
  - A file that no worker started, because all workers died, is one too. It has no output
    files, which the code must allow for.
  - One that still runs when all workers are gone gets its TERM at once, if its line in
    `ps -ef` has its path, and is waited for as in TRACE-7.5. A signal to `trace.sh` at that
    moment does not cut this short; it then exits 130 afterwards.
- **The worker is the parent of the test file's `sh`** and is not the main process, so
  `$PPID` in a test file is the worker. TRACE-7.6 relies on it.
- **Stopped (TRACE-7.5).** However `trace.sh` ends, no other test file starts: a worker
  takes the next file only while the main process lives. An interrupt, a hangup and TERM
  stop the run: each running file gets one TERM, and so does every process that `ps -ef`
  shows below it at that moment. Then `trace.sh` waits at most 10 seconds for the files to
  end, names each one that still runs, and exits 130 (decision 10). What starts after `ps`
  was read gets no signal, and a cleanup that was already under way can be cut short. On a
  signal, a file whose worker is gone gets its TERM after about 5 seconds, if its line in
  `ps -ef` still has its path: a TERM to the whole process group, as `timeout` sends it, ends the worker and has
  reached the file already. A test file gets no interrupt
  or hangup of its own. Nothing is printed on standard output; what else is on standard
  error is free, and the tests allow for it.
- **Start order.** Largest first is decision 7 of the design, not a promise of the spec, so no
  case checks it. The files of 7.1 and 7.4 get larger in byte order, so that a start
  by size shows in the cases if it changes the numbers or the run one after another.

## Shared fixtures and conventions

- **Helpers to reuse:** `fx`, `mkspec`, `mktest`, `mkF`, `lines`, `progress`, `chk`,
  `check_last`, `check_errs` (with its file argument), `check_err_is`, `check_line` and
  `check_no_file`. The cases come after TRACE-6.3, before the trial breaks at the end.
- **`unset TRACE_JOBS`** near the top of `trace_test.sh`, so that the existing cases also
  run one after another when somebody runs the file with the variable set.
- **New helper `run_jobs <value> [<option>]`**, like `run_with`: runs
  `env TRACE_JOBS=<value> sh "$TRACE" [<option>] "$S" "$T"` and sets `_out` and `_st`, with
  standard error in `$TMP/err`. Compare with `check_last`.
- **New helper `by_place <n>`**, for standard error side by side, where progress lines of
  different files mix. One `awk` writes `$TMP/err.place`: the first 2 x `<n>` lines grouped
  by the `<i>` in `[<i>/`, in the order they came within a group, and lines without
  `[<i>/` before all groups; then the other lines unchanged. `check_errs` then compares it
  whole with `progress 1 <n> ...`, `progress 2 <n> ...` and the messages. This shows that
  `started` precedes `finished`, and that the messages follow the last `finished` line.
- **Waiting.** A test file never waits without a limit. It sources `$D/await.sh`, written by
  the test, with `await <command>...`: try the command until it succeeds, with
  `sleep 0.2 2> /dev/null || sleep 1` between tries, and return 1 after 150 tries (at least
  30 seconds). A test file whose wait runs out exits 9, unless the table says otherwise, and
  the case fails on that. `await.sh` takes the number of tries from the test, for the trial
  break.
- **Overlap** is shown by files, never by time. A test file makes its mark in `$D/started`
  when it starts.
- **Cases share runs.** Where the table says "the run of", no new run is made; only the label
  has the other ID.
- **Paths** in a test file are absolute and in single quotes, as in TRACE-4.4 b.
- **Trial break:** see 7.1, case d.

## Cases

### TRACE-7.1: Several files at the same time

Implemented by: T4.

Fixture O: a spec with `CAP-1.1|not yet: r`, and `a_test.sh`, `b_test.sh` and `c_test.sh`
with the same lines, `b` one comment line longer than `a`, and `c` two. Each file, in this
order:

1. adds its name to `$0.calls`, and writes `${TRACE_JOBS-unset}` to `$0.env` (for 7.7);
2. makes the folder `$D/on/<name>`, then the file `$D/started/<name>`;
3. waits until `$D/started` holds two files or more; if that runs out it remembers so;
4. sleeps 1 second, unless the wait ran out or `$D/started` holds three files by now;
5. writes the number of folders in `$D/on` to `$0.n`, and only then removes its own;
6. exits 0, or 9 when the wait ran out.

Why this is safe: the first of the first two files to reach step 5 always counts the other, so
correct code always gives a 2, however slow the machine. A third file starts only after one has
ended, so correct code never gives a 3. Code that starts all three gives a 3 as soon as the
third starts within the second of step 4.

Check `overlap <label>`, a function because the trial break uses it: of the numbers in the
three `.n` files at least one is 2, and each is 1 or 2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | O, `run_jobs 2` | Status 0, standard output `CAP-1.1 not-yet r`; `overlap` passes; the `.calls` files together hold `a_test.sh`, `b_test.sh`, `c_test.sh`, each once; standard error by place is `progress 1 3 a_test.sh`, `progress 2 3 b_test.sh`, `progress 3 3 c_test.sh` and nothing else |
| b | edge | More jobs than files, and a leading zero: `a_test.sh` prints `ok CAP-1.1: works`, `c d_test.sh` prints `ok CAP-1.2: works`; both add a line to `$0.calls`; `run_jobs 08` | Status 0, `CAP-1.1 tested a_test.sh` and `CAP-1.2 tested c d_test.sh`; one line in each `.calls`; standard error by place is the progress of the two files, 1 and 2 of 2 |
| c | edge | `CAP-1.1\|not yet: r` and an empty tests folder, `run_jobs 2` | Status 0, `CAP-1.1 not-yet r`, nothing on standard error |
| d | trial break | O with 0 tries in `await.sh`, `run_jobs 1` | `overlap`, called in a subshell as the other trial breaks do, fails: no file saw another |

### TRACE-7.2: The same report

Implemented by: T4.

Fixture M: scenarios CAP-1.1, CAP-1.2 and CAP-1.3, and four test files.

| File | Does | Exits |
|---|---|---|
| `a_test.sh` | When `$D/side` exists, waits until `$TMP/err` holds `c_test.sh finished`. Then prints `ok CAP-1.1: works` and `ok CAP-1.2: works` | 0 |
| `b_test.sh` | Prints `FAIL CAP-1.2: broken` | 1 |
| `c_test.sh` | Prints `ok CAP-1.1: works` and `ok CAP-1.2: works` | 0 |
| `d_test.sh` | Prints `FAIL CAP-1.3: broken` | 0 |

`a` ends after `c`, so a report in the order of finishing would name `c_test.sh` for
CAP-1.1. For CAP-1.2 a passing file is read both before and after the failing one.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | M, one after another with `chk`; then make `$D/side` and `run_jobs 4` | Both runs: status 1 and exactly `CAP-1.1 tested a_test.sh`, `CAP-1.2 failing b_test.sh`, `CAP-1.3 failing d_test.sh` |
| b | edge | `mkF`, `run_jobs 2 --documents`, as CI does for documents only | Status 0 and the standard output of TRACE-6.1 a; no `b_test.sh.ran` |

### TRACE-7.3: Messages about failing files

Implemented by: T4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | `CAP-1.1\|not yet: r` and three files, `run_jobs 2`. `a_test.sh`: makes its mark, waits for the mark of `b`, then until `$TMP/err` holds `b_test.sh finished` and `c_test.sh finished`; writes `a1` to `a6`, a line each, to standard error; exits 3. `b_test.sh`: makes its mark, waits for the mark of `a`, writes `b1` to standard error, exits 4. `c_test.sh`: prints `FAIL NOPE-1.1: x`, exits 0 | Status 1, standard output `CAP-1.1 not-yet r`. Standard error by place is the progress of the three files, then exactly `trace.sh: a_test.sh exited 3`, `  a2`, `  a3`, `  a4`, `  a5`, `  a6`, `trace.sh: b_test.sh exited 4`, `  b1`, `trace.sh: c_test.sh printed a FAIL line but exited 0` |

`a` always ends last, whatever the start order, and no start order makes the files wait for
each other for ever. So a message written as soon as its file ends comes before the last
`finished` line, and the case fails. It also fails when `finished` lines are held back to
the end. That the exit status is 1 comes from the files alone: no scenario is failing.

### TRACE-7.4: Not asked for, or a wrong value

Implemented by: T4.

Fixture Q: `CAP-1.1|not yet: r`; `a_test.sh` exits 3; `b_test.sh` is a comment line longer and
exits 0. Both write `${TRACE_JOBS-unset}` to `$0.env` (for 7.7).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Q, without `TRACE_JOBS` (`chk`) | Status 1, `CAP-1.1 not-yet r`. Standard error, whole and in this order, not by place: `progress 1 2 a_test.sh`, `trace.sh: a_test.sh exited 3`, `progress 2 2 b_test.sh` |
| b | edge | Q, `run_jobs ''` | The same |
| c | edge | Q, `run_jobs 1` | The same |
| d | failure | A file that makes `$0.ran`; `run_jobs` with each of `0`, `-1`, `2x`, `1.5` and `00` | Each: status 2, nothing on standard output, standard error exactly `trace.sh: TRACE_JOBS must be a whole number above 0, got '<value>'`. After all five, no `.ran` file |

The message about `a` before `b` starts shows that the files run one after another: side by side
it comes at the end. No sleep is needed.

### TRACE-7.5: Interrupted

Implemented by: T4, cases d and e by T7, case f by T8, and case g by Build after Review, T9.

A `sh` that starts a command in the background makes it ignore an interrupt, and it cannot
undo that. So the test does not run `trace.sh` in the background, and a test file
sends the signal. It needs the process ID of `trace.sh`, which `exec` keeps:

`sh -c 'echo $$ > "$1"; shift; exec sh "$@"' _ "$D/pid" "$TRACE" "$S" "$T"`

with `TRACE_JOBS=2` in its environment and standard output in a file, not in `$(...)`,
which would wait for a worker that was left behind.

Fixture I: `CAP-1.1|not yet: r` and three test files with the same lines. Each file:

1. makes `$0.int` when it gets an interrupt, writes `$$` to `$0.pid`, then makes its mark in `$D/started`;
2. waits until two files have made their mark;
3. sends the signal to the process in `$D/pid`, if it can create the file `$D/sent`
   (`set -C`), so once;
4. calls `await false`, which takes at least 30 seconds, then makes `$0.end` and exits 0.

Fixture L: as I, but each file waits for one long command, as most of Gimli's own tests do.
Each file has `trap "exit 1" HUP INT TERM`, and a trap for `EXIT` that sleeps 1 second and
then makes `$0.clean`. It writes `$$` to `$0.pid`, runs `sh $D/long.sh` in the foreground,
then makes `$0.end` and exits 0. `long.sh` starts a `sleep 40` and writes its process ID to
`$0.sleep.pid`, then does steps 1 (the mark only), 2 and 3 of fixture I, and waits for the
`sleep`. So the file is surely waiting for a command when the signal is sent, and there is a
process below that command.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | I, signal `TERM` | Status 130, nothing on standard output; `$D/sent` exists; for each `.pid` file `kill -0` fails within 25 tries of `await`; then `$D/started` holds exactly two files, and there is no `.end` file |
| b | normal | I, signal `INT`, the command above run through `env --default-signal=INT` | The same |
| c | normal | I, signal `INT` to the whole process group (`kill -INT -<pid>`), which is what Ctrl+C does; the command of case b run by `bash` with `set -m`, which gives it a group of its own | The same; and there is no `.int` file: a test file that gets an interrupt and then a TERM can be cut short while it cleans up |
| d | normal | L, signal `TERM` | As case a, the `.sleep.pid` files included. Before that, right after the run: both files that started have their `.clean` file |
| e | normal | L, signal `HUP` | The same as d |
| f | edge | F75, `kill -KILL` to the process in `$D/pid` | `$D/sent` exists; the two running files end; once both their workers are gone, `$D/started` holds exactly two files, each with its `.end` file |
| g | edge | Two test files that leave a `.ran` file, and an `awk` first on `PATH` that sends `HUP` to the process in `$D/pid` once, while `trace.sh` reads the spec. A `TMPDIR` of its own | Status 130, nothing on standard output, no `.ran` file, and the `TMPDIR` is empty. Skipped where e is |
| h | edge | L, signal `TERM`, and a `ps` first on `PATH` that replaces each user name by `Student 2` | The same as d: a user name that ends in a number does not hide the process IDs |

Fixture F75: `CAP-1.1|not yet: r` and three test files with the same lines. Each makes its
mark in `$D/started`, waits until two files have made theirs, sends the signal as in step 3
of fixture I, waits until the process in `$D/pid` is gone, writes `$PPID`, its worker, to a
file in `$D/workers`, then makes `$0.end` and exits 0. The test waits until both workers are
gone, so a third file that a worker took would have started by then: the case does not
depend on time. An outright kill leaves the work folder of `trace.sh` behind, so the run
gets a `TMPDIR` of its own in the test's temporary folder.

- Case b needs that option because `trace_test.sh` itself ignores an interrupt when a worker in CI
  runs it. Try first whether
  `env --default-signal=INT sh -c 'trap "echo got" INT; kill -INT $$' 2> /dev/null` prints
  `got`. If not, print a `skip TRACE-7.5: b, ...` line with the reason; case a still proves
  the scenario.
- Case c needs `bash` and `set -m`, and the probe of case b. Without one of them it prints a
  `skip` line too. Cases a and b signal only `trace.sh`, so they do not see an
  interrupt that reaches a test file.
- The `.clean` files of d and e show that the files were stopped through their trap, that
  nothing cut the cleanup short, and that `trace.sh` waited for it.
- Case e runs through `env` alone when that leaves a hangup at its default, or else through
  `env --default-signal=HUP`, because a worker in CI makes `trace_test.sh` ignore a hangup.
  When neither works it prints a `skip` line; case d still shows the same way of stopping.
- Two things have no case, to keep the slowest test file from getting slower, and were tried
  by hand: a file that outlasts the 10 seconds, and a TERM to the whole process group.
- 25 tries are far fewer than the 150 of step 4, so a file that was not stopped is still there.
  The absent `.end` shows that `trace.sh` did not just wait for the files to end.
- When a file was not stopped, the test ends it with `kill -KILL` after the check.

### TRACE-7.6: A test file without a result

Implemented by: T4, T9.

A test file stops its own worker with `kill -KILL "$PPID"`, as `task_commit_test.sh` does
with its parent. That works in Git Bash, and no trap of the worker can catch it. The test file
then ends by itself, with status 0, which nobody records. The shell may print a line of its own
about the killed worker, so these cases look for lines and do not compare standard error whole.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | CAP-1.1 and CAP-1.2; `a_test.sh` prints `ok CAP-1.1: works`, writes `boom` to standard error, stops its worker and exits 0; `b_test.sh` prints `ok CAP-1.2: works`; `run_jobs 2` | Status 1, `CAP-1.1 failing a_test.sh` and `CAP-1.2 tested b_test.sh`; the lines of standard error that match `^trace\.sh: .* gave no result$` are exactly `trace.sh: a_test.sh gave no result`; `  boom` is a line of it |
| b | failure | `CAP-1.1\|not yet: r`; `a_test.sh`, `b_test.sh` and `c_test.sh` each stop their worker and exit 0; `run_jobs 2`, so one file never starts | Status 1, `CAP-1.1 not-yet r`; the matching lines are exactly those of `a_test.sh`, `b_test.sh` and `c_test.sh`, in that order |
| c | failure | `CAP-1.1\|not yet: r`; `a_test.sh` has a trap that leaves a `.clean` file, notes its process ID, stops its worker, and then runs `sleep 40`; `b_test.sh` exits 0; `COLUMNS=40`, and a `ps` first on `PATH` that shows the folder of the case, `76c-josé`, as `76c-jos??`; `run_jobs 2` | Status 1, `CAP-1.1 not-yet r`; the matching line is that of `a_test.sh`; right after the run its `.clean` file is there, there is no `.end` file, no line says `still runs`, and its process is gone |
| d | failure | As c, without the `ps` and `COLUMNS`, but `b_test.sh` waits until `a_test.sh` has stopped its worker, sends `TERM` to `trace.sh` and waits for a TERM | Status 130, and for `a_test.sh` the same files and no `still runs` |
| e | failure | As c, without the `ps` and `COLUMNS`, but the trap of `a_test.sh`, which runs when `trace.sh` stops it at the end, sends `TERM` to `trace.sh` first | The same as d |
| f | failure | As c, without `COLUMNS`, but the `ps` shows the files in another folder, as when the ID is now the process of a file with the same name in another worktree | Status 1, `CAP-1.1 not-yet r`; no `.clean` file, and `trace.sh: a_test.sh still runs` is a line of standard error. The case then ends the process itself |

Case b is the one where nothing but the missing result can fail the run.

### TRACE-7.7: The setting stays out of the tests

Implemented by: T4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The run of 7.1 a (`TRACE_JOBS=2`) | Each of the three `.env` files holds exactly `unset` |
| b | edge | The runs of 7.4 b (empty) and 7.4 c (`1`); remove the `.env` files before each run | After each run both `.env` files hold exactly `unset` |

## A changed case: TRACE-4.4 c

Implemented by: T4. The scenario does not change, and the other existing cases stay as they are.

The case fails when the quick file takes more than 2 seconds, which can happen on a busy
machine. Compare it with the slow file instead: replace `[ "$_sb" -le 2 ]` by
`[ "$_sb" -lt "$_sa" ]`. The fixture, the label and the other conditions stay: both
durations are there, and the slow one is from 3 to 59.

It still fails on what it is for:

| Wrong code | `_sa` | `_sb` | Result |
|---|---|---|---|
| The quick file gets the total since the start | 3 | 3 or more | fails: not less |
| The quick file gets the slow file's duration | 3 | 3 | fails: not less |
| The slow file gets the quick file's duration | 0 | 0 | fails: `_sa` below 3 |
| The two are swapped | 0 | 3 | fails: `_sa` below 3 |
