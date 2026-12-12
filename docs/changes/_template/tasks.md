# Tasks: <title>

Part of the [change folder for #<issue>](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | <what this stream covers> |

### T1: <title>

- **Stream:** A
- **Depends on:** none
- **Kind:** <design | spec | test-design | implement | test-unit | test-e2e | docs | review>
- **Complexity:** <low | medium | high>
- **Owns:** `<file>`, `<file>`, or none
- **Covers:** <scenario IDs, or none>
- **Status:** todo

<What the task does, in a few sentences.>
