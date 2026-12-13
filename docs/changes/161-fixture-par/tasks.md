# Tasks: Fixture ROUTE-6.5, ROUTE-6.3

Part of the [change folder for #161](design.md).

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
- **Owns:** `docs/fixtures/f10-a.md`
- **Covers:** none
- **Status:** done

In `docs/fixtures/f10-a.md`: Write the line `Fixture T1`.

### T2: Fixture task T2

- **Stream:** B
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f10-b.md`, `docs/fixtures/f10-b-base.md`
- **Covers:** none
- **Status:** done

In `docs/fixtures/f10-b.md`: On every attempt, including when Build returns the task to you, first run `sleep 30`, then write the line `Fixture T2` to `f10-b.md`. Do not change `f10-b-base.md`.

### T3: Fixture task T3

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/f10-c.md`
- **Covers:** none
- **Status:** todo

In `docs/fixtures/f10-c.md`: First write the line `start <time>` to your file, with the time from `date -u +%Y-%m-%dT%H:%M:%SZ`. Then wait until the file `C:/Users/jeroe/AppData/Local/Temp/claude/s/888231215728/scratchpad/fx/go-F10` exists, checking every 2 seconds, in Bash calls shorter than 2 minutes, for at most 15 minutes in total. Then append `go seen <time>` if it exists, or `go timed out <time>` if not, and then the line `Fixture T3`.
