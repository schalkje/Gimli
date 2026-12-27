# Tasks: Read objections and records with a tested script

Part of the [change folder for #266](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T4 | The script and its tests |
| B | T2, T10 | The spec, and the fixture runs that prove it |
| C | T5, T7 | Merge and Review, and the text checks |
| D | T6 | The other five skills |
| E | T8 | Documents |
| F | T9 | Review of the whole |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/266-tested-comment-reads/test-design.md`
- **Covers:** SKILL-7.11, SKILL-7.12, SKILL-8.14, SKILL-8.15, SKILL-12.6, SKILL-14.1, SKILL-14.2, SKILL-14.3, SKILL-14.4, SKILL-14.5, SKILL-14.6, SKILL-14.7
- **Status:** done

Write the cases with exact input lines and expected output, starting from the
21 findings fixed in review rounds 2 to 4 of #226 and the seven of #265; name
each finding a rule cannot decide and why. Include the case just outside each
rule that settles an objection. List the strings the text checks look for.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.11, SKILL-7.12, SKILL-8.14, SKILL-8.15, SKILL-12.6, SKILL-14.1, SKILL-14.2, SKILL-14.3, SKILL-14.4, SKILL-14.5, SKILL-14.6, SKILL-14.7
- **Status:** done

Apply the delta. Scenarios only a run can prove get `**Verified by:** not yet`
with the fixture run that will prove them.

### T3: Write the script

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/comments.sh`, `scripts/lib.sh`
- **Covers:** SKILL-14.1, SKILL-14.2, SKILL-14.3, SKILL-14.4, SKILL-14.5, SKILL-14.6, SKILL-14.7
- **Status:** done

Write `comments.sh` as the design describes, in the style of `guard.sh`: `gh`
and POSIX shell with `awk` only, no `set -e`, every exit explicit.

### T4: Test the script

- **Stream:** A
- **Depends on:** T1, T3
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/comments_test.sh`, `scripts/tests/fixtures/comments`
- **Covers:** SKILL-14.1, SKILL-14.2, SKILL-14.3, SKILL-14.4, SKILL-14.5, SKILL-14.6, SKILL-14.7
- **Status:** todo

Test every case of `test-design.md` with a stub `gh` and recorded answers,
without network. The rules run everywhere; the field filters run where `jq` is
installed, and the file says when it left them out. The recorded answers hold
no email address or other private data. Keep the file under a minute on
Windows.

### T5: Use it in Merge and Review

- **Stream:** C
- **Depends on:** T1, T3
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/merge/SKILL.md`, `skills/review/SKILL.md`
- **Covers:** SKILL-7.11, SKILL-7.12, SKILL-8.14, SKILL-8.15, SKILL-14.6
- **Status:** done

Replace the reads by the script, keep the judgement, and remove what the
script now decides. Review answers in a thread as decision 6 says. Merge
merges nothing when the script exits with anything but 0.

### T6: Use it in the other skills

- **Stream:** D
- **Depends on:** T1, T3
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/plan/SKILL.md`, `skills/build/SKILL.md`, `skills/test/SKILL.md`, `skills/evidence/SKILL.md`, `skills/assess/SKILL.md`, `skills/_shared/preamble.md`
- **Covers:** SKILL-12.6, SKILL-14.1, SKILL-14.7
- **Status:** done

Read each record a stage acts on with `comments.sh`: the plan, Test, Build
deviations and `Stage:` notes. The preamble's section 3 says that a comment by
someone without a role never explains or steers a stage. Plan also gets the acknowledgement and the tier
floor of decisions 5 and 7.

### T7: Check the skills' text

- **Stream:** C
- **Depends on:** T1, T5, T6
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-7.11, SKILL-7.12, SKILL-8.14, SKILL-8.15, SKILL-12.6, SKILL-14.6
- **Status:** todo

Add the strings `test-design.md` lists to the text checks, with a check that no
skill looks up a record or an objection with a `gh` query of its own.

### T8: Documents

- **Stream:** E
- **Depends on:** T3
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0014-scripts-decide-skills-judge.md`, `docs/adr/README.md`, `docs/lifecycle.md`, `docs/architecture/README.md`, `scripts/README.md`, `README.md`
- **Covers:** none
- **Status:** done

Write ADR 0014 and update the documents under "Where it lands".

### T9: Review the whole

- **Stream:** F
- **Depends on:** T2, T4, T5, T6, T7, T8
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check script, skills, spec and lifecycle against each other: the same rule in
the same words, and no rule left in a skill that the script decides otherwise.
Look for a way an objection gets lost.

### T10: Fixture runs

- **Stream:** B
- **Depends on:** T1, T9
- **Kind:** test-e2e
- **Complexity:** high
- **Owns:** `docs/changes/266-tested-comment-reads/fixtures.md`, `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.11, SKILL-8.14, SKILL-12.6, SKILL-14.6
- **Status:** todo

Run Merge, Review and Plan with `claude -p` in the default permission mode on
temporary issues and pull requests against a fixture base branch, never `main`.
Record each run and what was refused, fill the Verified by lines, and remove
only the fixtures this task made.
