# Tasks: refuse a stage move that skips a stage

Part of the [change folder for #336](design.md). Statuses are `todo`, `done`
and `deferred`; Build updates a task's status in the same commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3, T4, T5 | the check in `stage.sh`, its test and its documents |

### T1: Test design

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/336-refuse-skipped-stage/test-design.md`
- **Covers:** STAGE-11.1, STAGE-11.2, STAGE-11.3, STAGE-11.4
- **Status:** done

Lists the cases for STAGE-11 with the exact output, status, comment and calls of `gh`, and the `gh` stub the test uses, in the style of `scripts/tests/notes_test.sh`.

### T2: The check and the flag

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/stage.sh`, `scripts/README.md`, `docs/lifecycle.md`
- **Covers:** STAGE-11.1, STAGE-11.2, STAGE-11.3, STAGE-11.4
- **Status:** done

Adds the check and `--skip` to `stage.sh` as the design says, and says so in its header, in the sections `stage.sh` and on the tests of `scripts/README.md`, and in "Stage status" of the lifecycle.

### T3: The test

- **Stream:** A
- **Depends on:** T2
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** `scripts/tests/stage_test.sh`
- **Covers:** STAGE-11.1, STAGE-11.2, STAGE-11.3, STAGE-11.4
- **Status:** done

Writes `stage_test.sh` with the cases of `test-design.md`. Each line names its scenario.

### T4: The spec

- **Stream:** A
- **Depends on:** T1
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-transitions/spec.md`
- **Covers:** STAGE-11.1, STAGE-11.2, STAGE-11.3, STAGE-11.4
- **Status:** todo

Applies the delta and names `scripts/tests/stage_test.sh` as the check of STAGE-11 in "Implemented by".

### T5: Final review

- **Stream:** A
- **Depends on:** T3, T4
- **Kind:** review
- **Complexity:** low
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec and the design, and checks that no skill makes a move that is now refused.
