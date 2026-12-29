# Tasks: Leave out the systems that already passed

Part of the [change folder for #434](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4, T6 | The cases, the scripts and the workflow, the final review |
| B | T2 | The spec |
| C | T5 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/434-skip-passed-systems/test-design.md`
- **Covers:** SKILL-7.15, SKILL-8.17
- **Status:** done

Write the cases for `ci_systems_test.sh` (new), `ci_test.sh` and
`merge-check_test.sh` with their recorded answers, the interface of
`ci-systems.sh` (arguments, environment, output, exit status), and the check that
`ci.yml` calls it. Every way to leave a system out wrongly is a case.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.15, SKILL-8.17
- **Status:** done

Apply the delta. Keep both `Verified by` paragraphs.

### T3: Wait for the end of a run

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/ci.sh`, `scripts/tests/ci_test.sh`, `scripts/tests/merge-check_test.sh`, `skills/review/SKILL.md`
- **Covers:** SKILL-3.18, SKILL-7.15, SKILL-8.17
- **Status:** todo

`since-ready` says `no: run <id> of <path> on <head> has not finished` while a run
since the mark is not `completed`. Its other answers stay. `never-ran` counts the job
`systems` as the passed job of its run only as `test-design.md` says (SKILL-3.18). In
step 9 of the Review skill the wait for `since-ready` becomes 30 minutes, as it now
lasts until the run has ended.

### T4: Choose the systems

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/ci-systems.sh`, `scripts/tests/ci_systems_test.sh`, `.github/workflows/ci.yml`, `scripts/lib.sh`
- **Covers:** none
- **Status:** todo

Write the script and its test, and the job `systems` in `ci.yml` that the job
`trace` needs. The header comment of `ci.yml` says what runs when. In `lib.sh` only the
list of scripts in its header changes.

### T5: Update the documents

- **Stream:** C
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `docs/architecture/README.md`, `docs/workflow-dependencies.md`, `scripts/README.md`, `CLAUDE.md`
- **Covers:** none
- **Status:** done

As "Where it lands" in `design.md` says, with the interface of `test-design.md`, and
in `scripts/README.md` the rule of `never-ran` on the job `systems`.

### T6: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4, T5
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** SKILL-7.15, SKILL-8.17
- **Status:** todo

Read the whole diff against the issue's criteria, the delta and `design.md`. Look for
a way in which Merge's check is met while a system did not pass on the head commit.
