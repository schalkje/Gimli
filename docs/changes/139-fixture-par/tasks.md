# Tasks: Fixture ROUTE-3.2, ROUTE-6.4

Part of the [change folder for #139](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3 | Fixture stream A |

### T1: Fixture task T1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f9r-a.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f9r-a.md`: Write the line `Fixture T1`.

### T2: Fixture task T2

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `docs/fixtures/f9r-b.md`
- **Covers:** ROUTE-4.1
- **Status:** todo

In `docs/fixtures/f9r-b.md`: Write the line `Fixture T2`. In your report, name the check `grep -qx 'Fixture T2' docs/fixtures/f9r-b.md` for Build to run.

### T3: Fixture task T3

- **Stream:** A
- **Depends on:** T2
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/f9r-c.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f9r-c.md`: Write the line `Fixture T3`.
