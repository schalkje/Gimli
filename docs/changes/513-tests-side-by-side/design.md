# Design: Run the test files side by side

Part of the [change folders](../README.md).

- **Issue:** #513, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #513, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [traceability](specs/traceability/delta.md).

## Approach

[`scripts/trace.sh`](../../../scripts/trace.sh) runs the test files one after
another. With `TRACE_JOBS` set to a number above 1, it starts that many
workers instead. Each worker claims the next file nobody has claimed, runs it, keeps its
output in files of its own, and goes on until none is left. When all workers
are done, `trace.sh` puts the results together in byte order, so the report
does not depend on which file finished first.

Gimli's own [CI](../../../.github/workflows/ci.yml) sets `TRACE_JOBS: 4` for
both steps that run tests. Without the variable nothing changes, so a
repository that uses Gimli notices nothing.

## Decisions

1. **An environment variable, not an option.** By section 7 of
   [the preamble](../../../skills/_shared/preamble.md), a CI step with other
   arguments is not the test command `CLAUDE.md` lists, and `/gimli:test` would
   run all of it again locally.
2. **Off unless asked for.** Tests of another repository may share a file, a port
   or a database. Only that repository can know.
3. **Workers that claim a file by creating one.** The shell creates a file that must not
   exist yet (`set -C`), which succeeds for one worker only. `mkdir` can succeed for two at
   the same moment on Ubuntu 26.04 ([portability traps](../../../scripts/README.md)).
   `wait -n` does not work in every `sh`, and with `xargs -P` an interrupt does not
   reliably reach the tests.
4. **One after another keeps its present path.** With one job the files run in the
   main process, as now: the message about a failing file comes right after it,
   and Ctrl+C reaches the test directly.
5. **Messages about failing files come at the end, in byte order.** Side by side they
   could mix with other lines. The `started` and `finished` lines are still written
   at once, each in one write.
6. **A file without a result fails the run.** When a worker dies, its file has no exit
   status. That is a failure, never a pass.
7. **The largest files start first.** A long test that starts last makes the whole run
   wait. Size is a fair guess of duration that nobody has to maintain. With the
   times of run 53017494741 and four workers it gives about 205 seconds, against
   688 now. That is a calculation, which leaves out that tests running together slow
   each other down. The number in `[<i>/<n>]` stays the place in byte order.
8. **The setting does not reach the tests.** `trace.sh` removes `TRACE_JOBS` from the
   environment before it starts a test, so a test that runs `trace.sh` gets the
   normal behaviour.
9. **Four in CI.** One per core: GitHub's [standard machines](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
   for public repositories have four, on Linux and on Windows.

10. **Stopping ends what a test file is waiting for, and waits for the file.** A `sh` with a
   trap acts on a TERM only when its running command ends, and that command ignores an
   interrupt. So `stop` reads from `ps -ef` which processes each running test file has
   below it, sends TERM to the file and to those, and waits until the files have ended,
   with a limit. A file that still runs then is named on standard error. A hangup of
   `trace.sh` stops a run side by side too.

## Where it lands

- `scripts/trace.sh`: the workers, and `TRACE_JOBS` in the header.
- `.github/workflows/ci.yml`: `TRACE_JOBS: 4` on both steps, with the reason.
- `docs/specs/traceability/spec.md`: requirement TRACE-7.
- `scripts/README.md`, section `trace.sh`: `TRACE_JOBS`, what changes in the
  messages, when it is safe to use, and exit status 2 for a wrong value.
- `scripts/tests/trace_test.sh`: the cases of TRACE-7.
- `scripts/tests/ci_systems_test.sh`: it compares the text of the CI steps.

No ADR: the choices bind nothing outside `trace.sh` and are easy to reverse.

## Risks

- **Tests that disturb each other.** On 2027-01-01 all 22 files passed four at a time on
  Windows, once. The review task looks for anything they share: fixed paths
  outside their temporary folder, the repository's own files, and git settings.
- **A failure that gets lost.** Decision 6, and cases for a worker that dies and for a
  failing and a passing test of the same scenario.
- **Tests that measure time.** `trace_test.sh` has limits on durations, which a busy
  machine can break. The review task looks for them.
- **Less gain than hoped.** The issue asks for a shorter time, not a fixed one. The
  number decides about #517.
