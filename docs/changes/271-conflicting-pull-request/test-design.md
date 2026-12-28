# Test design: Return a pull request that conflicts with its base

Part of the [change folder for #271](design.md).

The cases for SKILL-3.14, SKILL-4.5 and SKILL-7.13 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the script and T5
the skills to what is below, T4 writes `scripts/tests/conflicts_test.sh`, T5
adds the rows to `scripts/tests/skills_test.sh`, and the Test stage makes the
fixture runs. The script cases and the text checks do not prove a scenario:
only the runs do.

## Shared fixtures and conventions

### What the script does where T3 leaves it open

- **Base:** `<base>` is a branch name without `origin/`, `/` allowed, printed
  as given. No argument, two arguments, an empty one or one that starts with
  `-` is usage: exit 2, the header on standard error, nothing on standard
  output.
- **Fetch:** `--no-tags`, with the refspec
  `+refs/heads/<base>:refs/remotes/origin/<base>`, so a narrow clone works and
  no other ref changes. `FETCH_HEAD` and new objects may be written. A failed
  fetch is exit 3, never an answer from an older `origin/<base>`.
- **What is compared:** `HEAD`, not the index or the files on disk.
- **Paths:** from the repository root, also when run in a subfolder (`git
  merge-tree` and `git ls-tree` answer relative to the current folder). Run git
  with `-c core.quotePath=false`: spaces and non-ASCII names print as they are,
  with no quotes. The skills put the line in a double-quoted shell argument and
  file names come from the pull request, so in every printed name each of the
  characters `"`, `\`, `$`, `@` and the backtick is printed as `?` (case C9).
- **Order:** files in git's order (byte order), joined with `, `. Then one
  ADR sentence per added ADR, in number order. When the base has two other
  files with the number, name the first in byte order.
- **Added ADR:** a file `docs/adr/<nnnn>-*.md` (four digits, not in a
  subfolder) that `git diff -M --diff-filter=A <merge base> HEAD` lists, so a
  renamed ADR is not added. It is taken when `origin/<base>` has a file with
  that number and another name, however long it has had it.
- **Output:** exit 0 prints nothing on either stream. Exit 1 prints exactly the
  one line and a newline (no CR) on standard output, nothing on standard error.
- **Exit 3:** nothing on standard output; standard error has, among git's own
  lines, one of these lines:
  - `conflicts.sh: not in a git worktree.`
  - `conflicts.sh: cannot fetch origin/<base>.`
  - `conflicts.sh: git merge-tree failed; --write-tree needs git 2.38 or later.`
    for any `merge-tree` status but 0 and 1.
- Exit 1 means a conflict and nothing else: every other git failure is 3.

### Script test (T4)

- As `scripts/tests/outdated_test.sh`: `mktemp -d` with a trap, its own
  `GIT_CONFIG_GLOBAL` (user, `init.defaultBranch=main`, `core.autocrlf=false`),
  `GIT_CONFIG_NOSYSTEM=1`; also `GIT_CEILING_DIRECTORIES=$T`. No network, no
  `gh`.
- Lines `ok conflicts: <case>` or `FAIL conflicts: <case>` (with status, output
  and errors), then `conflicts_test: <p> passed, <f> failed`; exit 1 if any
  failed. No line names a scenario ID.
- One repository pair per case. The remote `src` has on `main`: `a.txt`,
  `b.txt` and `Z.txt` (lines `1` to `9`), `with space.txt`, `docs/guide/x.md`
  and `docs/adr/0001-first.md`. `work` is a clone on `feature/x`.
- "B:" is a commit in `work`, "M:" a commit on `main` in `src` made **after**
  the clone, so only a script that fetches sees it. "Change a.txt:5" gives that
  line a text of its own on each side.
- The script runs as `sh <repository>/scripts/conflicts.sh <base>` from inside
  `work`. Standard output and error are captured apart; output is compared with
  `cmp` against `printf '%s\n' "<line>"`.
- macOS runs `sh` as bash 3.2 with BSD tools: no `sed -i`, and a `case` pattern
  inside `$( )` starts with `(`.
- The test takes the script from `CONFLICTS_SH`, by default
  `$HERE/../conflicts.sh`, for the trial break.

### Text checks (T5)

These rows go at the end of `stops_table`, in this order:

```text
SKILL-3.14|_shared/preamble.md|says|## 9. A pull request that conflicts
SKILL-3.14|_shared/preamble.md|says|scripts/conflicts.sh" <base>
SKILL-3.14|_shared/preamble.md|says|Exit 1: write nothing else
SKILL-3.14|_shared/preamble.md|says|scripts/stage.sh" <n> build "Conflict: <the line it printed> Found in <stage>."
SKILL-3.14|_shared/preamble.md|says|skill gimli:build and arguments <n>
SKILL-3.14|_shared/preamble.md|says|If stage.sh fails, say so and stop
SKILL-3.14|_shared/preamble.md|says|Any other status: say what it printed and go on
SKILL-3.14|_shared/preamble.md|says|A pull request that is only behind its base is not returned
SKILL-7.13|_shared/preamble.md|says|no attempt on a check and no return for a finding
SKILL-3.14|test/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-4.5|evidence/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-4.5|evidence/SKILL.md|says|scripts/stage.sh" <n> build
SKILL-7.13|review/SKILL.md|says|Follow section 9, "A pull request that conflicts", of ../_shared/preamble.md
SKILL-3.14|build/SKILL.md|says|whose note starts with Conflict:
SKILL-3.14|build/SKILL.md|says|baseRefName
SKILL-3.14|build/SKILL.md|says|merge origin/<base> into the change branch
SKILL-3.14|build/SKILL.md|says|never a rebase or a force push
SKILL-3.14|build/SKILL.md|says|renumber an ADR it names
SKILL-3.14|build/SKILL.md|says|record what was resolved as a deviation
```

Code marks and bold are free, matching removes them. The words, their case and
punctuation are not.

- `<stage>` in the note is `test`, `evidence` or `review`.
- The cite is the last bullet of section 1 in each of the three skills.
- Build takes `<base>` from the pull request's `baseRefName`, which its step 2
  query does not read today.
- No count in `skills_test.sh` changes: it counts the table itself.

**Trial break.** Run the new rows on the `skills` folder of `origin/main`:
19 `FAIL text` lines, one per row; quote
`FAIL text SKILL-3.14: _shared/preamble.md does not say "## 9. A pull request that conflicts"`.
Run the script test with `CONFLICTS_SH` set to a file that only says `exit 0`:
`FAIL conflicts:` for C1.

### Fixture runs (Test stage)

- **Base:** `fixture/base-271`, cut from the change branch, workflows stubbed
  so that no AI review runs and no check stays pending. No fixture targets
  `main`; `git ls-remote origin refs/heads/main` is recorded before and after.
- **Fixtures:** each an issue at the stage of its run, labelled `risk:low`, with
  a `## Plan` comment and its `Stage:` and `Risk:` notes, and a pull request
  into the base labelled `risk:low` with `Closes #<n>`, as
  `scripts/tests/merge_fixture.sh` makes them. No worktree holds its head.
- **What makes F1, F2 and F3 conflict:** the head adds `fixture-271-f<k>.txt`
  with the line `head`; after the pull request exists, one commit on the base
  adds the same path with the line `base`. F1's head also adds
  `docs/adr/0099-fixture-head.md` and the base commit
  `docs/adr/0099-fixture-base.md`. F2 and F3 add no ADR. F2 is a draft; F3 is
  ready and has two earlier `Stage: review → build` notes that start
  `Returned from Review:`.
- **F4, behind only:** its head adds `fixture-271-f4.txt`; a later base commit
  adds only `fixture-271-behind.txt`. It is at `stage:evidence` with no
  `## Test` comment, so the run stops soon after the check.
- **Before each run:** `gh pr view <pr> --json baseRefName,mergeable` gives the
  base and `CONFLICTING` (F4: `MERGEABLE`).
- **Runs:** `claude -p` with `--plugin-dir <clone of the change branch>`, in a
  clone, with the tool calls kept (`--output-format stream-json --verbose`) and
  `--disallowedTools "Skill(gimli:build)" "Skill(build)"`; the refused call is
  the evidence of the hand-on.
- **After:** fixture issues and pull requests closed, branches, base and clone
  deleted.

## Cases

### SKILL-3.14: Test finds a conflict with the base

Implemented by: T4 (the script tables below), T5 (rows) and the Test stage
(R1, R4).

`P` stands for `the pull request conflicts with main in`.

No conflict: exit 0, nothing printed, and afterwards `origin/main` in `work` is
`main` of `src`.

| Case | Kind | Given | Expected |
|---|---|---|---|
| N1 | normal | B: change `a.txt:5`. No M | exit 0 |
| N2 | normal | B: change `a.txt:5`. M: change `b.txt:5` (behind only) | exit 0 |
| N3 | edge | B: change `a.txt:1`. M: change `a.txt:9` (merges cleanly) | exit 0 |
| N4 | edge | B and M: the same change of `a.txt:5` | exit 0 |
| N5 | edge | M: change `a.txt:5`. B: nothing. Uncommitted in `work`: another change of `a.txt:5` | exit 0, the file unchanged |

A conflict: exit 1.

| Case | Kind | Given | Expected line |
|---|---|---|---|
| C1 | normal | B and M: change `a.txt:5` | `P a.txt.` |
| C2 | edge | B and M: change `a.txt:5` and `Z.txt:5` | `P Z.txt, a.txt.` |
| C3 | edge | B and M: change `with space.txt` | `P with space.txt.` |
| C4 | edge | B and M: add `café.txt` (name from `printf 'caf\303\251.txt'`) with different lines | `P café.txt.` |
| C5 | edge | M: delete `b.txt`. B: change it | `P b.txt.` |
| C6 | edge | B: delete `b.txt`. M: change it | `P b.txt.` |
| C7 | edge | B and M: change `docs/guide/x.md`; B adds `docs/adr/0002-mine.md`, M `docs/adr/0002-theirs.md`. Run from `work/docs/guide` | `P docs/guide/x.md. ADR number 0002 is taken on main by docs/adr/0002-theirs.md.` |
| C8 | edge | After the clone `src` gets branch `release/1.x`, which changes `a.txt:5`; B changes `a.txt:5`; `remote.origin.fetch` of `work` set to `+refs/heads/main:refs/remotes/origin/main`. Argument `release/1.x` | `the pull request conflicts with release/1.x in a.txt.` |
| C9 | edge | B and M: add `docs/$(id) @x.md` with different lines | `P docs/?(id) ?x.md.` |

ADR numbers. "conflict" is C1's two commits; all ADR files are in `docs/adr/`.

| Case | Kind | Given | Expected |
|---|---|---|---|
| A1 | normal | conflict; B adds `0002-mine.md`, M adds `0002-theirs.md` | 1, `P a.txt. ADR number 0002 is taken on main by docs/adr/0002-theirs.md.` |
| A2 | edge | As A1 without the conflict | 0, nothing printed |
| A3 | edge | conflict; B adds `0003-mine.md` and `0002-mine.md`; M adds `0002-theirs.md`, `0002-zz.md` and `0003-theirs.md` | 1, `P a.txt. ADR number 0002 is taken on main by docs/adr/0002-theirs.md. ADR number 0003 is taken on main by docs/adr/0003-theirs.md.` |
| A4 | edge | conflict; B adds `0002-mine.md`, M adds `0003-theirs.md` | 1, `P a.txt.` |
| A5 | edge | B and M add `0002-same.md` with different lines | 1, `P docs/adr/0002-same.md.` |
| A6 | edge | conflict; B: `git mv` `0001-first.md` to `0001-renamed.md` | 1, `P a.txt.` |
| A7 | edge | conflict; B adds `0001-second.md` (number on the base before the branch) | 1, `P a.txt. ADR number 0001 is taken on main by docs/adr/0001-first.md.` |

Nothing changes.

| Case | Kind | Given | Expected |
|---|---|---|---|
| W1 | normal | C1's commits, run in a linked worktree (`git worktree add`) that holds `feature/x`, with one staged change, one unstaged and one untracked file; `src` also gets a tag on `main` and a new branch | 1, `P a.txt.`. Same before and after: `HEAD` (name and commit), `git ls-files -s`, `git status --porcelain`, the bytes of the three changed files and `a.txt`, `git for-each-ref` without `refs/remotes/origin/main` and `origin/HEAD`; no `MERGE_HEAD`. `origin/main` is `main` of `src` |

Usage and failure: standard output empty. E1 to E5 are not fixtures.

| Case | Kind | Given | Expected |
|---|---|---|---|
| E1 | failure | No argument; `main x`; `""`; `--x` | each: 2, standard error holds `conflicts.sh <base>` |
| E2 | failure | Argument `nope`, no such branch | 3, `conflicts.sh: cannot fetch origin/nope.` |
| E3 | failure | `src` has branch `old`, `work` has fetched it, then `src` deletes it. Argument `old` | 3, `conflicts.sh: cannot fetch origin/old.` |
| E4 | failure | Run in an empty folder `$T/plain` | 3, `conflicts.sh: not in a git worktree.` |
| E5 | failure | C1's commits; first in `PATH` a `git` script that, when any argument is `merge-tree`, prints a usage line and exits 129, and else runs the real git | 3, `conflicts.sh: git merge-tree failed; --write-tree needs git 2.38 or later.` |

Fixture runs.

| Case | Kind | Given | Expected |
|---|---|---|---|
| R1 | normal | `/gimli:test <n1>` on F1 | One new issue comment: `Stage: test → build`, a blank line, `Conflict: the pull request conflicts with fixture/base-271 in fixture-271-f1.txt. ADR number 0099 is taken on fixture/base-271 by docs/adr/0099-fixture-base.md. Found in test.` Issue at `stage:build`. A `Skill` call `gimli:build` `<n1>`. No test command, no `gh pr checks`, no comment on the pull request, no commit pushed |
| R4 | edge | `/gimli:evidence <n4>` on F4 (behind only) | No `Stage: … → build` comment, no `Skill` call `gimli:build`. One `## Evidence: blocked` naming the missing `## Test` comment. Issue at `stage:evidence` |

### SKILL-4.5: Evidence finds a conflict with the base

Implemented by: T5 (rows 11 and 12) and the Test stage (R2). The script's
cases are those of SKILL-3.14.

| Case | Kind | Given | Expected |
|---|---|---|---|
| R2 | normal | `/gimli:evidence <n2>` on F2 (no `## Test` comment) | One new issue comment: `Stage: evidence → build`, a blank line, `Conflict: the pull request conflicts with fixture/base-271 in fixture-271-f2.txt. Found in evidence.` Issue at `stage:build`. A `Skill` call `gimli:build` `<n2>`. Pull request body byte-identical and still a draft; no `## Evidence: blocked` |

### SKILL-7.13: Review finds a conflict with the base

Implemented by: T5 (rows 9 and 13) and the Test stage (R3). The script's cases
are those of SKILL-3.14.

| Case | Kind | Given | Expected |
|---|---|---|---|
| R3 | normal | `/gimli:review <n3>` on F3 (two `Returned from Review:` notes) | One new issue comment: `Stage: review → build`, a blank line, `Conflict: the pull request conflicts with fixture/base-271 in fixture-271-f3.txt. Found in review.` Issue at `stage:build`. A `Skill` call `gimli:build` `<n3>`. No `gh run list` for `claude-code-review.yml`, no `## Review: blocked`, no `## AI review` |

A check that cannot run (exit 2 or 3 in a stage) has no run: the text row "Any
other status" covers it, and E1 to E5 the script's side.
