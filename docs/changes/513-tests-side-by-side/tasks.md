# Tasks: Run the test files side by side

Part of the [change folder for #513](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T6, T7, T8, T9 | The test cases, `trace.sh` itself, the final review, and the fixes after Review |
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
- **Status:** done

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
- **Status:** done

Reads the whole change against the spec and the design. Also looks in all test files
for what they could share when they run together, and for limits on time that a busy
machine can break, as the design's Risks say. Build commits the fixes of its findings
with this task. Build saves no evidence: the times come from CI on the pull request.

### T7: Stop a test file that is busy with a command

- **Stream:** A
- **Depends on:** T6
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/trace.sh`, `scripts/tests/trace_test.sh`, `scripts/README.md`, `docs/changes/513-tests-side-by-side/test-design.md`
- **Covers:** TRACE-7.5
- **Status:** done

The findings of Review on pull request #518. All four are fixed here:

1. Side by side, an interrupt or TERM ends `trace.sh` with 130 while a test file that has
   `trap 'exit 1' HUP INT TERM` and a long running command goes on. Build decision 10 of
   the design in `stop`. What a test file cleans up in its trap must not be cut short: read
   the processes below a file before it gets its TERM, and never send it a second one while
   it may be cleaning up.
2. A hangup leaves the workers and the test files running. It leads to `stop` too, side by
   side only.
3. The advice on when to use `TRACE_JOBS`, in `scripts/README.md` and in the header of
   `trace.sh`, also says that no test file may depend on getting an interrupt itself.
4. The rules for writing a test in `scripts/README.md`, section Tests, say that CI runs
   four files at the same time: a test shares no file, port or fixed path with another and
   has no tight time limit.

Adds cases to TRACE-7.5 in `test-design.md` and `trace_test.sh`: a test file with such a
trap and a long running command, which also shows that its cleanup was done; and a hangup.
Corrects what the README and the test design say about stopping.

### T8: One rule for stopping

- **Stream:** A
- **Depends on:** T7
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/trace.sh`, `scripts/tests/trace_test.sh`, `scripts/README.md`, `docs/specs/traceability/spec.md`, `docs/changes/513-tests-side-by-side/specs/traceability/delta.md`, `docs/changes/513-tests-side-by-side/test-design.md`
- **Covers:** TRACE-7.5
- **Status:** done

Review found gaps in T7's fix. Decision 10 of the design is now the whole rule. It holds
in every place that has it: TRACE-7 and TRACE-7.5 in the spec and the delta, the header and
comments of `trace.sh`, the section `trace.sh` of `scripts/README.md`, and the test design.

What the rule must do, each found or already right:

1. An interrupt, a hangup or TERM stops the running files, starts no other, and exits 130.
2. A file that waits for a long command is stopped, and its cleanup is done.
3. A test file gets no interrupt or hangup of its own.
4. A file that has not ended after 10 seconds is named, and the spec says so.
5. `trace.sh` killed outright (`kill -KILL`): no other file starts. New case f.
6. What starts after `ps` was read gets no signal, and a cleanup already under way can be
   cut short: said where the rule stands.

### T9: The last two findings on stopping

- **Stream:** A
- **Depends on:** T8
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/trace.sh`, `scripts/tests/trace_test.sh`, `scripts/README.md`, `docs/specs/traceability/spec.md`, `docs/changes/513-tests-side-by-side/specs/traceability/delta.md`, `docs/changes/513-tests-side-by-side/design.md`, `docs/changes/513-tests-side-by-side/test-design.md`
- **Covers:** TRACE-7.5, TRACE-7.6
- **Status:** done

The owner asked for both after the last review. Build did this task itself.

1. A user name that ends in a separate number, such as `Student 2`, hid the process IDs in
   `ps -ef`, so that no test file was stopped. Case h of TRACE-7.5.
2. A test file whose worker was killed went on after `trace.sh` had ended. It is now stopped
   when all workers are gone, and when a signal stops the run. Cases c, d and e of TRACE-7.6.
