# Tasks: Check Merge's criteria with one tested script

Part of the [change folder for #376](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4, T7 | The cases, the script, its test and the final review |
| B | T2 | The spec |
| C | T5 | The Merge skill and its text checks |
| D | T6 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/376-merge-check/test-design.md`
- **Covers:** SKILL-8.18, SKILL-8.19
- **Status:** done

The cases of `scripts/tests/merge-check_test.sh`: everything met at each tier; each
criterion unmet alone, with its exact line; several unmet at once; each read failing
and each answer incomplete; labels on the issue and on the pull request that
differ, an unknown one and none; an ADR added, renamed, copied, edited, free and
taken; and how the skill's text checks change. Exact output and exit status for each.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-8.18, SKILL-8.19
- **Status:** done

Apply the delta.

### T3: Write the script

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/merge-check.sh`
- **Covers:** SKILL-8.18, SKILL-8.19
- **Status:** done

As the design says. Follow `scripts/ci.sh` and `scripts/comments.sh`: POSIX sh,
`lib.sh`, `gh` with its own `--jq` only, paged reads with a proof that they ended,
no `set -e`, and the traps in `scripts/README.md`.

### T4: Test the script

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/merge-check_test.sh`
- **Covers:** SKILL-8.18, SKILL-8.19
- **Status:** done

Every case of `test-design.md` with a `gh` stub, as `ci_test.sh` does.

### T5: Let Merge use it

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/merge/SKILL.md`, `skills/review/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-8.18, SKILL-8.19
- **Status:** done

Steps 1 to 3 run the script and act on its lines; step 7 runs it again before the
merge. What it blocks on, and each line it posts, does not change. Update the rows.

### T6: Update the documents

- **Stream:** D
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `scripts/README.md`, `docs/architecture/README.md`, `CLAUDE.md`, `scripts/lib.sh`
- **Covers:** none
- **Status:** done

What "Where it lands" says for each, and the list of users in the header of
`scripts/lib.sh`.

### T7: Final review

- **Stream:** A
- **Depends on:** T2, T4, T5, T6
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** done

Reads the whole change against the spec, the design and ADR 0014, and compares the
script with steps 1 to 3 of the Merge skill on `main`: nothing that blocked there
passes now.
