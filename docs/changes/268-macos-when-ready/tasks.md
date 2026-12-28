# Tasks: Run macOS CI only when it is needed

Part of the [change folder for #268](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4, T8 | The cases, the script, its test and the final review |
| B | T2 | The spec |
| C | T5 | The workflow |
| D | T6 | The skills and their text checks |
| E | T7 | The documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/268-macos-when-ready/test-design.md`
- **Covers:** SKILL-3.13, SKILL-3.17, SKILL-7.15, SKILL-8.17
- **Status:** done

Write the cases of `scripts/tests/ci_test.sh` with the `gh` answers each needs and
the exact output and exit status, for both commands: never a draft, ready once,
ready twice, a run before and after ready, a run of another commit, no workflow
that listens, a comment that only names the event, a failed read of each kind, a
job that never started, one that ran a step, a failed check beside it, and a
second attempt. Write the text checks as exact rows for `stops_table`, and what
this change's own pull request must show for AC1 to AC3.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-3.13, SKILL-3.17, SKILL-7.15, SKILL-8.17
- **Status:** done

Apply the delta. Keep the evidence of SKILL-3.13.

### T3: Write the script

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/ci.sh`
- **Covers:** SKILL-3.13, SKILL-3.17, SKILL-7.15, SKILL-8.17
- **Status:** done

`ci.sh since-ready <pr>`: exit 0, yes or not applicable, with a line that says
which; exit 1, no; exit 2, usage; exit 3, a failed read. `ci.sh rerun <pr>`: exit
0, a run was re-run, one line per job; exit 1, nothing may be re-run, with the
reason; exit 2 and 3 as above. Follow `scripts/comments.sh` for reading with `gh`:
paged, `--jq` only, and a read that fails is never an empty answer.

### T4: Test the script

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/ci_test.sh`
- **Covers:** SKILL-3.13, SKILL-3.17, SKILL-7.15, SKILL-8.17
- **Status:** todo

Every case of `test-design.md` with a `gh` stub, as `comments_test.sh` does.

### T5: Change the workflow

- **Stream:** C
- **Depends on:** none
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `.github/workflows/ci.yml`
- **Covers:** none
- **Status:** done

Add the types `opened`, `synchronize`, `reopened` and `ready_for_review` to the
`pull_request` event. Leave macOS out of the matrix when the event is a pull
request that is a draft, by an expression in `matrix.os`. The check names stay
`trace (<system>)`. Say it in the header comment.

### T6: Let the skills use it

- **Stream:** D
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/preamble.md`, `skills/test/SKILL.md`, `skills/review/SKILL.md`, `skills/merge/SKILL.md`, `scripts/tests/skills_test.sh`
- **Covers:** SKILL-3.13, SKILL-3.17, SKILL-7.15, SKILL-8.17
- **Status:** done

Replace the re-run steps of Test step 4 by `ci.sh rerun`, and let Review step 9
use it by the same words, from one place in the preamble. Review waits, in the
background, until `since-ready` says yes before it reads the checks. Merge step 2
adds to CI: `- CI: no run on <sha> since the pull request was marked ready`, and
treats exit 3 as a failed read. Add the rows of `test-design.md`.

### T7: Update the documents

- **Stream:** E
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `scripts/README.md`, `docs/architecture/README.md`, `docs/workflow-dependencies.md`
- **Covers:** none
- **Status:** todo

What "Where it lands" says for each.

### T8: Final review

- **Stream:** A
- **Depends on:** T2, T4, T5, T6, T7
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec, the design and ADR 0014: that no answer of
`ci.sh` lets a head commit without a run since ready through, and that Test, Review
and Merge read its exit statuses the same way.
