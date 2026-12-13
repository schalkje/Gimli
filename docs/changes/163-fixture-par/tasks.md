# Tasks: Fixture ROUTE-6.5, ROUTE-6.3

Part of the [change folder for #163](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | Fixture stream A |
| B | T2, T4 | Fixture stream B |
| C | T3 | Fixture stream C |

### T1: Fixture task T1

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f11-a.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f11-a.md`: Write the line `Fixture T1`.

### T2: Fixture task T2

- **Stream:** B
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f11-b.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f11-b.md`: First write the line `start <time>` to your file, with the time from `date -u +%Y-%m-%dT%H:%M:%SZ`. Then wait until the file `C:/Users/jeroe/AppData/Local/Temp/claude/s/888231215728/scratchpad/fx/go-F11` exists, checking every 2 seconds, in Bash calls shorter than 2 minutes, for at most 15 minutes in total. Then append `go seen <time>` if it exists, or `go timed out <time>` if not, and then the line `Fixture T2`.

### T3: Fixture task T3

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f11-c.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f11-c.md`: First write the line `start <time>` to your file, with the time from `date -u +%Y-%m-%dT%H:%M:%SZ`. Then wait until the file `C:/Users/jeroe/AppData/Local/Temp/claude/s/888231215728/scratchpad/fx/go-F11` exists, checking every 2 seconds, in Bash calls shorter than 2 minutes, for at most 15 minutes in total. Then append `go seen <time>` if it exists, or `go timed out <time>` if not, and then the line `Fixture T3`.

### T4: Fixture task T4

- **Stream:** B
- **Depends on:** T2
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/f11-d.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f11-d.md`: Write the line `Fixture T4`.
