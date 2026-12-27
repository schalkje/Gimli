# Tasks: Return a pull request that conflicts with its base

Part of the [change folder for #271](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4 | The cases, the script and its test |
| B | T2 | The spec |
| C | T5 | The skills and their text checks |
| D | T6 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/271-conflicting-pull-request/test-design.md`
- **Covers:** SKILL-3.14, SKILL-4.5, SKILL-7.13
- **Status:** todo

Write the cases of `scripts/tests/conflicts_test.sh`, with the repository each
needs, the exact output and the exit status: no conflict, only behind, a
conflict in one and in two files, a path with a space, a file deleted on one
side, an ADR number taken with and without a conflict, a base that does not
exist, a git without `--write-tree`, and that the worktree, the index and `HEAD`
stay as they were. The interface is in T3. Write the text checks as exact rows
for `stops_table` in `scripts/tests/skills_test.sh`, for the preamble and the
four skills, and the fixture runs of the Test stage.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-3.14, SKILL-4.5, SKILL-7.13
- **Status:** done

Apply the delta to the stage skills spec.

### T3: Write the script

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/conflicts.sh`
- **Covers:** SKILL-3.14, SKILL-4.5, SKILL-7.13
- **Status:** todo

`conflicts.sh <base>`, run in the change's worktree, following
`scripts/outdated.sh` for its git calls and `scripts/comments.sh` for its header
and usage. It fetches `origin/<base>`, runs
`git merge-tree --write-tree --name-only --no-messages HEAD origin/<base>`, and
changes no file, index entry or ref but `origin/<base>`. Exit 0: no conflict,
nothing printed. Exit 1: a conflict; it prints one line on standard output,
`the pull request conflicts with <base> in <file>, <file>.`, followed on the same
line, for each ADR the branch adds whose number the base has with another file
name, by ` ADR number <nnnn> is taken on <base> by <path>.` An ADR is a file
`docs/adr/<nnnn>-*.md` added since the merge base. Exit 2: usage. Exit 3: git
failed, the fetch failed, or git has no `--write-tree`; the reason is on standard
error.

### T4: Test the script

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/conflicts_test.sh`
- **Covers:** none
- **Status:** todo

Every case of `test-design.md`, in small repositories in a temporary directory,
following `scripts/tests/outdated_test.sh`. The lines name no scenario ID, since
the scenarios are about the skills.

### T5: Let the skills use it

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `skills/evidence/SKILL.md`, `skills/review/SKILL.md`, `skills/build/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-3.14, SKILL-4.5, SKILL-7.13
- **Status:** todo

Add section 9, "A pull request that conflicts", to the preamble: run
`"${CLAUDE_PLUGIN_ROOT}/scripts/conflicts.sh" <base>` in the worktree. Exit 0: go
on. Exit 1: write nothing else, run
`"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build "Conflict: <the line it printed> Found in <stage>."`,
and, if it posted the transition, hand on to `gimli:build` with `<n>`. Any other
status: say what it printed and go on, because Merge checks again. Say why the
note starts with `Conflict:`: it is no attempt on a check and no return for a
finding, so neither bound counts it. A pull request that is only behind its base
is not returned. Test, Evidence and Review cite the section in one bullet at the
end of their entry checks, and name the stage move in their declared writes when
it is not there yet. In Build, step 2, on a re-entry whose note starts with
`Conflict:`: merge `origin/<base>` into the change branch in the worktree with
`git merge`, never a rebase or a force push, resolve the files it names, renumber
an ADR it names as `docs/adr/README.md` says, and record what was resolved as a
deviation. Add the rows of `test-design.md` to `stops_table`.

### T6: Update the documents

- **Stream:** D
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `scripts/README.md`, `docs/architecture/README.md`
- **Covers:** none
- **Status:** todo

In the lifecycle, the entry of Test, Evidence and Review: a pull request that
conflicts with its base goes back to Build first, with the files in the note. In
`scripts/README.md` a section `conflicts.sh`, placed after `guard.sh`, with its
exit statuses, and the test in the section "Tests". In the architecture, the row
on the scripts.
