# Tasks: Setup ignores Build's worktrees and keeps CLAUDE.md's line endings

Part of the [change folder for #185](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | The spec |
| B | T2 | The test design |
| C | T3 | `setup.sh` |
| D | T4 | `setup_test.sh` |
| E | T5 | The docs and the version |
| F | T6 | Review |

### T1: Apply the installation delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/installation/spec.md`
- **Covers:** INSTALL-2.6, INSTALL-2.7
- **Status:** done

Apply `specs/installation/delta.md`: change the INSTALL-2 requirement text,
and add INSTALL-2.6 and INSTALL-2.7 after INSTALL-2.5.

### T2: Design the test cases

- **Stream:** B
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/185-setup-worktrees-line-endings/test-design.md`
- **Covers:** INSTALL-2.6, INSTALL-2.7
- **Status:** todo

Write the cases for INSTALL-2.6 and INSTALL-2.7 in `test-design.md`:
- no `.gitignore`, one without the entry, and one with each accepted form of
  the entry;
- a `.gitignore` whose last line has no newline, and one in CRLF;
- a CRLF `CLAUDE.md` without a block, one with a block, and one with a
  mixed block from v0.1.0;
- an LF `CLAUDE.md` that stays LF.

Also say how the existing cases change for the new item line, and name the
trial break.

### T3: Add the `.gitignore` item and write CLAUDE.md in its own line ending

- **Stream:** C
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/setup.sh`
- **Covers:** INSTALL-2.6, INSTALL-2.7
- **Status:** todo

Implement design decisions 2 to 5 in `scripts/setup.sh`, POSIX sh as
before, and list the new item in its header.

### T4: Test the `.gitignore` item and the line endings

- **Stream:** D
- **Depends on:** T2
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/setup_test.sh`
- **Covers:** INSTALL-2.6, INSTALL-2.7
- **Status:** todo

Add the cases of `test-design.md` to `setup_test.sh`, and add the
`.gitignore` line to the item lists the existing cases expect.

### T5: Update the docs and the version

- **Stream:** E
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `skills/setup/SKILL.md`, `docs/installing.md`, `scripts/README.md`, `.claude-plugin/plugin.json`
- **Covers:** none
- **Status:** todo

Name the `.gitignore` item where setup's items are listed, say that
`CLAUDE.md` keeps its line ending, and set `version` to `0.1.1`
(decision 6).

### T6: Review the change

- **Stream:** F
- **Depends on:** T1, T3, T4, T5
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check `setup.sh` against the delta and the design, check that `setup_test.sh`
covers every case of `test-design.md`, and run `sh scripts/tests/setup_test.sh`
and `sh scripts/tests/plugin_test.sh`.
