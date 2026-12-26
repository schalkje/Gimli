# Design: a fast setup_test.sh and visible trace.sh progress

Part of the [change folders](../README.md).

- **Issue:** #213, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #213, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [traceability](specs/traceability/delta.md).

## Approach

`setup_test.sh` is slow on Windows because Git Bash emulates `fork`: starting
a process costs about 35 to 65 ms, one `setup.sh` run takes about 6 s, and
the test makes about 160 runs, 144 of them complete, one after another. The
test's own checks cost about as much again.

Three changes bring it down: independent cases run side by side, each check
starts fewer processes, and `setup.sh` itself starts fewer processes. Under
the load of AC1, 12 complete `setup.sh` runs side by side took 20 s, so the
144 runs alone need about 4 minutes with today's `setup.sh`; that is why the
script is in scope.

`trace.sh` gets a line on standard error when a test file starts and another
when it finishes. Standard output is unchanged.

## Decisions

1. **Groups with their own state.** The cases become groups that run in
   their own process with their own temporary folder, stub logs, labels file
   and `HOME`. Cases that build on each other stay in one group: INSTALL-2.1
   k and l, 3.1 d and e, 3.2 a to d, 2.7 c and o.
2. **Long cases are split.** A case with many fixtures, such as INSTALL-2.6 k
   with 16 `setup.sh` runs, runs its fixtures in parts, so that no single
   group decides the total time. The parent still prints one line for the
   case, `ok` only when every part passed.
3. **Workers in plain POSIX shell.** A fixed number of workers each take the
   next free group, so `wait -n` is not needed. A group is claimed by
   creating a file with the shell's `set -C`, not with `mkdir`: that of
   uutils, on Ubuntu 26.04, can succeed for two workers at once. The
   number is that of the cores, at most 12; `SETUP_TEST_JOBS` overrides it.
4. **No silent loss.** The parent prints the results in the original order.
   A `FAIL` line, or a group that stops without writing its end marker,
   makes the test exit 1, and the parent names the group.
5. **Every check stays.** A check may be written with fewer processes, but
   none is dropped, and the two sleeps of `mark` stay: they guard file times
   with a resolution of one second.
6. **setup.sh behaves the same.** Only the number of processes changes,
   mainly in the label loop. Its output, exit statuses, `gh` calls and
   written files are compared with those of `main`.
7. **Progress on standard error, always on.** The lines are
   `trace.sh: [<i>/<n>] <test file> started` and
   `trace.sh: [<i>/<n>] <test file> finished in <s> s`. TRACE-4 keeps
   standard output for the scenario lines.

No decision needs an ADR: none constrains later changes or is costly to
reverse.

## Where it lands

- `docs/specs/traceability/spec.md`: TRACE-4 allows progress lines; new
  scenario TRACE-4.4.
- `scripts/README.md`: `trace.sh`'s progress lines, `SETUP_TEST_JOBS`, and
  how long a run takes on Windows.
- `docs/changes/README.md`: this folder's row in the index.
- `scripts/trace.sh` (decision 7) and `scripts/tests/trace_test.sh`.
- `scripts/setup.sh` (decision 6): its behaviour, and so the installation
  spec and `docs/installing.md`, do not change.
- `scripts/tests/setup_test.sh` (decisions 1 to 5).

## Risks

- **AC1 may still be missed.** T7 measures it; over 5 minutes, Build stops
  and brings the owner the numbers instead of dropping checks.
- **Cases may share state unseen,** giving results that vary between runs.
  Each group gets its own folder, and T9 runs the test more than once and
  with `SETUP_TEST_JOBS=1`.
- **A lost group could look like a pass.** Decision 4 and the AC3 runs guard
  against it, and T9 compares the `ok` lines with the baseline.
- **CI runners have fewer cores,** so they gain less; the number of workers
  follows the cores.
