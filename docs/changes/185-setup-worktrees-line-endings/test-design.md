# Test design: Setup ignores Build's worktrees and keeps CLAUDE.md's line endings

Part of the [change folder for #185](design.md).

The cases the tests of this change must cover, written before the tests so
that whoever writes them (T4) and whoever writes the code (T3) work from the
same list. They cover INSTALL-2.6 and INSTALL-2.7 of the
[installation delta](specs/installation/delta.md). Every case is added to
[`scripts/tests/setup_test.sh`](../../../scripts/tests/setup_test.sh), which
already holds the cases of #183
([`../183-gimli-plugin/test-design.md`](../183-gimli-plugin/test-design.md));
its conventions, helpers and stubs are reused.

## Shared fixtures and conventions

### What `setup.sh` does today, and so what must change

- `put` compares with carriage returns removed (`plain`) and rewrites the whole
  file from the text it is given. It cannot keep the CR bytes of a file it
  changes, so it is not usable for `.gitignore`, whose own lines must be kept
  byte for byte. `.gitignore` needs a path that keeps the file's bytes and adds
  to the end.
- `claude_md` writes the block with LF whatever the file holds: a new block is
  appended with LF after the file's own text (a CRLF file becomes mixed), and a
  replaced block is LF between the file's own head and tail. It compares the
  block with CR removed, so today a mixed file is `unchanged`; with decision 5
  of the design it must become `updated` once.
- `write` is `printf '%s'` of the text without its `x`, so CR bytes held in a
  variable do survive. A variable cannot hold a NUL byte: no fixture contains
  one.
- The v0.1.0 file the repair is for is exactly what that `claude_md` wrote into
  a CRLF file that ended in CRLF: the file's own text in CRLF, then **one LF-only
  blank line**, then the block in LF.

### Fixtures and comparison

- Every fixture is written into a throwaway repository (`newrepo 26<letter>`,
  `newrepo 27<letter>`) with `printf` and explicit `\r`, `\n` escapes, in the
  test file as plain ASCII. No literal CR byte stands in `setup_test.sh`, and no
  `$'\r'` (dash and bash 3.2 differ). `sed 's/$/\r/'` is not used (BSD sed).
- Windows checkouts here use autocrlf: a file checked out of Gimli, such as
  `templates/CLAUDE.gimli.md`, may hold CR. Expected text taken from one is
  first passed through `tr -d '\r'`, as the existing `block` helper does, then
  given the ending the case needs. Expected bytes are built from the fixture
  strings below, never from a checked-out file as it is.
- Two small helpers are new: `crlf` (LF text on standard input, CRLF text on
  standard output: `awk '{ printf "%s\r\n", $0 }'`), and `ends_crlf <file>`:
  the file is non-empty and every LF is preceded by a CR and no other CR
  exists, tested on bytes:
  `_h=$(od -An -v -tx1 "$1" | tr '\n' ' ' | tr -s ' ')` (one space between
  bytes on GNU and BSD `od` alike), then remove every ` 0d 0a` from
  `$_h`, and succeed only if `$_h` is non-empty and holds no ` 0d` and no ` 0a`
  (the `od` output of every row starts with a space, so no pair is read at a
  byte offset of its own). A second, independent check is allowed but the byte
  comparison below is the authority.
- A result is compared with `cmp -s <expected> <got>`, where the expected file is
  written by `printf` too. "Kept byte for byte" is then implied by the whole file
  matching. A file the case says is untouched is also compared with the
  fixture, and, where the case says `(mark)`, `newer_eq` shows it is not newer
  than the mark written between the runs. `mark` costs two seconds, so only the
  cases marked `(mark)` use it; the others use `snap` and `snap_eq`.
- `.gitignore` counts: `tr -d '\r' < f | grep -cxF '.claude/worktrees/'`
  (`entry_count`), which must print `1` where a case says "once".
- Text used in the cases:
  - `ENTRY` is the line `.claude/worktrees/`; written to a new file it is the
    19 bytes `.claude/worktrees/\n`.
  - `OWN_CRLF` is `# My project\r\n\r\nOur own rules.\r\n`; `OWN` is the same
    with `\n` only (`own` of the 2.3 cases).
  - `BLOCK` is `block "$TPL"`, the LF block of the existing cases;
    `BLOCK_CRLF` is `block "$TPL" | crlf`.

### The second run

Every case that writes runs `setup.sh` a second time with the same arguments and
expects status 0, empty standard error, `exp unchanged` (every item, so
`.gitignore: unchanged` and `CLAUDE.md: unchanged` in particular), `snap_eq`
against a snapshot taken after the first run, and, in the cases marked `(mark)`,
`newer_eq` with no file. The first run of every case expects status 0 and empty
standard error unless the case says it fails.

### Items and their output

- The new item line is `.gitignore: <status>`, printed **after** `CLAUDE.md` and
  **before** `ruleset protect-main`, so a first run prints 23 lines, not 22.
- `exp` sorts both sides, so the existing cases do not check the order. One case
  does (2.6 a): `CLAUDE.md`, `.gitignore`, `ruleset protect-main` on consecutive
  lines of the unsorted `$T/out`.
- The fixtures of the CLAUDE.md cases do not contain a `.gitignore`, so their
  first run expects `.gitignore: created` through `exp created CLAUDE.md <status>`
  and `files_ok v0.1.0 claude`. The fixtures of the `.gitignore` cases do not
  contain a `CLAUDE.md`, so `CLAUDE.md` is `created` and `files_ok v0.1.0
  gitignore` checks it; `files_ok` gets that skip word (see below).

### What the spec leaves open, and what these cases settle

1. **Entry forms beyond `.claude/worktrees/`.** The scenario names three givens
   (none, without, with `.claude/worktrees/`); decision 2 of the design adds the
   forms `/.claude/worktrees/`, `.claude/worktrees` and `/.claude/worktrees`.
   They are tested as `unchanged` with the file untouched, so after such a run the
   file does **not** hold the line `.claude/worktrees/` (2.6 d); the scenario's
   "exactly once" applies to its three givens. The spec should list the other
   forms (T1).
2. **Only an exact line counts.** After CR removal the line equals one of the four
   forms. `.claude/`, `.claude/*`, `.claude/worktrees/*`, `# .claude/worktrees/`,
   `!.claude/worktrees/`, `docs/.claude/worktrees/`, a leading space and a
   trailing space are not the entry: the entry is appended (2.6 k). A trailing
   space, which git itself ignores, thus gives a redundant but harmless line.
3. **An empty `.gitignore`** (zero bytes) is `updated` to exactly `ENTRY\n`: no
   blank line is added before the entry, since there is no last line to end.
4. **A `.gitignore` with no line ending at all** (`dist/`) ends in LF: the file's
   ending is its first line's, CRLF only if that line ends in CR.
5. **Where the entry is found.** Only the top-level `.gitignore` counts: an
   entry in `.git/info/exclude`, or in a `.gitignore` of a subfolder, is not the
   entry (2.6 m), and a subfolder `.gitignore` is never written.
6. **A rewritten CRLF `CLAUDE.md` is CRLF throughout.** The design says setup
   writes "the block and the blank line it adds" in the file's ending, but the
   v0.1.0 repair needs more: the blank line before the block in a v0.1.0 file is
   LF-only and is not setup's to tell from the project's own blank line. So when
   setup writes a `CLAUDE.md` whose first line ends in CR, **every line** of the
   written file ends in CRLF, the project's own LF-only lines included (2.7 c, g).
   This is the only reading under which INSTALL-2.7's "every line of `CLAUDE.md`
   ends in CRLF" holds for the file v0.1.0 really wrote. T3 must do it, or the
   design must say otherwise.
7. **A CRLF file is `unchanged` only if its block matches in CRLF**; a block that
   differs only in line ending is `updated` (decision 5). Whether a file whose
   block matches but which holds an LF-only line elsewhere is `unchanged` or
   `updated` is not decided and not tested (see "Free choices").
8. **No line ending in the first line:** a `CLAUDE.md` with no LF at all, or an
   empty one, is LF, as for a new file.

### Free choices: the tests must not depend on them

- How the first line's ending is found (`head -n 1`, `awk`, `od`), and how a file
  is written (rewrite or append), as long as the bytes and times are as the
  cases say.
- The text after `setup.sh: .gitignore: ` or `setup.sh: CLAUDE.md: ` on standard
  error in a failure; the cases check the prefix, as the 2.3 cases do.
- The order in which `claude_md` and the `.gitignore` code run internally;
  only the printed order is fixed.
- A stray LF-only or CR line in an **LF** `CLAUDE.md` or `.gitignore`, outside what
  setup writes: kept or converted. No case has one except 2.7 k, which checks the
  block only.
- A CRLF `CLAUDE.md` with a matching block and an LF-only line elsewhere:
  `unchanged` or `updated`. No case has one.
- A symlink, a read-only file, and an unwritable `.gitignore`: not tested (the
  permission tests are unreliable across Windows and root runs).
- Whether setup writes a temporary file, as long as none is left: 2.6 a and 2.7 c
  also check that the files of the repository are the ones the 2.1 first run
  writes plus `.gitignore` (and `CLAUDE.md` where the case has one).

### How the existing cases of `setup_test.sh` change

Only the item list changes; no existing expectation of behaviour does.

| Place | Change |
|---|---|
| Header comment | Add INSTALL-2.6 and INSTALL-2.7 to "Covers" and name this file next to the 183 one. |
| `items()` | Add `echo ".gitignore: $1"` after `echo "CLAUDE.md: $1"` and before `echo "ruleset protect-main: skipped"`. Every `exp <status>`, `exp_update` and `exp "$@"` then expects the line without further edit, because `exp` replaces by item name. |
| 2.1 a, `chk '22 lines'` | 23 lines. |
| `ruleset_run`, `chk 'standard output holds only item lines'` | 23. |
| `files_ok` | Reads its skip words from `$2` only (`case " $2 "`), so several words go in one argument: `files_ok v0.1.0 "claude gitignore"`. Add a check `.gitignore is the entry`: `printf '.claude/worktrees/\n' \| cmp -s - "$REPO/.gitignore"`, and a skip word `gitignore` that omits it. The cases that keep a fixture `.gitignore` (2.6) pass the word. |
| 2.1 e, i, j, 2.3 a to j, 2.4 a to g, 2.5 b to e, 3.1, 3.2 | Nothing: the fixtures have no `.gitignore`, so `.gitignore` is `created` like the other items, `exp created ...` already says so. |
| 2.2 a, c, d, e, f, g, 3.2 `ref_change`, 3.3 | Nothing: the second run expects `.gitignore: unchanged`, and `changed_eq`/`newer_eq` confirm setup does not touch it. |
| 2.2 b (every file turned into CRLF, then `unchanged`) | Nothing in the case, but it now also checks `.gitignore` as `.claude/worktrees/\r\n` (unchanged: CR removed) and `CLAUDE.md` in CRLF with the block in CRLF (unchanged: decision 5). A failure here means the comparison with the block is wrong in one of the two directions. |
| 2.3 e (CRLF file, matching CRLF block) | Nothing: it is still `unchanged`, and it is the 2.7 b case in all but the text after the block. |
| 2.3 a to d, f to j (LF files) | Nothing: an LF file stays LF. 2.7 h and i say it again with a CR check. |
| 2.2 h (touch `CLAUDE.md`, the trial break of #183) | Nothing; it stays. |
| 2.1 f, g, h, k, l (nothing written) | Nothing: they already check that no file is written, `.gitignore` included. |

### Trial break

2.7 o. A check that is never seen to fail proves nothing, and `ends_crlf` and
`entry_count` are new. The case runs `ends_crlf` on the **v0.1.0 mixed fixture of
2.7 c, before setup runs**, and `entry_count` on a file that holds the entry
twice; both inner checks must fail (the first is not CRLF throughout, the second
prints 2). The case passes only if both fail, and on the result of 2.7 c
`ends_crlf` succeeds. If `ends_crlf` passed on the mixed fixture, the 2.7 cases
could not fail on a file with a stray LF. The existing trial break 2.2 h (a touched
file is found by its modification time) is kept.

## Cases

### INSTALL-2.6: Build's worktrees are ignored

Implemented by: T4.

`gi_case <letter> <description> <status>` is the helper to write, alike
`claude_case`: the fixture in `$T/init` (absent means no `.gitignore`), the
expected file in `$T/want`, `exp created .gitignore <status>` (the other items
`created`, `CLAUDE.md` too), `cmp -s "$T/want" "$REPO/.gitignore"`,
`files_ok v0.1.0 gitignore`, and the second run. Fixtures are `printf` strings.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | No `.gitignore`. | Status 0, standard error empty, `.gitignore: created`, 23 lines in all, every other item `created`. The `.gitignore` is the 19 bytes `.claude/worktrees/\n`, `entry_count` 1. The lines of the unsorted output at `CLAUDE.md`, `.gitignore`, `ruleset protect-main` are consecutive. `git check-ignore -q .claude/worktrees/x` in the repository exits 0. The files are those of a 2.1 run plus `.gitignore`. Nothing staged or committed. Second run: `.gitignore: unchanged`, all unchanged (mark). |
| b | normal | `.gitignore` = `node_modules/\n*.log\n`. | `.gitignore: updated`. File = `node_modules/\n*.log\n.claude/worktrees/\n`, `entry_count` 1, `git check-ignore -q .claude/worktrees/x` exits 0. Second run unchanged. |
| c | normal | `.gitignore` = `node_modules/\n.claude/worktrees/\n*.log\n` (the entry in the middle). | `.gitignore: unchanged`, file byte for byte the fixture, not newer than the mark, `entry_count` 1. |
| d | edge | One run each, in a loop with `CTX` set as the 2.1 g cases do, the file holding a line `node_modules/\n` and then one of `/.claude/worktrees/\n`, `.claude/worktrees\n`, `/.claude/worktrees\n`. | `.gitignore: unchanged` for each, file byte for byte the fixture, not newer than the mark, and `entry_count` is 0 for each: none of the three is the line `.claude/worktrees/`, and none is added. |
| e | edge | `.gitignore` = `node_modules/\n.claude/worktrees/` (the entry is the last line and has no newline). Then the same with `.claude/worktrees` as the last line. | `.gitignore: unchanged` each time and the file untouched: no newline is added, nothing written (mark). Guards against reading the file with `read`, which drops an unterminated last line. |
| f | edge | `.gitignore` = `build/\ndist/` (last line has no newline). Then `.gitignore` = `dist/` (one line, no newline). | `.gitignore: updated`. Files = `build/\ndist/\n.claude/worktrees/\n` and `dist/\n.claude/worktrees/\n`; `entry_count` 1. The fixture's text is kept byte for byte (an LF is added after the last line, not instead of it). |
| g | edge | `.gitignore` in CRLF = `node_modules/\r\n*.log\r\n`. | `.gitignore: updated`. File = `node_modules/\r\n*.log\r\n.claude/worktrees/\r\n`: the entry takes the file's CRLF; every earlier line is kept with its CR. `entry_count` 1. Second run unchanged. |
| h | edge | `.gitignore` in CRLF whose last line has no newline: `build/\r\ndist`. | `.gitignore: updated`. File = `build/\r\ndist\r\n.claude/worktrees/\r\n`: the newline added first is a CRLF. |
| i | edge | One run each, CRLF files: `node_modules/\r\n.claude/worktrees/\r\n`; `*.log\r\n/.claude/worktrees\r\n`; `a\r\n.claude/worktrees/` (last line has no ending). | `.gitignore: unchanged` each time, file untouched (the CR does not hide the entry). |
| j | edge | `.gitignore` empty (0 bytes). | `.gitignore: updated`. File = `.claude/worktrees/\n`, no blank line before it. Second run unchanged. |
| k | edge | One run each: `.gitignore` = only one of `.claude/\n`, `.claude/*\n`, `.claude/worktrees/*\n`, `# .claude/worktrees/\n`, `!.claude/worktrees/\n`, `docs/.claude/worktrees/\n`, ` .claude/worktrees/\n`, `.claude/worktrees/ \n`. | `.gitignore: updated` each time. File = the fixture + `.claude/worktrees/\n`; `entry_count` 1. These rules are not recognised (see settled point 2). |
| l | edge | `.gitignore` = `a\nb\r\n` (first line LF, last line has CRLF, and ends in a newline). Then `a\r\nb\n`. | `.gitignore: updated`. Files = `a\nb\r\n.claude/worktrees/\n` and `a\r\nb\n.claude/worktrees/\r\n`: the ending is the first line's, the earlier text is kept as it is. |
| m | edge | No `.gitignore` at the top level. `.git/info/exclude` holds `.claude/worktrees/\n` and `sub/dir/.gitignore` holds `.claude/worktrees/\n`; setup runs from `sub/dir`. | `.gitignore: created`; the top-level file is `.claude/worktrees/\n`; `sub/dir/.gitignore` and `.git/info/exclude` are byte for byte as they were. |
| n | failure | `.gitignore` is a directory (`mkdir`). | Status 1, `.gitignore: failed`, every other item `created` (the failure stops nothing), standard error holds a line starting `setup.sh: .gitignore: `, the directory is still an empty directory. `exp created .gitignore failed`. |

Rows d, e, f, i, k and l are loops of `gi_case`-like runs with `CTX` naming the
fixture, as the 2.1 g and h cases do, and one `verdict` at the end of the
loop; the letters are the case ids in `verdict INSTALL-2.6 <letter> ...`.
The refusals (usage error, bad ref, outside a repository, the Gimli repository
itself: 2.1 f to l) need no new case: they already check that nothing is written,
`.gitignore` included.

### INSTALL-2.7: CLAUDE.md keeps its line ending

Implemented by: T4.

Fixtures `OWN_CRLF` and `BLOCK_CRLF` as above. Every first run expects status 0,
standard error empty (except l), `exp created CLAUDE.md <status>` (the other
items, `.gitignore` included, `created`), `files_ok v0.1.0 claude`, and the
second run. The result is checked twice: `cmp -s` with the expected bytes, and
`ends_crlf` (or, for the LF cases, `has_no_cr`).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `CLAUDE.md` = `OWN_CRLF`, no block. | `CLAUDE.md: updated`. File = `OWN_CRLF` + `\r\n` + `BLOCK_CRLF`; `ends_crlf`. Second run: `CLAUDE.md: unchanged`, all unchanged, `snap_eq`, file not newer than the mark (mark). |
| b | normal | `CLAUDE.md` = `OWN_CRLF` + `BLOCK_CRLF` + `More own text.\r\n` (a matching CRLF block, text after it). | `CLAUDE.md: unchanged` on the first run; file byte for byte the fixture; not newer than the mark (mark). Second run the same. |
| c | normal | The file v0.1.0 wrote, byte for byte: `OWN_CRLF` + `\n` (the one LF-only blank line) + `BLOCK` in LF. Check first that the fixture is mixed: `ends_crlf` fails on it (the trial break, o). | `CLAUDE.md: updated`. File = `OWN_CRLF` + `\r\n` + `BLOCK_CRLF`, the same bytes as case a's result; `ends_crlf`. Second run: `unchanged`, `snap_eq`, not newer than the mark (mark). The files of the repository are the ones of a 2.1 run plus nothing else. |
| d | edge | v0.1.0 mixed with text after the block: `OWN_CRLF` + `\n` + `BLOCK` (LF) + `Tail.\r\n`. | `CLAUDE.md: updated`. File = `OWN_CRLF` + `\r\n` + `BLOCK_CRLF` + `Tail.\r\n`; the tail line is kept; `ends_crlf`. Second run unchanged. |
| e | edge | A stale block in CRLF, and text after it: `OWN_CRLF` + `\r\n` + `BLOCK_CRLF` with its second line replaced by `EDITED BY HAND\r\n` + `Tail.\r\n`. | `CLAUDE.md: updated`. The block is put back and the rest kept: `OWN_CRLF` + `\r\n` + `BLOCK_CRLF` + `Tail.\r\n`; `ends_crlf`. Second run unchanged. |
| f | edge | CRLF text whose last line has no ending: `# My project\r\n\r\nOur own rules.` and no block. | `CLAUDE.md: updated`. File = `OWN_CRLF` + `\r\n` + `BLOCK_CRLF`: the line is ended with CRLF, then a CRLF blank line, then the block; `ends_crlf`. |
| g | edge | First line CRLF, a later own line LF-only: `# My project\r\nOur own rules.\nMore.\r\n`, no block. | `CLAUDE.md: updated`. The first line decides CRLF, and settled point 6 applies: File = `# My project\r\nOur own rules.\r\nMore.\r\n` + `\r\n` + `BLOCK_CRLF`; `ends_crlf`. |
| h | normal | `CLAUDE.md` = `OWN` in LF, no block (the LF case: it must stay LF). | `CLAUDE.md: updated`. File = `OWN` + `\n` + `BLOCK` (the 2.3 a result); `has_no_cr` and no `0d` byte (`od`). Second run unchanged. |
| i | edge | LF file with the matching LF block in the middle: `OWN` + `BLOCK` + `More own text.\n`. | `CLAUDE.md: unchanged`, file untouched, no CR byte, not newer than the mark (mark). |
| j | edge | No `CLAUDE.md`. | `CLAUDE.md: created`, file = `BLOCK` (LF), no CR byte, as in 2.1 a. A CRLF-checked-out `templates/CLAUDE.gimli.md` does not leak a CR (use a plugin copy whose template is turned into CRLF, as 2.1 d does). |
| k | edge | The first line is LF, a later line is CRLF: `# My project\nOur own rules.\r\n`, no block. | `CLAUDE.md: updated`. The ending is LF (first line): the lines from the begin marker to the end marker, taken out with `awk` and compared with `BLOCK`, are LF-only and equal `BLOCK`. The project's own two lines are not checked (free choice). Second run: `unchanged`. |
| l | failure | CRLF file with half a block: `OWN_CRLF` + `<!-- gimli:begin -->\r\n` + `half a block\r\n`. | Status 1, `CLAUDE.md: failed`, every other item `created`, a line on standard error starting `setup.sh: CLAUDE.md: `, file byte for byte the fixture (nothing written, no CR lost or added). |
| m | edge | No block, and the file already ends with a blank line: `OWN_CRLF` + `\r\n`. | `CLAUDE.md: updated`. File = `OWN_CRLF` + `\r\n` + `\r\n` + `BLOCK_CRLF`: setup adds exactly one blank line after the file's text and removes none, as in the LF case. `ends_crlf`. |
| n | edge | Empty `CLAUDE.md` (0 bytes). | Existing 2.3 d: `CLAUDE.md: updated`, file = `BLOCK` in LF. Stays as it is. |
| o | trial break | The fixtures of c and an `.gitignore` that holds the entry twice: `.claude/worktrees/\n.claude/worktrees/\n`. | See "Trial break": `ends_crlf` on the mixed fixture fails, `entry_count` prints 2, so both inner checks fail; the case passes. On the result of c, `ends_crlf` succeeds. |
