# Test design: A short path for small documentation-only changes

Part of the [change folder for #492](design.md).

The cases for the scenarios a script test proves, and the output that code and tests
share. Test tasks in [`tasks.md`](tasks.md) implement them. The other scenarios of
SKILL-15 are proved by the trial and have a `Verified by` line in the
[delta](specs/stage-skills/delta.md). So does SKILL-5.4, which no run has proved yet.

## Shared fixtures and conventions

- **Lines that prove a scenario** start `ok <ID>: <case>, ...`. SKILL-15.1, 15.2, 15.6,
  15.7, 15.9 and 15.10 have no `Verified by` line, so without such a line `trace.sh`
  calls them uncovered. `merge-check_test.sh` and `ci_systems_test.sh` print `ok text <ID>:`
  today: keep that for their present cases, and leave `text` out for SKILL-15.
- **The marker** `# trace: reads documents` counts as a whole line. A test that writes it
  into a fixture must never have it as a whole line of its own source, so not in a
  here-document: use `printf '%s\n' '# trace: reads documents'`.
- **Output** is compared whole: standard output, status, and standard error or its last
  line where the table says so. No output has a carriage return.
- **Order of checks:** each refusal case has one fault. When there are two, the code is
  free to choose which it names, unless a table says otherwise.
- **Speed:** one repository per test file, built once. Commits come from one
  `git fast-import` stream or from plumbing, without a checkout; read-only cases share it.
  Groups of cases run side by side, as in `record_test.sh`.
- **Git in a test** uses its own `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_NOSYSTEM=1`.
- **Trial break:** SKILL-15.1 D7 compared with the output of D1 must fail. T8 and T5 keep
  the trial breaks they have.

## Interface of short-path.sh

| Command | Standard output | Exit |
|---|---|---|
| `diff <base> <head>` | One line, `short:` or `full:` | 0 or 1 |
| `names` | The same | 0 or 1 |
| `list` | The tracked files that qualify, one per line, in git's order; nothing when there is none | 0 |
| Anything else, or a wrong number of arguments | Nothing; the header comment on standard error | 2 |
| A failed read | Nothing; the reason on standard error | 3 |

- `short: <n> documents`: `n` is the number of names judged, also for 1. A renamed file
  counts twice, in every command.
- `full: <file>: <why>`: the first file in the order given; for `diff` that is git's order,
  by path. With `full:` or `short:`, standard error is empty.
- Two lines have no file: `full: no file changed` (no name at all) and
  `full: a line without a name` (an empty line).
- `diff` compares the trees of the two commits. It resolves both arguments to a commit
  first and gives git only the SHAs. `list` reads the index, for the whole repository
  also from a subfolder, with paths from the top folder. `names` needs no repository.
- `names` drops one carriage return at the end of a line. The last line needs no line end.

`<why>`, the first that applies:

| Order | `<why>` | When |
|---|---|---|
| 1 | `an escaped name` | The name holds a `"`, a `\` or a control character. It is printed as given, with each control character as `?` |
| 1a | `not a name from the top folder` | It starts with `/` or a drive letter, or holds `//`. git and `gh` give no such name |
| 2 | `not an .md file` | It does not end in `.md`, in lower case |
| 3 | `under <folder>/` | `<folder>` is the shortest left-out folder above it, from the top of the repository, spelled as in the name: `under docs/agents/` |
| 4 | `left out by name` | `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `SKILL.md`, a file whose name starts with a dot, or one of the four documents |
| 5 | `not README.md or under docs/` | It is not `README.md` in the top folder and its name does not start with `docs/`, both spelled so |
| 6 | `a link`, `an executable file`, `not a regular file` | A mode before or after the change is 120000, 100755, or anything else but 100644. `diff` and `list` only |

- The four `docs/<name>/` folders and the four documents of row 4 count from the top of the
  repository only. The other folder names and the instruction files, such as `CLAUDE.md`, count at
  any depth.
- Letter case is ignored in rows 3 and 4 and not in rows 2 and 5.
- The rules run in `awk`, with an exit status that a failing or silent `awk` does not give.

Last line of standard error at exit 3:

| Fault | Line |
|---|---|
| No `lib.sh` | `short-path.sh: lib.sh not found next to the script` |
| `diff` or `list` outside a repository | `short-path.sh: not in a git repository` |
| An argument that is no commit | `short-path.sh: could not read the commit '<argument>'` |
| `git diff` fails | `short-path.sh: could not read the diff` |
| `git ls-files` fails | `short-path.sh: could not read the tracked files` |
| `awk` fails | `short-path.sh: the rules did not run` |

## Interface of the other scripts

**trace.sh.** The header keeps the line `trace.sh [<specs> <tests>]`, which
`trace_test.sh` looks for, and gets one line for each option.

- The option is the first argument, followed by no folders or by both. Anything else is
  the usage error of TRACE-5.2.
- A test file is marked when one of its lines, less a carriage return at the end, is exactly
  the marker.
- `[<i>/<n>]` on standard error counts only the test files of this run.
- Only `uncovered` becomes `not-run`, also for a scenario that no test checks. `evidence`
  and `not-yet` stay. A full run never prints `not-run`.
- Two test files of today get the marker: `protect_tags_test.sh`, and `plugin_test.sh`, which
  looks for the documents the skills cite and for short skill names in `README.md` and
  `docs/`. SKILL-15.10 cannot find a test of the second sort: it passes when the documents
  are gone.

**comments.sh.** `HEADINGS` gets `## Short path`. Without it `newest` refuses that heading
with status 2, and `objections` lists the record as a person's comment. SKILL-15.6 r proves
the first; the list of headings in `comments_test.sh` (SKILL-14.4 a) proves the second.

**merge-check.sh.** The criterion `Short path` comes last, after `Mergeable` with its
detail line and before `complete`.

- Right after the read of the `## AI review` record: `comments.sh newest <pr> "## Short path"`,
  and only when there is one, `comments.sh newest <pr> "## Test"`.
- A `## Test` record is newer when its `created` is later. The same second is not newer. When
  a record was edited does not count.
- `short-path.sh names` is asked only when there is a `## Short path` record and no newer
  `## Test`. It gets per file the name and, for `renamed` only, then the previous name. The
  previous name of a copy does not count, since `diff` does not see it either.
- GitHub's list of files has no modes, so the merge check cannot see a link or an executable
  file. Only `diff` does, in CI, in `record.sh short` and in the skills.
- Not met prints one or both, in this order:
  - `- Short path: <file>: <why>`, or `- Short path: no file changed`: the `full:` line after
    `full: `
  - `- Short path: the tier is risk:<tier>, not risk:low`; without a label
    `- Short path: the tier is none, not risk:low`
- A failed read is handled as for the other scripts it asks: status 3 ends the check with
  that script's own message last; another status prints
  `merge-check.sh: short-path.sh names ended with status <n>`; an answer that is not one
  line `short: ...` at 0 or `full: ...` at 1 prints
  `merge-check.sh: unexpected answer from short-path.sh names`. The same for
  `comments.sh newest`.

**ci.yml**, job `trace`. The checkout gets `fetch-depth: 2`, which brings the merge commit
and its parents. `persist-credentials: false` stays. Two steps, whose scripts hold no
`${{ }}`:

| Step | Keys | Script |
|---|---|---|
| `Run the tests and the traceability check` | `id: trace`, `env: EVENT: ${{ github.event_name }}` | When `EVENT` is `pull_request`, `HEAD^2` is a commit, and `short-path.sh diff HEAD^1 HEAD` exits 0: write `part=documents` to `$GITHUB_OUTPUT` and run `sh scripts/trace.sh --documents`. Otherwise write `part=all` and run `sh scripts/trace.sh` |
| `Run the tests that read no documents without them` | `if: runner.os == 'Linux' && steps.trace.outputs.part == 'all'` | Put the output of `short-path.sh list` in a variable; fail when the command fails or gives nothing; remove each file; run `sh scripts/trace.sh --not-documents` |

The check for `HEAD^2` keeps a commit that is no merge from being judged by its last commit
alone. The list is not piped straight into the loop, where its status would be lost.

## Cases

### SKILL-15.1: Which files qualify

Implemented by: T3, in `scripts/tests/short_path_test.sh`.

`names`, without a repository. N1 is one call; each name of N2 to N6, N9 and N10 is a
call of its own, exit 1.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| N1 | normal | `README.md`, `docs/skills.md`, `docs/a.b/c.d.md`, `docs/installing.md`, `docs/ai-review.md`, `docs/repository-settings.md`, `docs/workflow-dependencies.md`, `docs/a b.md`, `docs/caf<c3 a9>.md` (UTF-8), `docs/specs.md`, `docs/specs-old/a.md`, `docs/myskills/a.md`, `docs/my-claude.md`, `docs/sub/README.md`, `docs/sub/lifecycle.md`, `docs/sub/docs/specs/a.md` | `short: 16 documents`, 0 |
| N2 | failure | `<d>/x.md` and `a/<d>/b/x.md`, `<d>` each of `skills`, `agents`, `commands`, `prompts`, `templates`, `vendor`, `test`, `tests`, `fixtures`, `.github` | `full: <d>/x.md: under <d>/`; `full: a/<d>/b/x.md: under a/<d>/` |
| N3 | failure | `docs/<d>/x.md`, `<d>` each of `specs`, `adr`, `changes`, `architecture`; `docs/specs/fixtures/x.md` | `full: docs/<d>/x.md: under docs/<d>/`; the last `under docs/specs/` |
| N4 | failure | `CLAUDE.md`, `a/CLAUDE.md`, `CLAUDE.local.md`, `a/CLAUDE.local.md`, `AGENTS.md`, `a/AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `a/GEMINI.md`, `SKILL.md`, `a/SKILL.md`, `docs/.x.md`, `docs/lifecycle.md`, `docs/risk-assessment.md`, `docs/documentation-model.md`, `docs/releasing.md` | `full: <name>: left out by name` |
| N5 | edge | Letter case: `Skills/x.md`, `DOCS/Adr/x.md`, `a/claude.md`, `Docs/Lifecycle.md` | `under Skills/`, `under DOCS/Adr/`, `left out by name`, `left out by name` |
| N6 | failure | `scripts/x.sh`, `docs/a.MD`, `docs/a.md.txt`, `docs/amd`, `skills/x.sh` | `full: <name>: not an .md file` |
| N7 | edge | `README.md`, `scripts/x.sh`, `skills/x.md` | `full: scripts/x.sh: not an .md file`, 1 |
| N8 | edge | `README.md` and `docs/a.md`, with CRLF, the last without a line end | `short: 2 documents`, 0 |
| N9 | edge | `docs//specs/a.md`, `/docs/specs/a.md`, `C:/x/docs/specs/a.md` | `full: <name>: not a name from the top folder` |
| N10 | failure | `REVIEW.md`, `output-styles/x.md`, `CHANGELOG.md`, `packages/x/README.md`, `scripts/README.md`, `scripts/sub/README.md`, `lifecycle.md`, `skills.md`, `a.b/c.d.md`, `sub/docs/a.md`, `sub/docs/specs/a.md`, `sub/docs/lifecycle.md`, `docs.md`, `docs-old/a.md`, `readme.md`, `Docs/a.md` | `full: <name>: not README.md or under docs/` |

`diff`, with one repository. The commit `base` has, with mode 100644 unless noted:
`README.md`, `docs/a.md`, `docs/b.md`, `docs/link.md` (120000), `docs/run.md` (100755),
`scripts/x.sh`, `skills/a.md`, `CHANGELOG.md`. Each case is a commit on `base`. The git
configuration has `core.quotePath=true` and `diff.renames=copies`, which must not matter.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| D1 | normal | `docs/a.md` edited | `short: 1 documents`, 0 |
| D2 | normal | `README.md` edited, `docs/new.md` added, `docs/b.md` deleted | `short: 3 documents`, 0 |
| D3 | edge | `docs/a.md` renamed to `docs/c.md` | `short: 2 documents`, 0 |
| D4 | failure | Into a left-out folder: `docs/a.md` renamed to `docs/specs/a.md` | `full: docs/specs/a.md: under docs/specs/`, 1 |
| D5 | failure | Out of one: `skills/a.md` renamed to `docs/s.md` | `full: skills/a.md: under skills/`, 1 |
| D6 | failure | `scripts/x.sh` deleted | `full: scripts/x.sh: not an .md file`, 1 |
| D7 | failure | Mixed: `docs/a.md` and `scripts/x.sh` edited, `src/y.c` added | `full: scripts/x.sh: not an .md file`, 1 |
| D8 | edge | `docs/caf<c3 a9>.md` added | `short: 1 documents`, 0 |
| D9 | failure | From elsewhere: `CHANGELOG.md` renamed to `docs/c.md` | `full: CHANGELOG.md: not README.md or under docs/`, 1 |
| D10 | failure | `CHANGELOG.md` deleted | As D9 |
| L1 | normal | `list`, with `base` in the index | `README.md`, `docs/a.md`, `docs/b.md`, 0 |
| L2 | edge | `list` from the folder `docs` | As L1 |
| L3 | edge | `list` with an empty index | Nothing, 0 |

### SKILL-15.2: In doubt the full path

Implemented by: T3. The same repository.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | edge | `names` without input; `diff base base` | `full: no file changed`, 1 |
| b | edge | `names` with one empty line; with `README.md` and then an empty line | `full: a line without a name`, 1 |
| c | failure | `names`: `"docs/a\tb.md"` with the quotes and the backslash, as git writes it; `docs/a\\b.md`, as `gh` writes it; `docs/a"b.md` | `full: <name as given>: an escaped name`, 1 |
| d | failure | `names`: `docs/a<TAB>b.md` | `full: docs/a?b.md: an escaped name`, 1 |
| e | failure | `diff`: `docs/a"b.md` added | `full: "docs/a\"b.md": an escaped name`, 1 |
| f | failure | `diff`: a link `docs/l.md` added; `docs/link.md` made a regular file | `full: docs/l.md: a link`; `full: docs/link.md: a link`; 1 |
| g | failure | `diff`: `docs/a.md` gets mode 100755 only; `docs/run.md` deleted | `full: docs/a.md: an executable file`; `full: docs/run.md: an executable file`; 1 |
| h | failure | `diff`: a submodule `docs/sub.md` (160000) added | `full: docs/sub.md: not a regular file`, 1 |
| i | failure | `diff` with an unknown commit (40 times `0`) as base, then as head; with an empty base; with `--stat` as base | 3, nothing, `could not read the commit '<argument>'` |
| j | failure | `diff HEAD HEAD` and `list` outside a repository (`GIT_CEILING_DIRECTORIES`) | 3, nothing, `not in a git repository` |
| k | failure | An `awk` first on `PATH` that exits 1, and one that exits 0 and prints nothing; `names` with `README.md` | 3, nothing, `the rules did not run` |
| l | failure | No argument; `other`; `diff base`; `diff base base x`; `names x`; `list x` | 2, nothing, the whole header comment |
| m | failure | A copy of the script without `lib.sh` | 3, nothing, the line above |

### SKILL-15.6: The change no longer qualifies

Implemented by: T8, in `scripts/tests/merge-check_test.sh`.

- **Present cases** keep their fixtures. `expected()` gets the line `met: Short path` before
  `complete`, and `R1` gets the call `newest-short 7` after `newest 7`. Nothing else in them
  changes.
- **Stub of `comments.sh`:** `## Short path` logs `newest-short 7` and answers from
  `newest-short_7`, `## Test` logs `newest-test 7` and answers from `newest-test_7`. Without
  that file in the case's folder it prints nothing and exits 1.
- **The real `short-path.sh`** is copied to the folders `fake` and `real`. Only case q uses a
  stub of it, in a folder of its own.
- **Base of the cases here:** a `## Short path` record created at 11:00, no `## Test`, both
  tiers low, `README.md` modified. `X` is a second file, `scripts/x.sh`, modified. At a tier
  above low the AI review has its whole-diff round, so only the line under test differs.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The base | `met: Short path`, 0; calls with `newest-short 7`, `newest-test 7` after `newest 7` |
| b | edge | No record, `X`, `risk:medium` on both | `met: Short path`, 0; no call `newest-test 7` |
| c | failure | `X` | `- Short path: scripts/x.sh: not an .md file`, 1 |
| d | failure | `docs/a.md` renamed from `skills/a.md` | `- Short path: skills/a.md: under skills/`, 1 |
| e | failure | `docs/specs/a.md` renamed from `skills/a.md` | `- Short path: docs/specs/a.md: under docs/specs/`, 1 |
| f | failure | `scripts/x.sh` removed | As c |
| g | edge | `docs/a.md` copied from `skills/a.md` | `met: Short path`, 0 |
| h | failure | `risk:medium` on both | `- Short path: the tier is risk:medium, not risk:low`, 1 |
| i | failure | `risk:low` on the pull request, `risk:high` on the issue | `- Short path: the tier is risk:high, not risk:low`, 1 |
| j | failure | No risk label on either | The Risk line of today and `- Short path: the tier is none, not risk:low`, 1 |
| k | failure | `X` and `risk:medium` on both | The line of c, then that of h, 1 |
| l | edge | `X`, and a `## Test` of 10:00; then one of 11:00 | As c, both times |
| m | edge | A row `docs/a\\b.md`; no file at all, with `changedFiles` 0 | `- Short path: docs/a\\b.md: an escaped name`; `- Short path: no file changed`; 1 |
| n | edge | A script whose name holds the at-sign followed by claude | The line of c with that name, the at-sign as `?`, 1 |
| o | failure | `newest-short` exits 3 with a message; the same for `newest-test` | 3, nothing, that message; calls end with that one |
| p | failure | `newest-short` exits 2; prints nothing at 0; gives `created` null. The same three for `newest-test` | 3, nothing; `merge-check.sh: comments.sh newest ended with status 2`; `merge-check.sh: unexpected answer from comments.sh newest` twice |
| q | failure | `short-path.sh` exits 3 with a message; exits 2; prints `full: x` at 0; prints nothing at 1 | 3, nothing; its message; `merge-check.sh: short-path.sh names ended with status 2`; `merge-check.sh: unexpected answer from short-path.sh names` twice |
| r | failure | The real scripts, as R1, with a `## Short path` comment and `X` | As c |

### SKILL-15.7: The full path was done after all

Implemented by: T8. The base of SKILL-15.6 with a `## Test` record of 11:00:01.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `X` and `risk:high` on both | `met: Short path`, 0 |
| b | edge | Nothing else changed | `met: Short path`, 0 |
| c | edge | `X`; the `## Short path` record edited after the `## Test` was created | `met: Short path`, 0 |

### SKILL-15.9: CI runs the tests that read documents

Implemented by: T6, in `scripts/tests/ci_systems_test.sh`.

The test takes the `run: |` block of a step out of `ci.yml` by the step's name, fails when it
finds none, and runs it as Actions does, `bash --noprofile --norc -eo pipefail <file>`, in the
top folder of the fixture. `TRACE_RUNNING` must be unset there, or `trace.sh` refuses, and
`GITHUB_OUTPUT` is a file of the test.

One repository, copied per group: the real `short-path.sh`, `trace.sh` and `lib.sh` in
`scripts/`; `README.md`; `docs/a.md`; `docs/b c.md`; `docs/specs/x/spec.md` with X-1.1 and
X-1.2; and two tests that each note their name in a file outside the repository:
`doc_test.sh`, marked, needs `docs/a.md` and proves X-1.1; `other_test.sh`, unmarked, proves
X-1.2. `HEAD` is a merge commit of a base and a pull request that edits `docs/a.md`, unless
noted.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `EVENT=pull_request` | Only `doc_test.sh` ran; output has `X-1.1 tested doc_test.sh` and `X-1.2 not-run -`; `part=documents`; 0 |
| b | normal | The pull request also edits `scripts/x.sh` | Both ran, `part=all`, 0 |
| c | edge | `EVENT=push` | As b |
| d | edge | The base has a later commit to `scripts/x.sh`, which the merge holds | As a |
| e | failure | `HEAD` is a commit on top of a script change, no merge | As b |
| f | failure | The parents are missing (`.git/shallow` names `HEAD`) | As b |
| g | failure | `short-path.sh` exits 3 | As b |
| h | failure | As a, and `doc_test.sh` exits 1 | Not 0, and `other_test.sh` did not run |
| i | normal | The text of `ci.yml` | One `fetch-depth: 2`; one line with `runner.os`, the `if` of the second step; `name: trace (${{ matrix.os }})`; `id: trace`; `EVENT: ${{ github.event_name }}` twice |

### SKILL-15.10: A test that reads documents unmarked

Implemented by: T6. The second step, in the same fixture. Files are restored between cases.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | `other_test.sh` needs `docs/a.md` | 1, and standard error has `trace.sh: other_test.sh exited 1` |
| b | normal | The fixture as it is | 0; only `other_test.sh` ran; `README.md`, `docs/a.md` and `docs/b c.md` are gone; `docs/specs/x/spec.md` is there |
| c | failure | `short-path.sh` exits 3; it prints nothing at 0 | Not 0, no test ran, `docs/a.md` is there |
| d | normal | The text of `ci.yml` | `if: runner.os == 'Linux' && steps.trace.outputs.part == 'all'` |

### SKILL-15.4: One record, the part of `record.sh short`

Implemented by: T9, in `scripts/tests/record_test.sh`. The scenario has a `Verified by` line,
so these lines stay `ok record: short: ...`.

**The folder** has `commands`, `criteria.md`, and optionally `notes.md` and `scenarios`, as
for `test`; `limitations.md` and `deviations.md`, as for `body`; and `risk.md`, one line with
the reason for the score. `summary.md`, `evidence.md`, `documentation.md` and
`test-output.md` are not read, and nothing is written in the folder.

**The record.** The part from `**Commands**` to the scenario lines is what `test` writes.

```text
## Short path

Tested head: <sha>

**Commands** ... **CI checks** ... scenario lines

**Acceptance criteria**

<criteria.md, then notes.md after an empty line>

**Documents changed**

- `docs/a.md`: changed
- `docs/b.md`: removed

**Known limitations**

<limitations.md>

**Deviations from plan**

<deviations.md>

**Risk:** risk:low. <risk.md>
```

- The files are those of the diff between the merge base with `origin/<base>` and `HEAD`,
  without renames: `added`, `changed` or `removed`. `short-path.sh diff` judges the same two
  commits.
- Everything is checked first, also that each section can be read. Then the comment is
  posted, then the body is written with `pr-section.sh`, in this order:
  `## Acceptance criteria and evidence`, `## Documentation`, `## Test output`,
  `## Known limitations`, `## Deviations from plan`, `## Risk assessment`.
- Each section becomes `See the [Short path record](<url>).` The last has
  `**Tier:** risk:low` and an empty line before it. `## Summary` and `## Linked issue` stay.
- **Standard output:** the URL of the comment, then the line of `pr-section.sh` per section.
- **For `test` too:** a `not-run` line of the log counts only for an ID that no log gives
  another status, since a full run on Linux also logs a partial one.

**The fixture:** `docs/a.md` and `docs/b.md` join the base commit, and `risk.md` joins
`start`. The group makes one commit on the base that edits the first and deletes the second.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The fixture | 0; standard output is the URL and six lines `#7: '<heading>' replaced`; writes are one `comment`, then six `edit` |
| b | normal | The comment of a | Every heading, the head, a line per command, check and criterion, both documents, and the risk line as above |
| c | normal | The body of a | The six sections as above; `<!-- What. -->` and `Closes #5` unchanged |
| d | edge | `notes.md` and `scenarios` | In the comment, as for `test` |
| e | edge | For `test`: the log has `CAP-1.2 tested a_test.sh` and `CAP-1.2 not-run -`; then only the second | Only the first line; then `CAP-1.2 not-run -` |

Refusals: nothing written, no standard output, and the text in the last line of standard
error. At status 1 it ends with `; nothing written`.

| Case | Given (fixture) | Status | Text |
|---|---|---|---|
| f | The commit also adds `scripts/x.sh` | 1 | `the change does not qualify: scripts/x.sh: not an .md file` |
| g | `HEAD` is the base | 1 | `the change does not qualify: no file changed` |
| h | No `origin/main` | 3 | `could not compare with origin/main` |
| i | `commands`, `criteria.md`, `limitations.md`, `deviations.md` or `risk.md` missing | 1 | `the file <name> is missing` |
| j | `risk.md` with two lines of text | 1 | `the file risk.md is not one line` |
| k | `limitations.md` with an open code fence; the same for `deviations.md` | 1 | `the file <name> has a code fence that is not closed` |
| l | The at-sign followed by claude in `risk.md` | 1 | `the file risk.md contains the at-sign` |
| m | No line for AC2 | 1 | `criteria.md has no line for AC2` |
| n | A command that is not listed | 1 | `differ on: make x` |
| o | A text that the log does not have | 1 | `nothing shows that sh scripts/trace.sh ran` |
| p | A check that failed | 1 | `trace (windows-latest) is fail` |
| q | The head moves during the run | 1 | `the head of #7 is 0000` |
| r | A body without `## Risk assessment` | 1 | `cannot read the section '## Risk assessment'` |

Two more: `short-path.sh` that exits 3 gives 3 and `could not judge the files of the change`,
from a copy of the scripts with a stub of it. `short 5 7` without a folder is a usage error,
2. The other shared refusals need no `short` run: `test` and `body` prove them in the same
code.

### SKILL-5.4 and SKILL-15.12: A raised tier stays

Implemented by: T16, as text checks in `scripts/tests/fixtures/text/SKILL-5.4.txt` and
`SKILL-15.12.txt`, which `skills_test.sh` reads. They show that the skill states the rule,
not that a run follows it, so both scenarios are `not yet` in the delta. The cases for the
first real run, with the tiers of the issue and the pull request:

| Scenario | Kind | Given | Expected |
|---|---|---|---|
| SKILL-5.4 a | failure | low and high; the diff scores Low | `risk:high` stays on the pull request, with `Proposal for the owner: risk:low` |
| SKILL-5.4 b | edge | low and medium, set by an earlier Assess; the diff now scores Low | `risk:medium` stays, with the proposal |
| SKILL-5.4 c | edge | low and none at the start; high on the pull request before the label step | `risk:high` stays, with the proposal |
| SKILL-15.12 a | failure | low and none at the start; medium on the pull request after the record | No label, `gh pr ready` or short path stage move; a `## Test` comment, then Evidence |
| SKILL-15.12 b | failure | The same, with medium on the issue | As a |
| SKILL-15.12 c | normal | low and none, or low and low, both times | The short path goes on |

### TRACE-6.1: Only the tests that read documents

Implemented by: T5, in `scripts/tests/trace_test.sh`.

Fixture `F`: CAP-1.1, CAP-1.2, CAP-1.3 with `not yet: r`, CAP-1.4 with `[run](U1)`, and
CAP-1.5. `a_test.sh`, marked, proves CAP-1.1. `b_test.sh`, unmarked, proves CAP-1.2 and
CAP-1.4. Nothing checks CAP-1.5. Each leaves a file `$0.ran`. All cases give both folders
unless noted.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `--documents` on `F` | 0; `CAP-1.1 tested a_test.sh`, `CAP-1.2 not-run -`, `CAP-1.3 not-yet r`, `CAP-1.4 evidence [run](U1)`, `CAP-1.5 not-run -`; standard error only the two lines of `[1/1] a_test.sh`; `b_test.sh` did not run |
| b | normal | `F` without an option | 1; `CAP-1.2 tested b_test.sh`, `CAP-1.4 tested b_test.sh`, `CAP-1.5 uncovered -`; no `not-run` |
| c | edge | Both files prove CAP-1.1, and only `b_test.sh` is marked | 0, `CAP-1.1 tested b_test.sh` |
| d | edge | No marked file | 0, `CAP-1.1 not-run -`, empty standard error |
| e | edge | The marker with CRLF; as the last line without a line end | Both files run |
| f | edge | The marker with a space before it, with ` too` after it, inside an `echo`, in capitals | None runs |
| g | edge | `--documents` without folders, from the repository of TRACE-5.7 a, whose test is unmarked | 0, `X-1.1 not-run -`, the test did not run |
| h | failure | `--documents` without folders and with `TRACE_RUNNING=1` | 2, nothing, `trace.sh: already running the tests; a test must pass folders` |
| i | failure | `--documents S`; `--documents S T x`; `--documents --not-documents`; `--other S T`; `S T --documents` | 2, nothing, the usage text; no test ran |

### TRACE-6.2: Only the other tests

Implemented by: T5.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `--not-documents` on `F` | 0; `CAP-1.1 not-run -`, `CAP-1.2 tested b_test.sh`, `CAP-1.3 not-yet r`, `CAP-1.4 tested b_test.sh`, `CAP-1.5 not-run -`; standard error only the two lines of `[1/1] b_test.sh`; `a_test.sh` did not run |
| b | edge | The four files of TRACE-6.1 f | All four run |

### TRACE-6.3: A failure in a partial run

Implemented by: T5.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | The marked file prints `FAIL CAP-1.1: x` and exits 1; `--documents` | 1, `CAP-1.1 failing a_test.sh`, `trace.sh: a_test.sh exited 1` on standard error |
| b | failure | The unmarked file exits 1; `--not-documents` | 1, `trace.sh: b_test.sh exited 1` on standard error |
| c | edge | The file of b; `--documents` | 0, it did not run |
| d | failure | `F` with the heading `#### Scenario CAP-1.6 S`; each option | 1, `not a scenario heading` on standard error |
| e | failure | `F` with CAP-1.1 twice; `--documents` | 1, `duplicate scenario ID CAP-1.1` on standard error |
