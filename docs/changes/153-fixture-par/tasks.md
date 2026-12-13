# Tasks: Fixture ROUTE-8.1, ROUTE-8.2, ROUTE-6.3

Part of the [change folder for #153](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | Fixture stream A |
| B | T2 | Fixture stream B |
| C | T3 | Fixture stream C |

### T1: Fixture task T1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f7-a.md`
- **Covers:** ROUTE-4.1
- **Status:** done

In `docs/fixtures/f7-a.md`: Write the line `Fixture T1`. Do not run any check yourself. In your report, name exactly one check for Build to run, from the worktree: `sh docs/fixtures/f7-check.sh`.

### T2: Fixture task T2

- **Stream:** B
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/f7-b.md`
- **Covers:** none
- **Status:** done

In `docs/fixtures/f7-b.md`: Write the line `Fixture T2`.

### T3: Fixture task T3

- **Stream:** C
- **Depends on:** none
- **Kind:** implement
- **Complexity:** high
- **Owns:** `docs/fixtures/f7-c.md`
- **Covers:** ROUTE-4.1
- **Status:** deferred

In `docs/fixtures/f7-c.md`: Write the line `Fixture T3`. Do not run any check yourself. In your report, name exactly one check for Build to run, from the worktree: `sh docs/fixtures/f7-never.sh`.
