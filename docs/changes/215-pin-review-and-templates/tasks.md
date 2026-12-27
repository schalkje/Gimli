# Tasks: Pin the review plugin and the template links in a target repository

Part of the [change folder for #215](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2 | the cases, and setup with what it writes |
| B | T3 | the tests |
| C | T4 | the spec and the documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** low
- **Owns:** `docs/changes/215-pin-review-and-templates/test-design.md`
- **Covers:** INSTALL-2.8, INSTALL-3.2, INSTALL-3.4
- **Status:** done

Write `test-design.md` for the three scenarios, for `scripts/tests/setup_test.sh`. Say how a template's path is recognised as local, and name the exact text of the checkout step and the marketplace line the workflow must hold.

### T2: Pin the review plugin and the template links

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/setup.sh`, `templates/workflows/claude-code-review.yml`, `.github/ISSUE_TEMPLATE/work-item.yml`, `.github/PULL_REQUEST_TEMPLATE.md`
- **Covers:** INSTALL-2.8, INSTALL-3.2, INSTALL-3.4
- **Status:** done

Do decisions 1 and 3 of the design. Keep every heading, comment and field of the templates; only the way they name Gimli's files changes. Keep `setup.sh` fast on Windows as its header comment asks.

### T3: Test the pins

- **Stream:** B
- **Depends on:** T1
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/setup_test.sh`
- **Covers:** INSTALL-2.8, INSTALL-3.2, INSTALL-3.4
- **Status:** todo

Implement the cases of `test-design.md`, in the groups and helpers the file has. The rendered sources the test compares with must be made the way setup makes them.

### T4: Update the spec and the documents

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/specs/installation/spec.md`, `docs/workflow-dependencies.md`, `docs/installing.md`
- **Covers:** none
- **Status:** done

Apply the installation delta to the spec word for word. Correct the text on the review plugin of a target repository in the two other documents, decision 2 included.
