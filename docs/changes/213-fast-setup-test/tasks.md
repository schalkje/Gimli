# Tasks: a fast setup_test.sh and visible trace.sh progress

Part of the [change folder for #213](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3, T4, T8, T9 | Progress in trace.sh, documentation and the final check |
| B | T5, T6, T7 | The speed of setup_test.sh and setup.sh |

### T1: Test design for TRACE-4.4 and failing groups

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/213-fast-setup-test/test-design.md`
- **Covers:** TRACE-4.4
- **Status:** done

Write the cases for TRACE-4.4, and the cases that show a broken check and a
group that stops early make `setup_test.sh` exit 1. Say how the existing check
TRACE-4.3 b changes: a passing file now appears in progress lines, so the
check is that it is not reported as failing.

### T2: Apply the traceability delta

- **Stream:** A
- **Depends on:** T1
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/traceability/spec.md`
- **Covers:** TRACE-4.4
- **Status:** done

Apply the delta to the living spec.

### T3: Progress lines in trace.sh

- **Stream:** A
- **Depends on:** T1, T2
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/trace.sh`
- **Covers:** TRACE-4.4
- **Status:** done

Print the start and finish line of each test file on standard error, as design
decision 7 gives them, and update the header comment.

### T4: Test the progress lines

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/trace_test.sh`
- **Covers:** TRACE-4.4
- **Status:** done

Implement the TRACE-4.4 cases of `test-design.md` and change TRACE-4.3 b as it
says.

### T5: Record the baseline

- **Stream:** B
- **Depends on:** none
- **Kind:** review
- **Complexity:** medium
- **Owns:** `docs/changes/213-fast-setup-test/evidence/baseline.md`
- **Covers:** none
- **Status:** done

With the scripts of `origin/main`, on Windows, record the duration of
`setup_test.sh`, idle and under the AC1 load, and its sorted `ok` lines.
Record for `setup.sh` the output, exit status, `gh` calls and checksums of the
written files for a first run, a second run and a run with a label that cannot
be created. Write down the commands, so that T6 and T9 repeat them.

### T6: Fewer processes in setup.sh

- **Stream:** B
- **Depends on:** T5
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/setup.sh`
- **Covers:** none
- **Status:** done

Start fewer processes, mainly in the label loop, without changing behaviour
(design decision 6). Compare with the baseline of T5 and report the time of
one run before and after.

### T7: Run setup_test.sh side by side

- **Stream:** B
- **Depends on:** T1, T6
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/setup_test.sh`
- **Covers:** none
- **Status:** done

Split the cases into groups run by a limited number of workers and write the
checks with fewer processes (design decisions 1 to 5). Keep every check and
every `ok` line. Measure AC1; over 5 minutes, stop and report the numbers.

### T8: Document progress and duration

- **Stream:** A
- **Depends on:** T3, T7
- **Kind:** docs
- **Complexity:** low
- **Owns:** `scripts/README.md`
- **Covers:** none
- **Status:** done

Describe the progress lines of `trace.sh`, `SETUP_TEST_JOBS`, and how long the
tests take on Windows, from the times T7 measured.

### T9: Check the whole change

- **Stream:** A
- **Depends on:** T4, T7, T8
- **Kind:** review
- **Complexity:** high
- **Owns:** `docs/changes/213-fast-setup-test/evidence/result.md`
- **Covers:** none
- **Status:** done

Run the full `scripts/trace.sh` and keep its standard error. Compare the
sorted `ok` lines and the `setup.sh` behaviour with the baseline. Time AC1
under its load. Run `setup_test.sh` again and with `SETUP_TEST_JOBS=1`. Show
AC3 with a case broken on purpose and with a group stopped early, in a copy
outside the repository.
