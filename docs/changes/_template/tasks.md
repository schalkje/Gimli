# Tasks: <title>

Part of the [change folder for #<issue>](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3 | <what this stream covers> |

### T1: <title>

- **Stream:** A
- **Depends on:** none
- **Kind:** <design | spec | test-design | implement | test-unit | test-e2e | docs | review>
- **Complexity:** <low | medium | high>
- **Owns:** `<file>`, `<file>`
- **Covers:** <scenario IDs, or none>
- **Status:** todo

<What the task does, in a few sentences.>

### T2: Final review

- **Stream:** A
- **Depends on:** T1
- **Kind:** review
- **Complexity:** <low | medium | high>
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec and the design. Depends on every task
before it. Build commits the fixes of its findings with this task.

### T3: Gather the evidence

- **Stream:** A
- **Depends on:** T2
- **Kind:** test-e2e
- **Complexity:** <low | medium | high>
- **Owns:** `docs/changes/<issue>-<slug>/evidence/`
- **Covers:** <scenario IDs, or none>
- **Status:** todo

Runs what the evidence comes from, on the code with the review's fixes, and
saves the output in files that git does not ignore. Leave this task out when Build saves no evidence.
