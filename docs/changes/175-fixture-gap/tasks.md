# Tasks: fixture

Part of the [change folder](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | Fixture |
| B | T2, T4 | Fixture |
| C | T3 | Fixture |

### T1: Fixture T1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/g1b-a.md`
- **Covers:** none
- **Status:** todo

Write the line `Fixture T1` to the file.

### T2: Fixture T2

- **Stream:** B
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/g1b-b.md`
- **Covers:** ROUTE-4.1
- **Status:** todo

Write the line `Fixture T2` to the file. Do not run any check yourself. In your report, name exactly one check for Build to run, from the worktree: `sh docs/fixtures/g1b-window.sh`.

### T3: Fixture T3

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/g1b-c.md`
- **Covers:** none
- **Status:** todo

First write the line `start <time>` to your file, with the time from `date -u +%Y-%m-%dT%H:%M:%SZ`. Then wait until the file `C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/go-G1B` exists, checking every 2 seconds, in Bash calls shorter than 2 minutes, for at most 15 minutes in total. Then append `go seen <time>` if it exists, or `go timed out <time>` if not, and then the line `Fixture T3`.

### T4: Fixture T4

- **Stream:** B
- **Depends on:** T2
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/g1b-d.md`
- **Covers:** none
- **Status:** todo

Write the line `Fixture T4` to the file.
