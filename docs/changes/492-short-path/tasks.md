# Tasks: A short path for small documentation-only changes

Part of the [change folder for #492](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T6, T12, T13 | The cases, the rule, CI, the final review and the trial |
| B | T2, T11 | The specs, the ADR and the other documents |
| C | T4, T5 | `trace.sh` |
| D | T7, T8 | The merge check |
| E | T9, T10 | The record and the skills |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/492-short-path/test-design.md`
- **Covers:** SKILL-15.1, SKILL-15.2, SKILL-15.6, SKILL-15.7, SKILL-15.9, SKILL-15.10, TRACE-6.1, TRACE-6.2, TRACE-6.3
- **Status:** done

The cases for the scenarios a script test proves, with exact output and exit status. For
`short-path.sh`: each row of the left-out table in the design, letter case, a rename into
and out of a left-out folder, a deletion, a mixed change, an empty list, an escaped name,
a link, an executable file, an unknown commit. For the merge check: no record, only a
short record, a newer and an older `## Test`, a tier on the issue alone, a failed read of
either record, and every present case unchanged. Also the cases of `record.sh short`.

### T2: Apply the spec deltas

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`, `docs/specs/traceability/spec.md`
- **Covers:** SKILL-15.1, SKILL-15.2, SKILL-15.3, SKILL-15.4, SKILL-15.5, SKILL-15.6, SKILL-15.7, SKILL-15.8, SKILL-15.9, SKILL-15.10, SKILL-15.11, TRACE-6.1, TRACE-6.2, TRACE-6.3
- **Status:** done

Apply both deltas.

### T3: Write the rule and its test

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/short-path.sh`, `scripts/tests/short_path_test.sh`
- **Covers:** SKILL-15.1, SKILL-15.2
- **Status:** done

As the design says: POSIX sh, `lib.sh`, no `set -e`, one function that judges a name, used
by all three commands. `diff` reads modes with `git diff --raw --no-renames` and
`core.quotePath=false`.

### T4: Let trace.sh run a part

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/trace.sh`, `scripts/tests/protect_tags_test.sh`, `scripts/tests/plugin_test.sh`
- **Covers:** TRACE-6.1, TRACE-6.2, TRACE-6.3
- **Status:** done

Add `--documents` and `--not-documents` and the status `not-run`. Put the line
`# trace: reads documents` in `protect_tags_test.sh` and `plugin_test.sh`.

### T5: Test the partial run

- **Stream:** C
- **Depends on:** T4
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/trace_test.sh`
- **Covers:** TRACE-6.1, TRACE-6.2, TRACE-6.3
- **Status:** done

The cases of T1, beside those that are there.

### T6: Let CI choose

- **Stream:** A
- **Depends on:** T3, T4
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.github/workflows/ci.yml`, `scripts/tests/ci_systems_test.sh`
- **Covers:** SKILL-15.9, SKILL-15.10
- **Status:** done

In the job `trace`: fetch the merge commit with its parents, ask `short-path.sh diff` in a
pull request run, and run `trace.sh --documents` on exit 0 and `trace.sh` on any other
status. After a full run on Linux, the step that removes the listed documents and runs
`trace.sh --not-documents`. Job names stay as they are, since `ci-systems.sh` and the merge
check know them. The test runs the steps' scripts in a small repository.

### T7: Add the criterion to the merge check

- **Stream:** D
- **Depends on:** T3
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/merge-check.sh`, `scripts/comments.sh`
- **Covers:** SKILL-15.6, SKILL-15.7
- **Status:** done

Read the newest `## Short path` and `## Test` records with `comments.sh`, and give the names
of the files it reads already to `short-path.sh names`. A failed read ends with status 3. Add
`## Short path` to the headings `comments.sh` knows, or it refuses to read the record.

### T8: Test the criterion

- **Stream:** D
- **Depends on:** T7
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/merge-check_test.sh`, `scripts/tests/comments_test.sh`
- **Covers:** SKILL-15.6, SKILL-15.7
- **Status:** done

The cases of T1, with the present cases kept.

### T9: Write the one record

- **Stream:** E
- **Depends on:** T1, T3
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/record.sh`, `scripts/tests/record_test.sh`
- **Covers:** SKILL-15.4
- **Status:** done

`record.sh short <issue> <pr> <folder>`: refuse unless the files qualify, take the commands
and checks as `test` does, list the changed documents from the diff, post `## Short path`,
and put the link in the sections of the body. Its test covers each refusal.

### T10: Change the skills

- **Stream:** E
- **Depends on:** T2, T7, T9
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/preamble.md`, `skills/plan/SKILL.md`, `skills/test/SKILL.md`, `skills/review/SKILL.md`, `skills/merge/SKILL.md`, `skills/retro/SKILL.md`, `scripts/tests/skills_test.sh`, `scripts/tests/fixtures/text/`
- **Covers:** SKILL-15.3, SKILL-15.4, SKILL-15.5, SKILL-15.8, SKILL-15.11
- **Status:** done

Each action stands in the step where it is taken. `/gimli:test` scores the diff before it
writes anything, and declares the writes it now makes for Evidence and Assess. `/gimli:review`
runs `short-path.sh diff` itself: the merge check cannot see a link or an executable file.

### T11: Write the documents

- **Stream:** B
- **Depends on:** T2, T6, T7, T9, T10
- **Kind:** docs
- **Complexity:** high
- **Owns:** `docs/adr/0017-one-record-on-the-short-path.md`, `docs/adr/README.md`, `docs/lifecycle.md`, `docs/architecture/README.md`, `scripts/README.md`, `README.md`, `CLAUDE.md`
- **Covers:** none
- **Status:** done

As "Where it lands" says. The lifecycle says which changes take the short path, what is
combined and what stays; the exact list of files is in `scripts/README.md` only.

### T12: Final review

- **Stream:** A
- **Depends on:** T5, T6, T8, T10, T11
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** done

Reads the whole change against the specs, the design and the architecture principles.
Looks above all for a way to get a file or a tier through that should not. Build commits
the fixes of its findings with this task.

### T13: Run the trial

- **Stream:** A
- **Depends on:** T12
- **Kind:** test-e2e
- **Complexity:** high
- **Owns:** `docs/changes/492-short-path/evidence/`, `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-15.3, SKILL-15.4, SKILL-15.11
- **Status:** done

The trial of the design, on the code with the review's fixes. Saves its links, the CI run
and its times beside those of #490 in `trial.md`, then puts them in the Verified by lines of
the three scenarios. Also adds a commit with a script to the trial's pull request at the
end, and saves the line with which the merge check refuses it.

### T14: Restate the rule for the files

- **Stream:** A
- **Depends on:** T13
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/short-path.sh`, `scripts/tests/short_path_test.sh`, `scripts/README.md`, `docs/specs/stage-skills/spec.md`, `docs/changes/492-short-path/specs/stage-skills/delta.md`, `docs/changes/492-short-path/design.md`, `docs/changes/492-short-path/test-design.md`, `docs/changes/492-short-path/evidence/trial.md`
- **Covers:** SKILL-15.1, SKILL-15.2
- **Status:** done

Review found that `REVIEW.md` and `output-styles/x.md` qualify, a gap in the fix of the
final review for `CLAUDE.local.md` and `GEMINI.md`. So the rule is restated as a whole, by
section 8 of `skills/_shared/preamble.md`. What it must do:

1. Files that instruct an agent, a tool or a person's process never qualify: those of the
   folders and names left out today, and `REVIEW.md`, `output-styles/x.md` and any other
   such file outside `docs/`, without naming each.
2. `README.md` and the documents of #490 still qualify: `docs/ai-review.md`,
   `docs/installing.md`; so do `docs/repository-settings.md` and
   `docs/workflow-dependencies.md`.
3. Names that are escaped or do not start in the top folder, links, executable files, an
   empty list and a failed read do not.
4. Both names of a renamed file and the name of a removed one count.

The new rule: a file can qualify only as `README.md` in the top folder or as an `.md` file
under the top folder `docs`, both spelled so. Within that, everything left out today stays
left out. SKILL-15.8 also says that Review asks when it starts. `trial.md` says which commit
it covers and what changed since.

### T15: Ask earlier, and write the record anew

- **Stream:** E
- **Depends on:** T13
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/review/SKILL.md`, `skills/test/SKILL.md`, `docs/lifecycle.md`, `scripts/tests/fixtures/text/SKILL-15.4.txt`, `scripts/tests/fixtures/text/SKILL-15.8.txt`
- **Covers:** SKILL-15.4, SKILL-15.8
- **Status:** done

Two findings of Review. A change that left the short path is sent back in the entry checks,
before any round, and not only at the end; and a follow-up issue that a `Short path left:`
note names is used again, not made twice. A run of Test that goes on after a stop does not
use an earlier record again: it writes a new one, so that the criteria the issue has now are
all proven.

### T16: Never lower a tier raised on the pull request

- **Stream:** A
- **Depends on:** T14, T15
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/assess/SKILL.md`, `skills/test/SKILL.md`, `docs/lifecycle.md`, `docs/risk-assessment.md`, `docs/specs/stage-skills/spec.md`, `docs/changes/492-short-path/specs/stage-skills/delta.md`, `docs/changes/492-short-path/test-design.md`, `scripts/tests/fixtures/text/SKILL-5.4.txt`, `scripts/tests/fixtures/text/SKILL-15.12.txt`
- **Covers:** SKILL-5.4, SKILL-15.12
- **Status:** done

Two findings of the second Review. A person can raise the tier on the pull request while the
short path runs, or after it; both the label step of Test and Assess on the way back then set
it to Low again. Assess takes the highest of the labels of the issue and the pull request as
the tier it never goes below. Test reads the tier of both again just before it labels, and
takes the full path when either is above Low.
