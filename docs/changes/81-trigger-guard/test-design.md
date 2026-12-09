# Test design: Lifecycle notes and comments must not start claude.yml by accident

Part of the [change folder for #81](design.md).

The cases the tests of a change must cover, written before the tests so that
whoever writes them, and whoever writes the code, work from the same list.
Every scenario the change's [spec deltas](../README.md#spec-deltas) add or
modify has a section; a scenario the change leaves alone does not. Test tasks
in [`tasks.md`](tasks.md) implement the cases and depend on the task that
writes this file.

Scenarios covered: STAGE-10.1, STAGE-10.2, STAGE-10.3 (T5,
`scripts/tests/notes_test.sh`, new), SKILL-10.1 (no test) and SKILL-10.2 (T7,
an addition to `scripts/tests/skills_test.sh`).

## Shared fixtures and conventions

### Writing the trigger text

"The trigger text" is the at-sign followed by the word claude
([design.md](design.md)). No file of this change, test files included, writes
it literally.

- In this document `<at>` stands for the at-sign, so `<at>claude` is the
  trigger text and `<at>claudia` is not. A test builds the text from parts:
  `_at='@'` once, then `"${_at}claude"`, `"${_at}CLAUDE"` and so on. A note
  with a line break is built the same way (`_nl` holds a newline).
- Where a fixture file or a message needs to name the trigger text in words,
  it says "the at-sign followed by claude". A safe literal spelling is the
  at-sign, a plus sign, then claude; it is not the trigger text.
- Every file a test writes is built from `printf` or a quoted heredoc plus the
  `_at` variable, never from a line that holds the trigger text.

### Both test files

- One line per case, `ok <ID>: <description>` or `FAIL <ID>: <description>`,
  the ID being the scenario the case belongs to. `scripts/trace.sh` reads
  exactly these lines ([TRACE-2](../../specs/traceability/spec.md)); a
  description is free text. A case that makes several assertions prints one
  line, `FAIL` when any assertion fails.
- A summary last (`notes_test: <n> passed, <m> failed`, and the same wording
  as the existing line of `skills_test.sh`), and exit status 1 when any case
  failed.
- No network and no real `gh`. Temporary files live in one `mktemp -d`
  directory removed by `trap ... EXIT`, as `skills_test.sh` does.
- Files are compared as whole files (`cmp`, or `grep -Fx` of a whole line),
  not by substring, and a case compares output with the exact text given in
  its Expected column. Output goes to files, not into `$(...)`, so a trailing
  newline or an empty line is not lost.

### notes_test.sh (STAGE-10)

The test runs the two scripts as `sh "$ROOT/scripts/stage.sh" ...` and
`sh "$ROOT/scripts/risk.sh" ...`, with `ROOT` found from `$0` as the other
tests do, standard input from `/dev/null`, standard output and standard error
each captured in a file.

**The logging `gh` stub.** The test writes a file named exactly `gh`, with no
extension, into `$T/bin`: first line `#!/bin/sh`, mode 755. It prepends `$T/bin`
to `PATH` for every run. On Ubuntu and macOS the shell finds it as any
command. On Windows Git Bash a file without extension that starts with `#!` is
found and run by `sh`; no `gh.exe` can win, because `$T/bin` comes first. The
stub uses only shell builtins, so it works with whatever `PATH` the case has.
It reads three environment variables, set per case:

- `STUB_LOG`: the file the stub appends to. One line per call, the arguments
  joined with single spaces, except that the argument after `--body` is
  logged as `<body>` and the argument after `--jq` as `<jq>` (bodies span
  lines; the jq program is the script's business). A call with no arguments
  logs an empty line.
- `STUB_BODY`: the file the stub overwrites with the argument after `--body`,
  exactly, with no newline added (`printf '%s'`).
- `STUB_VIEW`: what `gh issue view` prints, followed by one newline. It
  stands for what the script's own `--jq` would print: for `stage.sh`
  `<STATE> <stage labels>` (so `OPEN ` with a trailing space for an open issue
  with no stage label, `OPEN build` for one at build, `CLOSED merge` for a
  closed one at merge); for `risk.sh` the risk labels joined by spaces (empty
  for none, `low` for one at low).

Every other call (`issue comment`, `issue edit`, `issue close`, `issue
reopen`, anything else) prints nothing and exits 0. The stub never reads
standard input and never exits non-zero, so a script that fails in a case
fails by its own logic.

Before each case the test truncates `STUB_LOG` and removes `STUB_BODY`.
"Empty log" below means `[ ! -s "$STUB_LOG" ]`; "no comment" means
`STUB_BODY` does not exist.

**The stub is verified first.** Before any case runs, the test calls
`gh issue view 1` under the same `PATH` with `STUB_VIEW=probe`, and requires
standard output `probe` and the log `issue view 1`. If not, it prints
`FAIL notes_test: the gh stub is not the first gh on PATH` and exits 1 at once.
Without this, a refusal case would pass vacuously, or call a real `gh`, when
the stub is not found. The clean-note cases prove the same from the other
side: they need log lines.

**Constants.** Issue `7`. Stage target `build`, risk target `low`. Notes are
passed as one argument unless a case says otherwise.

**The refusal check** (used by every case of STAGE-10.1 and STAGE-10.2),
written once as a function that returns 0 only when all of these hold:

1. exit status 2;
2. standard output is empty;
3. standard error is exactly one line,
   `<prog>: the note contains the at-sign followed by claude, which starts the claude.yml workflow; reword it.`
   with `<prog>` the script's file name (`stage.sh` or `risk.sh`), which is
   what `basename "$0"` gives in `lib.sh`;
4. the log is empty and no comment exists;
5. standard error does not itself contain the trigger text, in any case
   (a message that echoed the note would put the text into whatever copies
   the message into a comment).

**The clean check** (STAGE-10.3) is stated by each case: the status, the
standard output, the log lines and the comment body, all exact.

**Where the code is free to choose, and the test must not depend on it.**
How the guard matches (`case`, `grep`, `tr`); the `--json` argument and the
jq program of `issue view` (only that the first logged line starts
`issue view 7 `); which of the argument checks (issue number, stage or tier
name) runs before the guard when the arguments are also invalid (every case
uses a valid issue and target); how non-ASCII text is folded.
**Where the test must not leave it open:** the message is the exact line
above; the status is 2, not 1; the guard runs before the first `gh` call, so
an issue that would have been "already at" its target, or a closed one, is
refused all the same.

### The trial break

Two, one per test file.

- **notes_test.sh:** the refusal check is applied to a clean note that
  `stage.sh` accepts (`Claude wrote this`, target `build`, as STAGE-10.3 a).
  The check must return non-zero, because that run exits 0 and logs three
  calls. The case prints `ok STAGE-10.1: trial break: the refusal check
  rejects a note that reaches gh` when the check fails as it must, and `FAIL`
  when it passes. This shows the check is able to fail; it is not a check of
  the guard.
  T5 also runs one break by hand and reports it in the Test evidence: copy
  `scripts/` to a scratch directory, delete the guard's lines from the copy
  of `lib.sh`, run the copy of `notes_test.sh`; every refusal case must print
  `FAIL`. The scratch directory is removed afterwards; the repository's
  `lib.sh` is not touched.
- **skills_test.sh:** the fixture "text in a skill file" (SKILL-10.2 c below)
  is the trial break; its description starts `trial break:`.

## Cases

### STAGE-10.1: stage.sh refuses the note

Implemented by: T5.

Every case runs `sh scripts/stage.sh 7 build "<note>"` with
`STUB_VIEW='OPEN '` (an open issue with no stage label), unless the Given says
otherwise. Expected for all of them: the refusal check, all five parts.

| Case | Kind | Given (the note) | Expected |
|---|---|---|---|
| a | normal | `ask <at>claude to look` | refused |
| b | normal | `ask <at>CLAUDE to look` | refused |
| c | edge | `ask <at>ClAuDe to look`, any case | refused |
| d | edge | ``run `<at>claude` later``, in backticks | refused |
| e | edge | `mail bob<at>claude.example`, inside a longer word | refused |
| f | edge | `<at>claudette`, the trigger text as the start of a longer word | refused |
| g | edge | `<at>claude`, the whole note | refused |
| h | edge | `<at>claude first`, at the start | refused |
| i | edge | `last <at>claude`, at the end | refused |
| j | edge | two lines: `first line`, a line break, `second <at>claude` | refused, the line break does not hide it |
| k | edge | `<at><at>claude`, two at-signs | refused |
| l | edge | words as separate arguments: `stage.sh 7 build fine "x <at>claude" ok` | refused; the guard sees the joined note |
| m | edge | `STUB_VIEW='OPEN build'` (already at build), note `ask <at>claude` | refused, exit 2, not `#7: already at build` with exit 0 |
| n | edge | `STUB_VIEW='CLOSED merge'`, target `close` then target `parent`, note `ask <at>claude` | both refused, empty log (no `issue close`, no label change) |
| o | failure | the trial break (see above) | the refusal check returns non-zero on the clean note |

### STAGE-10.2: risk.sh refuses the note

Implemented by: T5.

Every case runs `sh scripts/risk.sh 7 low "<note>"` with `STUB_VIEW=''` (no
risk label), unless the Given says otherwise. Expected for all: the refusal
check, with `<prog>` `risk.sh`.

| Case | Kind | Given (the note) | Expected |
|---|---|---|---|
| a | normal | `ask <at>claude to look` | refused |
| b | normal | `ask <at>CLAUDE to look` | refused |
| c | edge | `ask <at>ClAuDe to look` | refused |
| d | edge | ``run `<at>claude` later`` | refused |
| e | edge | `mail bob<at>claude.example` | refused |
| f | edge | `<at>claudette` | refused |
| g | edge | two lines: `first line`, a line break, `second <at>claude` | refused |
| h | edge | words as separate arguments: `risk.sh 7 low fine "x <at>claude" ok` | refused |
| i | edge | `STUB_VIEW=low` (already at low), note `ask <at>claude` | refused, exit 2, not `#7: already risk:low` with exit 0 |

The notes of STAGE-10.1 g, h, i and k are not repeated: the guard is one
function in `lib.sh` for both scripts; the cases above cover what could differ
between the callers (the status, the program name in the message, the
position of the guard before the script's own read).

### STAGE-10.3: A note without the trigger text

Implemented by: T5.

`stage.sh` cases run `sh scripts/stage.sh 7 build ...` with `STUB_VIEW='OPEN '`;
the `risk.sh` cases run `sh scripts/risk.sh 7 low ...` with `STUB_VIEW=''`. The
Expected column for a case that posts is, all exact:

- exit status 0, standard error empty;
- standard output `#7: none → build` (`#7: none → low` for `risk.sh`), the
  arrow written in the test as the same UTF-8 character the scripts print;
- the log is exactly three lines, in this order: a line starting
  `issue view 7 `, then `issue comment 7 --body <body>`, then
  `issue edit 7 --add-label stage:build` (`issue edit 7 --add-label risk:low`
  for `risk.sh`); the comment comes before the label change;
- `STUB_BODY` holds exactly the body in the Expected column: the first line
  `Stage: none → build` (`Risk: none → low`), a blank line, then the note
  with its words joined by single spaces. With no note the body is the first
  line alone.

| Case | Kind | Given (the note) | Expected body after the blank line |
|---|---|---|---|
| a | normal | `Claude and CLAUDE wrote this`, names Claude without the at-sign | the note, unchanged |
| b | normal | `thanks <at>alice for the review`, an at-sign before another word | the note, unchanged |
| c | edge | `<at>claudia says hi`, the at-sign before a word that only starts like the trigger text | the note, unchanged |
| d | edge | `write to claude<at>example.com`, the word before the at-sign | the note, unchanged |
| e | edge | `see <at> claude`, a space between at-sign and word | the note, unchanged |
| f | edge | `<at>` then a line break then `claude`, in one argument | the note, unchanged, line break included |
| g | edge | two arguments `see<at>` and `claude` | `see<at> claude` (joined by one space, which separates them) |
| h | edge | four arguments `Claude`, `wrote`, `this`, `note` | `Claude wrote this note` |
| i | edge | an explicitly empty note `""` | no body after the first line: `STUB_BODY` holds the first line alone |
| j | normal | `risk.sh 7 low "Claude assessed this"` | `Claude assessed this`, with first line `Risk: none → low` |
| k | edge | `risk.sh 7 low "<at>alice and claude@example.com"` | the note, unchanged, with first line `Risk: none → low` |

### SKILL-10.1: A stage skill writes to GitHub

Implemented by: none. The scenario describes what a model does when it writes
a comment, which no script can run. Its `Verified by` line is the one in
[the stage-skills spec](../../specs/stage-skills/spec.md), scenario
SKILL-10.1, which now reads `not yet`; Evidence replaces it with a link to the
`claude.yml` runs in the change's window. The first evidence: every run of
`claude.yml` for #81 and for PR #134 skipped at the job's `if:` (list them
with `gh run list --workflow claude.yml`). `scripts/trace.sh` reports the
scenario `not-yet` until then, `evidence` after, and neither exits non-zero.
T9 (review) lists the runs since #81 entered Plan and reports any that did
not skip. No case is written for it; do not add a placeholder `ok SKILL-10.1`
line to a test, because `trace.sh` would then report it tested.

### SKILL-10.2: The rule in one place

Implemented by: T7, in `scripts/tests/skills_test.sh`.

**The checker.** T7 adds a function `check_trigger <dir>` next to
`check_skills`, called on the real skills folder and on fixture folders. It
does not change `check_skills`, and the fixtures of SKILL-2.1, SKILL-2.2 and
SKILL-9.5 stay as they are: they have no `_shared/preamble.md`, and the new
check is not part of what they exercise. What `check_trigger` does, in order:

1. **Nothing to check.** When `<dir>` is missing, not a folder, or holds no
   file at all: one line, `FAIL SKILL-10.2: no files found in <dir>`, status 1,
   nothing else.
2. **The section.** It looks at `<dir>/_shared/preamble.md`. It prints
   `ok SKILL-10.2: _shared/preamble.md has a section headed "No accidental trigger"`
   when a line of the file, with a trailing carriage return removed, is a
   Markdown heading of any level (`#` to `######`, then a space) whose text is
   either `No accidental trigger` or a number, a dot, a space, then
   `No accidental trigger`, with nothing after it but spaces. Otherwise it
   prints `FAIL SKILL-10.2: _shared/preamble.md has no section headed "No accidental trigger"`.
   When the file does not exist: `FAIL SKILL-10.2: no _shared/preamble.md in <dir>`
   (instead of either line above). The match is case-sensitive.
3. **The text.** For every file under `<dir>` at any depth, hidden files and
   non-Markdown files included, `_shared/` included, it searches each file for
   the trigger text, ignoring case, with fixed-string matching (no pattern
   language), so a carriage return after the text does not hide it. For each
   file that has it, it prints
   `FAIL SKILL-10.2: <path> contains the at-sign followed by claude`, with
   `<path>` relative to `<dir>`, once per file however many times the text
   occurs, with spaces in the name kept. When no file has it:
   `ok SKILL-10.2: no file under <dir> contains the at-sign followed by claude`.
   The text is on one line: an at-sign at the end of one line and `claude` at
   the start of the next is not the trigger text and is not reported.
4. Status 0 when it printed no `FAIL` line, else 1.

The order of the `FAIL` lines for several files is not specified; the test
counts them and checks each as a whole line, and the code may use
`LC_ALL=C sort` to keep them stable across the CI matrix.

**Fixtures.** Each is a folder under the test's `$T`, built with `place`-style
helpers. `good` is the compliant fixture: `_shared/preamble.md` with the line
`## 6. No accidental trigger` and a line of text, and one skill `demo` with
the compliant `SKILL.md` that `skills_test.sh` already builds with `body`.
The fixtures below start from `good` and change one thing. A trigger-text
line is added with `printf '%s\n' "ask ${_at}claude to review"`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | the real folder (`SKILLS_DIR`, default `.claude/skills`) | status 0; the two `ok SKILL-10.2` lines (section; no file contains the text), printed and counted in the totals as the other real-folder lines are |
| b | normal | `good` | status 0; exactly those two `ok` lines, with `<dir>` the fixture path |
| c | failure | `good` plus a line `ask <at>claude to review` in `demo/SKILL.md`: the trial break | status 1; `FAIL SKILL-10.2: demo/SKILL.md contains the at-sign followed by claude`; the section `ok` line is still printed; no `ok ... no file` line; description starts `trial break:` |
| d | failure | `good` plus that line in `_shared/preamble.md` | status 1; `FAIL SKILL-10.2: _shared/preamble.md contains the at-sign followed by claude`; the section `ok` line is still printed |
| e | edge | `demo/SKILL.md` has `ask <at>CLAUDE`; another skill `demo2/SKILL.md` has `<at>ClAuDe` | status 1; both `FAIL` lines, one per file, nothing else with `FAIL`; case is ignored |
| f | edge | `demo/SKILL.md` has ``run `<at>claude` ``, in backticks | status 1; the `FAIL` line for `demo/SKILL.md` |
| g | edge | `demo/SKILL.md` has `bob<at>claude.example`, inside a longer word | status 1; the `FAIL` line |
| h | edge | the text in the frontmatter `description:` of `demo/SKILL.md` | status 1; the `FAIL` line |
| i | edge | the text only in `demo/notes.md`, a file that is not `SKILL.md` | status 1; `FAIL SKILL-10.2: demo/notes.md contains the at-sign followed by claude` |
| j | edge | the text in `demo/sub/deep.txt` and in the hidden `demo/.hidden` | status 1; a `FAIL` line for each of the two paths (nested and hidden files are under the folder) |
| k | edge | the text in `demo/my notes.md`, a name with a space | status 1; `FAIL SKILL-10.2: demo/my notes.md contains the at-sign followed by claude` |
| l | edge | the text in `demo/SKILL.md` three times | status 1; exactly one `FAIL` line for the file |
| m | edge | the text in a CRLF `demo/SKILL.md` (every line ends in a carriage return) | status 1; the `FAIL` line |
| n | edge | `demo/SKILL.md` writes the pattern safely: `grep -inE '<at>+claude'`, the words `the at-sign followed by claude`, `<at> claude`, `<at>claudia`, `claude<at>example.com`, and the at-sign alone at the end of a line with `claude` at the start of the next | status 0; the two `ok` lines. Each of these is text a skill can write; none starts the workflow |
| o | edge | `_shared/preamble.md` has no heading `No accidental trigger`, the phrase appears only in a prose line (`See No accidental trigger below.`) | status 1; `FAIL SKILL-10.2: _shared/preamble.md has no section headed "No accidental trigger"`; no section `ok` line |
| p | failure | `_shared/preamble.md` has the sections 1 to 5 of the current preamble and no section 6 | status 1; the same section `FAIL` line |
| q | edge | the heading is `### No accidental trigger` (another level, no number), and a second fixture in CRLF with `## 6. No accidental trigger` | status 0 for each; the section `ok` line (the number and the level are free; the words are not) |
| r | edge | headings `## 6. No Accidental Trigger` (case), `## 6. No accidental triggers` and `## 6. No accidental trigger words` | status 1 for each; the section `FAIL` line (case-sensitive, and the whole heading text) |
| s | failure | a folder with `demo/SKILL.md` and no `_shared` at all | status 1; `FAIL SKILL-10.2: no _shared/preamble.md in <dir>`; the `ok` line for the files (this fixture has none of the text) |
| t | failure | an empty folder, and a folder that does not exist | status 1; `FAIL SKILL-10.2: no files found in <dir>` for each, and no other line |
| u | edge | a `_shared/` folder with the text in a file other than the preamble (`_shared/notes.md`) | status 1; the `FAIL` line for `_shared/notes.md` (`_shared` is scanned, unlike in `check_skills`, which skips folders starting with `_`) |

Rules the fixtures above rely on:

- Case-insensitive search is the point of cases c, e and m; the match is not a
  regular expression, so the safe spelling in case n (`<at>+claude`) is not a
  hit, though a regular-expression search for `<at>+claude` is how a skill
  checks its own text (preamble section 6).
- The real folder is the evidence for the scenario; the fixtures show the
  check can fail and what it accepts.

## Ambiguities settled here, and open

Settled by this design, so the code and the tests agree:

- The refusal message is the exact line in the STAGE-10 conventions; the spec
  says only "a message saying the note contains the text".
- STAGE-10.3 names `stage.sh` only; the clean-note cases for `risk.sh` (j, k)
  are filed under STAGE-10.3 as well, since the guard is shared and STAGE-10.2
  has no clean case.
- "A section headed `No accidental trigger`" (SKILL-10.2): any heading level,
  optional number prefix, exact case, whole heading text.
- "No file under `.claude/skills`": every file at any depth, hidden and
  non-Markdown included, `_shared` included.
- "Followed by": the at-sign immediately before `c`; a space or line break
  between them is not the trigger text.

Left open and not tested: whether the guard or the check of the issue number
and the stage or tier name runs first when both fail; how non-ASCII letters
that look like the word fold in case; the exact meaning of "the change's
window" in SKILL-10.1, which T9 reads as from #81 entering Plan to the
merge.
