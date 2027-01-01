# Tasks: Run the test files side by side

Part of the [change folder for #513](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T6 | The test cases, `trace.sh` itself, and the final review |
| B | T2, T5 | The living spec and the documentation |
| C | T4 | The tests |

### T1: Design the tests

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/513-tests-side-by-side/test-design.md`
- **Covers:** TRACE-7.1, TRACE-7.2, TRACE-7.3, TRACE-7.4, TRACE-7.5, TRACE-7.6, TRACE-7.7
- **Status:** done

Decides the cases for each scenario, for `scripts/tests/trace_test.sh`. Shows that files
overlap, and how many, by files the tests write themselves, not by how long a run
takes. Every wait for another file has a limit, after which the case fails. Includes
the trial break. Keep the cases few and quick: `trace_test.sh` is the slowest file.

### T2: Add TRACE-7 to the spec

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/traceability/spec.md`
- **Covers:** none
- **Status:** done

Adds requirement TRACE-7 as the delta has it, after TRACE-6.

### T3: Run the files side by side

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/trace.sh`, `.github/workflows/ci.yml`, `scripts/tests/ci_systems_test.sh`
- **Covers:** TRACE-7.1, TRACE-7.2, TRACE-7.3, TRACE-7.4, TRACE-7.5, TRACE-7.6, TRACE-7.7
- **Status:** done

Builds decisions 1 to 9 of the design in `trace.sh`, and describes `TRACE_JOBS` in its
header. Sets `TRACE_JOBS: 4` on both steps of the job `trace` that run tests, with the reason
in the comment at the top of the workflow, and adapts `ci_systems_test.sh` where it
compares the text of those steps. Plain `sh`, for Linux and Git Bash. Mind that a
command started in the background ignores an interrupt, so the workers and tests
are stopped with TERM.

### T4: Test TRACE-7

- **Stream:** C
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/trace_test.sh`
- **Covers:** TRACE-7.1, TRACE-7.2, TRACE-7.3, TRACE-7.4, TRACE-7.5, TRACE-7.6, TRACE-7.7
- **Status:** todo

Adds the cases of `test-design.md` in the style of the file, and names them in its
header. The existing cases prove that nothing changes without `TRACE_JOBS`, so they stay
as they are, except TRACE-4.4 c: it compares a duration with a fixed 2 seconds, which a
busy machine can break by chance, and now compares it with the slow file's.

### T5: Document TRACE_JOBS

- **Stream:** B
- **Depends on:** T2, T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `scripts/README.md`
- **Covers:** none
- **Status:** done

Section `trace.sh`: what `TRACE_JOBS` does, that it is off by default, when another
repository can use it safely (its test files share no file, port or database), what
changes on standard error, and exit status 2 for a wrong value.

### T6: Final review

- **Stream:** A
- **Depends on:** T1, T2, T3, T4, T5
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec and the design. Also looks in all test files
for what they could share when they run together, and for limits on time that a busy
machine can break, as the design's Risks say. Build commits the fixes of its findings
with this task. Build saves no evidence: the times come from CI on the pull request.
