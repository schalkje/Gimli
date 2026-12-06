# Tasks: fixture R2 for #102

Part of the [change folder for #127](design.md).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3 | Fixture files |

### T1: Write file a, after the hold

- **Stream:** A
- **Depends on:** none
- **Kind:** implement
- **Complexity:** low
- **Owns:** `docs/fixtures/wt-r2-a.md`
- **Covers:** none
- **Status:** done

First create the empty file `C:/Users/jeroe/AppData/Local/Temp/claude/s/760333545754/scratchpad/t102/ready-r2` with `touch`. Then wait until the file `C:/Users/jeroe/AppData/Local/Temp/claude/s/760333545754/scratchpad/t102/go-r2` exists, with `until [ -e C:/Users/jeroe/AppData/Local/Temp/claude/s/760333545754/scratchpad/t102/go-r2 ]; do sleep 2; done`, for at most 15 minutes. Then write `docs/fixtures/wt-r2-a.md` with the single line `Fixture T1`.

### T2: Write file b

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `docs/fixtures/wt-r2-b.md`
- **Covers:** none
- **Status:** todo

Write `docs/fixtures/wt-r2-b.md` with the single line `Fixture T2`.

### T3: Write file c

- **Stream:** A
- **Depends on:** T2
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/fixtures/wt-r2-c.md`
- **Covers:** none
- **Status:** todo

Write `docs/fixtures/wt-r2-c.md` with the single line `Fixture T3`.
