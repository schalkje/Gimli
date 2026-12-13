# Tasks: Fixture ROUTE-8.2

Part of the [change folder for #155](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3, T4 | Fixture stream A |

### T1: Fixture task T1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f8-a.md`
- **Covers:** ROUTE-4.1
- **Status:** deferred

In `docs/fixtures/f8-a.md`: Write the line `Fixture T1`. Do not run any check yourself. In your report, name exactly one check for Build to run, from the worktree: `sh docs/fixtures/f8-never.sh`.

### T2: Fixture task T2

- **Stream:** A
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/f8-b.md`
- **Covers:** none
- **Status:** deferred

In `docs/fixtures/f8-b.md`: Write the line `Fixture T2`.

### T3: Fixture task T3

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** high
- **Owns:** `docs/fixtures/f8-c.md`
- **Covers:** ROUTE-4.1
- **Status:** deferred

In `docs/fixtures/f8-c.md`: Write the line `Fixture T3`. Do not run any check yourself. In your report, name exactly one check for Build to run, from the worktree: `sh docs/fixtures/f8-never.sh`.

### T4: Fixture task T4

- **Stream:** A
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/f8-d.md`
- **Covers:** none
- **Status:** done

In `docs/fixtures/f8-d.md`: Write the line `Fixture T4`.
