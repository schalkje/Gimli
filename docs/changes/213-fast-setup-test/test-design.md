# Test design: a fast setup_test.sh and visible trace.sh progress

Part of the [change folder for #213](design.md).

The cases the tests of this change must cover. T4 implements the TRACE-4.4
cases in `scripts/tests/trace_test.sh`. The
[`setup_test.sh` cases](#setup_testsh-failing-checks-and-groups-ac3) have no
scenario ID: T7 implements the behaviour and T9 checks it by hand.

## Shared fixtures and conventions

### Progress lines of trace.sh

- The two lines are `trace.sh: [<i>/<n>] <test file> started` and
  `trace.sh: [<i>/<n>] <test file> finished in <s> s`, on standard error.
- `<n>` is the number of `*_test.sh` files directly in the tests folder.
  `<i>` counts from 1 in the order they run (byte order). Both are decimal
  with no padding.
- `<test file>` is the file name without its folder, as it is, unquoted: the
  name the `exited` message already uses.
- `<s>` is a whole number, 0 or more, with no leading zero or decimals. The
  code is free to choose the clock and how it rounds.
- Order for each file: `started` (written before the file runs), `finished`,
  then the file's `exited <status>` line with its five-line tail, or its
  `printed a FAIL line but exited 0` line. The next file's `started` comes
  after those. The heading and duplicate ID messages stay after the last
  file.
- A run that runs no test file writes no progress line: an exit with status 2,
  or a tests folder with no `*_test.sh` file.
- A test file's own standard error still appears only as the indented tail of
  a failing file.
- An interrupted run owes no `finished` line.

### In trace_test.sh

- Fixtures are built with `fx`, `mkspec`, `mktest` and `mkcheck` and removed
  by the existing trap. Standard output and status are compared with `chk`, as
  now.
- A new helper compares the whole standard error of the last run with an
  expected text, after replacing `<s>` by `N` in the `finished` lines. It
  replaces only a well-formed number (`[0-9]` or `[1-9][0-9]*`), so any other
  form stays and fails the comparison. Written `check_errs` below; in the
  expected blocks, `N` is that replacement.
- Check lines are `TRACE-4.4: <letter>, <description>`.
- Trial break: case k.

## Cases

### TRACE-4.4: Progress per test file

Implemented by: T4. These cases also cover the progress sentence and the
"standard output holds only the scenario lines" sentence of the modified
requirement TRACE-4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Specs CAP-1.1, CAP-1.2. `a_test.sh` passes CAP-1.1. `b_test.sh` prints `FAIL CAP-1.2: broken`, writes `boom` to standard error, exits 1 | Status 1. Output is exactly `CAP-1.1 tested a_test.sh`, `CAP-1.2 failing b_test.sh`. Standard error is block a. No carriage return (`check_nocr`) |
| b | normal | Spec `CAP-1.1\|not yet: r`. `a_test.sh` and `b_test.sh` each copy the run's standard error file (`$TMP/err`) to `$0.seen` and exit 0 | Status 0, output `CAP-1.1 not-yet r`. `a_test.sh.seen` is block b1, `b_test.sh.seen` is block b2: each line is there when its moment comes, not at the end |
| c | edge | `a_test.sh` runs `sleep 3`; `b_test.sh` only exits 0 | `a_test.sh finished in <s> s` has 3 <= `<s>` <= 59; `b_test.sh`'s has 0 <= `<s>` <= 2. So `<s>` is this file's duration, not a running total or a clock time |
| d | edge | Spec `CAP-1.1\|not yet: r`. Files `a_test.sh`, `B_test.sh`, `c d_test.sh`, all exit 0; also `helper.sh` and `sub/e_test.sh` | Status 0. Standard error is block d: byte order, `<n>` 3, the space in a name kept, the other two files not counted |
| e | edge | Spec as d. Ten files `t01_test.sh` to `t10_test.sh`, all exit 0 | 20 lines, from `trace.sh: [1/10] t01_test.sh started` to `trace.sh: [10/10] t10_test.sh finished in N s`, in order, `<i>` 1 to 10 with no padding |
| f | failure | Spec `CAP-1.1\|not yet: r`. `a_test.sh` prints `FAIL NOPE-1.1: x` and exits 0; `b_test.sh` prints nothing and exits 3 | Status 1, output `CAP-1.1 not-yet r`. Standard error is block f: `finished` is written whatever the result, before the message about the file |
| g | edge | Spec `CAP-1.1\|not yet: r` with `#### Scenario CAP-1.2 S` appended. `a_test.sh` writes `trace.sh: [9/9] x_test.sh started` to standard error and exits 0 | Status 1, output `CAP-1.1 not-yet r`. Standard error is block g: the passing file's own error text is not shown, and the heading message follows the progress lines |
| h | edge | Spec `CAP-1.1\|not yet: r`, empty tests folder | Status 0, output `CAP-1.1 not-yet r`, standard error empty |
| i | edge | As h, the tests folder holding only `helper.sh` and `x_test.txt` | As h |
| j | failure | A test file present, `TRACE_RUNNING` holding the tests folder (`run_with`) | Status 2, no output. Standard error is exactly `trace.sh: already running the tests in <physical tests folder>`; the test file is not run |
| k | trial break | The last run of case a, or a run like it | `check_errs` with an expected text that lacks one `finished` line fails (run in a subshell, as the other trial breaks; prints `ok   trial-break: ...`) |

Usage errors and missing or unreadable folders are refused before the tests
are listed. The TRACE-5.5, 5.6, 5.7 and 5.8 checks that compare the whole
standard error of those runs already show that no progress line is written.

Block a:

```text
trace.sh: [1/2] a_test.sh started
trace.sh: [1/2] a_test.sh finished in N s
trace.sh: [2/2] b_test.sh started
trace.sh: [2/2] b_test.sh finished in N s
trace.sh: b_test.sh exited 1
  boom
```

Block b1:

```text
trace.sh: [1/2] a_test.sh started
```

Block b2:

```text
trace.sh: [1/2] a_test.sh started
trace.sh: [1/2] a_test.sh finished in N s
trace.sh: [2/2] b_test.sh started
```

Block d:

```text
trace.sh: [1/3] B_test.sh started
trace.sh: [1/3] B_test.sh finished in N s
trace.sh: [2/3] a_test.sh started
trace.sh: [2/3] a_test.sh finished in N s
trace.sh: [3/3] c d_test.sh started
trace.sh: [3/3] c d_test.sh finished in N s
```

Block f:

```text
trace.sh: [1/2] a_test.sh started
trace.sh: [1/2] a_test.sh finished in N s
trace.sh: a_test.sh printed a FAIL line but exited 0
trace.sh: [2/2] b_test.sh started
trace.sh: [2/2] b_test.sh finished in N s
trace.sh: b_test.sh exited 3
```

Block g (`<S>` is the specs folder as given):

```text
trace.sh: [1/1] a_test.sh started
trace.sh: [1/1] a_test.sh finished in N s
trace.sh: <S>/a/spec.md:13: not a scenario heading: #### Scenario CAP-1.2 S
```

### Existing checks in trace_test.sh that progress lines break

T4 changes these two:

| Check | Now | Becomes |
|---|---|---|
| TRACE-4.3 b | Fails if `b_test.sh` appears anywhere in standard error | Fails if standard error holds `trace.sh: b_test.sh ` (the start of both failure messages, not of a progress line). Label: `TRACE-4.3: b, a passing file is not reported as failing` |
| TRACE-2.3 f, the standard error check (fixture `23f`) | Standard error is empty; the run has one test file | `check_errs` with exactly `trace.sh: [1/1] a_test.sh started` and `trace.sh: [1/1] a_test.sh finished in N s`. Label: `TRACE-2.3: f, only progress lines on standard error` |

No other check needs a change. The other "empty standard error" checks
(TRACE-1.7 d, f, k, n and 4.1 b) run no test file. The other whole-text
comparisons (`check_err_is`, `check_refused`, TRACE-5.7 e) are of runs refused
with status 2. `check_err` matches a part of the text.

## setup_test.sh: failing checks and groups (AC3)

Implemented by: T7. Checked by hand by T9. These prove AC3 and belong to no
scenario, so they add no permanent check line to `setup_test.sh`: the set of
`ok` lines stays that of the baseline.

### Conventions

- Standard output holds the result lines as now (`ok <ID>: <letter>, ...`,
  `FAIL <ID>: <letter>, ...` with its `     failed checks: ...` line), any
  `FAIL setup_test: ...` line, and last
  `setup_test: <p> passed, <f> failed`. `<p>` is the number of lines starting
  `ok `, `<f>` the number starting `FAIL `. The status is 1 when `<f>` is not
  0, else 0.
- A group has stopped early when, after all workers have ended, it has no end
  marker: whatever its exit status, and also when no worker ran it. The marker
  is written by the group's last command, never by an `EXIT` trap.
- For each such group the parent prints
  `FAIL setup_test: group <group> stopped early`. `<group>` is the ID and
  letter of the first case the group reports, such as `INSTALL-2.1 k`; a part
  of a split case adds ` part <n>`, counting from 1.
- Order is that of the script on `origin/main`. A stopped group's finished
  result lines are printed, then its `stopped early` line, in the group's
  place.
- INSTALL-2.6 k is a split case. A split case has one result line and at most
  one `failed checks:` line,
  holding the failed checks of every part. It is `ok` only when every part
  ended with its marker and passed. When a part stopped, the case's `FAIL`
  line comes first, then the part's `stopped early` line; whether a
  `failed checks:` line stands between them is free.
- A group's standard error reaches the test's standard error; where among the
  other lines is free.
- `SETUP_TEST_JOBS` unset or empty gives the default. A positive whole number
  is the number of workers, also above 12. Any other value prints only
  `FAIL setup_test: SETUP_TEST_JOBS must be a positive number: <value>` and
  exits 1 before any case runs.
- Free, and no check depends on it: how cores are counted and what is used
  when they cannot be, the number of groups, the marker's name, and whether
  results are printed as they come or at the end.

### How T9 runs them

Copy the committed tree outside the repository (`git archive HEAD` into an
empty temporary folder, so without `.git`) and edit only that copy's
`scripts/tests/setup_test.sh`. Run it with `sh`, keeping standard output and
status. Injections in different groups may share a run (e with f; g, h and i);
their counts add up. Below, `N` is the number of `ok` lines in the baseline
and "the reference" is the standard output of case a.

| Case | Kind | Run and injection | Expected |
|---|---|---|---|
| a | normal | Unchanged copy, default workers | Status 0. The `ok` lines, sorted, equal the baseline's; in order, they equal the unsorted output of `origin/main`. No `FAIL` line. Last line `setup_test: N passed, 0 failed` |
| b | normal | Unchanged copy: once more, and once with `SETUP_TEST_JOBS=1` | Both: status 0, output byte for byte the reference |
| c | edge | `sleep 60` before `verdict INSTALL-2.1 a` | Output byte for byte the reference: a group that ends late is still printed in its place |
| d | failure | `SETUP_TEST_JOBS=0`, then `=x` | Status 1 and the one `must be a positive number` line, with `0` and `x` |
| e | failure | `chk 'broken on purpose' false` before `verdict INSTALL-2.1 a` | Status 1. In place of a's `ok` line: `FAIL INSTALL-2.1: a, the first run creates every item`, then `     failed checks: [broken on purpose] ` (with the trailing space). Other result lines unchanged. `N-1 passed, 1 failed` |
| f | failure | The same `chk` in one part only of the split case INSTALL-2.6 k | Status 1. One line for the case, `FAIL INSTALL-2.6: k, rules that are not the entry are not taken for it`, no `ok` line for it; its `failed checks:` line holds `broken on purpose`. `N-1 passed, 1 failed` |
| g | failure | `exit 0` before `verdict INSTALL-2.1 l` (dependent cases k and l) | Status 1. k's `ok` line stays, no result line for l, then `FAIL setup_test: group INSTALL-2.1 k stopped early`. `N-1 passed, 1 failed` |
| h | failure | `exit 3` before `verdict INSTALL-2.1 a` | Status 1. No result line for a; the `stopped early` line of its group stands in the group's place. Every other group reports. `N-1 passed, 1 failed` |
| i | failure | `exit 0` in the second part of INSTALL-2.6 k, before it records its result | Status 1. The case's `FAIL` line, no `ok` line for it, then `FAIL setup_test: group INSTALL-2.6 k part 2 stopped early`. `N-1 passed, 2 failed` |
| j | failure | The injections of g, h and i again, with `SETUP_TEST_JOBS=1` | Output byte for byte that of the default run: a stopped group does not stop its worker's later groups |

The counts of g and h assume that no case follows the stopped one in its
group; each that does is lost too and lowers `<p>` by one. If g and h fall in
one group, run them apart.
