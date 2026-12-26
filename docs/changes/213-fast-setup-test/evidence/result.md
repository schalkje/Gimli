# Result: the checks of T9

Part of the [change folder for #213](../design.md). Run on the owner's Windows
machine (12 cores) on 2026-12-26.

## AC1: duration under load

At commit `23ab601`, with four loops that keep starting `sed` for the whole
run: status 0, 109 s, `setup_test: 83 passed, 0 failed`. After the fixes
below, without the loops: status 0, 92 s, the same summary.

## AC2: waived

The owner waived the comparison with the old version on 2026-12-26.

## AC3: failing checks and groups

At `23ab601`, in copies outside the repository. The cases are those of
[`test-design.md`](../test-design.md#setup_testsh-failing-checks-and-groups-ac3).

| Case | Status | Result |
|---|---|---|
| a, unchanged | 0 | 83 passed, in the order of the script |
| b, one worker | 0 | The same output as a (722 s) |
| c, a slow group | 0 | The same output as without the delay (reduced set of groups) |
| d, invalid `SETUP_TEST_JOBS` | 1 | The one `must be a positive number` line |
| e and f, a broken check, also in one part of a split case | 1 | A `FAIL` line for each case; 81 passed, 2 failed |
| g, h and i, a group or part stopped early | 1 | A `stopped early` line for each; 80 passed, 4 failed |
| j, the same with one worker | 1 | The same output as with six (reduced set of groups) |

The second default run that case b also asks for was not made on its own; the
test ran in full several more times, each with the same summary.

`setup_test.sh` also passed on Ubuntu 24.04 with dash, 83 of 83. macOS was not
run by hand; CI covers it.

## AC4: progress of a full run

`scripts/trace.sh` at `23ab601`: exit 0, no scenario uncovered or failing.
Other checks ran on the machine at the same time. Its standard error:

```text
trace.sh: [1/7] notes_test.sh started
trace.sh: [1/7] notes_test.sh finished in 47 s
trace.sh: [2/7] plugin_test.sh started
trace.sh: [2/7] plugin_test.sh finished in 175 s
trace.sh: [3/7] route_test.sh started
trace.sh: [3/7] route_test.sh finished in 27 s
trace.sh: [4/7] setup_test.sh started
trace.sh: [4/7] setup_test.sh finished in 118 s
trace.sh: [5/7] skills_test.sh started
trace.sh: [5/7] skills_test.sh finished in 186 s
trace.sh: [6/7] tasks_test.sh started
trace.sh: [6/7] tasks_test.sh finished in 86 s
trace.sh: [7/7] trace_test.sh started
trace.sh: [7/7] trace_test.sh finished in 438 s
```

## Findings of the review, fixed in this task

- `setup_test.sh` could lose results on a full disk and still pass. The end
  marker now holds the number of result lines, and the parent checks it.
- `setup.sh` did not start from a path written only with backslashes.
- `setup.sh` emptied the target's file when a template or workflow of the
  plugin could not be read. It now reports the item as failed.
- `setup.sh` damaged the last line of a `.gitignore` that can be written but
  not read. It now reports the item as failed.

Each fix was checked by hand on Windows.
