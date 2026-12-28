# Tasks: Say what Merge does when GitHub has no machine for a CI job

Part of the [change folder for #375](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4, T7 | The cases, the scripts, their tests and the final review |
| B | T2 | The spec |
| C | T5 | The skills and their text checks |
| D | T6 | The documents and the ADR |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/375-check-never-ran/test-design.md`
- **Covers:** SKILL-3.13, SKILL-3.18, SKILL-7.16, SKILL-8.20, SKILL-8.21
- **Status:** done

The cases of `ci.sh never-ran` and of the CI criterion of `merge-check.sh`, with the
`gh` answers, the exact output and the exit status; and the rows of
`skills_test.sh`.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-3.13, SKILL-3.18, SKILL-7.16, SKILL-8.20, SKILL-8.21
- **Status:** done

Apply the delta. Keep the evidence of SKILL-3.13 that still holds.

### T3: Change the scripts

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/ci.sh`, `scripts/merge-check.sh`
- **Covers:** SKILL-3.18, SKILL-8.20, SKILL-8.21
- **Status:** done

Add `never-ran` to `ci.sh`, on the reads `rerun` already does. `merge-check.sh` asks
it when a check is cancelled: a yes meets the CI criterion, with one detail line per
check that never ran.

### T4: Test the scripts

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/ci_test.sh`, `scripts/tests/merge-check_test.sh`
- **Covers:** SKILL-3.18, SKILL-8.20, SKILL-8.21
- **Status:** todo

Every case of `test-design.md`.

### T5: Let the skills use it

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `skills/evidence/SKILL.md`, `skills/assess/SKILL.md`, `skills/review/SKILL.md`, `skills/merge/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-3.13, SKILL-3.18, SKILL-7.16, SKILL-8.20, SKILL-8.21
- **Status:** done

Section 11 of the preamble gets the rule; the skills point to it. `skills/review/SKILL.md`
stays under 500 lines. The report of `skills/assess/SKILL.md` says "if every check
is green": add "or never ran".

### T6: Update the documents

- **Stream:** D
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0016-a-check-that-never-ran.md`, `docs/adr/README.md`, `docs/lifecycle.md`, `docs/architecture/README.md`, `docs/repository-settings.md`, `scripts/README.md`
- **Covers:** none
- **Status:** done

What "Where it lands" says for each.

### T7: Final review

- **Stream:** A
- **Depends on:** T2, T4, T5, T6
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec, the design and ADR 0014: no failed,
pending or never re-run check passes, and the stages read the script the same way.
