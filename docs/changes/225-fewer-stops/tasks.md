# Tasks: Stop only for decisions that are the owner's

Part of the [change folder for #225](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

No file of this change may contain the at-sign followed by the word claude.

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2 | Apply the spec deltas; Test design |
| B | T3 | Grilling method, Refine and Plan |
| C | T4 | Build and the preamble |
| D | T5 | Merge |
| E | T6 | Test and Review |
| F | T7 | Skill tests |
| G | T8 | ADR, lifecycle and the other documents |
| H | T9 | Fixture runs |
| I | T10 | Review the change |

### T1: Apply the spec deltas

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`, `docs/specs/retro/spec.md`
- **Covers:** SKILL-1.4, SKILL-3.13, SKILL-7.10, SKILL-8.4, SKILL-8.5, SKILL-8.10, SKILL-8.11, SKILL-8.12, SKILL-8.13, SKILL-12.1, SKILL-12.2, SKILL-12.3, SKILL-12.4, SKILL-12.5, SKILL-13.1, SKILL-13.2, RETRO-6.3
- **Status:** done

Apply both deltas. A changed scenario's old Verified by line no longer proves it: replace it with `not yet` until T9. Add ADR 0012 to the stage-skills Decisions. SKILL-3.10 to 3.12 and SKILL-7.9 are left to #220, which is built at the same time.

### T2: Test design

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/225-fewer-stops/test-design.md`
- **Covers:** SKILL-1.4, SKILL-3.13, SKILL-7.10, SKILL-8.4, SKILL-8.5, SKILL-8.10, SKILL-8.11, SKILL-8.12, SKILL-8.13, SKILL-12.1, SKILL-12.2, SKILL-12.3, SKILL-12.4, SKILL-12.5, SKILL-13.1, SKILL-13.2, RETRO-6.3
- **Status:** done

Write `test-design.md`. Text checks in `skills_test.sh` cover what a skill must say; the paths that write or merge are fixture runs (T9). Include the objection cases (a skill's own comment under the owner's login, a settled question, a thumbs-down), the cleanup cases (dirty, ignored `.env`, ignored folder, moved tip, main worktree), the re-run cases, and one trial break.

### T3: Grilling method, Refine and Plan

- **Stream:** B
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/_shared/grilling.md`, `skills/refine/SKILL.md`, `skills/plan/SKILL.md`
- **Covers:** SKILL-1.4, SKILL-12.1, SKILL-12.2, SKILL-12.4, SKILL-12.5, SKILL-13.1, SKILL-13.2, RETRO-6.3
- **Status:** done

Design decisions 1, 2, 8, 9 and 10. Update both descriptions. Keep the high and critical paths word for word where possible.

### T4: Build and the preamble

- **Stream:** C
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/build/SKILL.md`, `skills/_shared/preamble.md`
- **Covers:** SKILL-12.3, SKILL-12.4
- **Status:** done

Design decisions 2 and 3: the gate in step 4, the declared writes and the refusal of other tiers in a non-interactive run, and the description. The preamble's line on worktree removal follows decision 7.

### T5: Merge

- **Stream:** D
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `skills/merge/SKILL.md`
- **Covers:** SKILL-8.4, SKILL-8.5, SKILL-8.6, SKILL-8.10, SKILL-8.11, SKILL-8.12, SKILL-8.13
- **Status:** done

Design decisions 3 to 7. The local checkout rule stays; the cleanup is a named exception for the change's own worktree and branch.

### T6: Test and Review

- **Stream:** E
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `skills/test/SKILL.md`, `skills/review/SKILL.md`, `skills/assess/SKILL.md`
- **Covers:** SKILL-3.13, SKILL-7.10
- **Status:** done

Design decisions 11 and 12. In Assess and Review, the text that says `risk:medium` needs the owner's instruction follows decision 4; Assess still never lowers a Plan tier.

### T7: Skill tests

- **Stream:** F
- **Depends on:** T3, T4, T5, T6
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-1.4, SKILL-3.13, SKILL-7.10, SKILL-8.4, SKILL-8.5, SKILL-8.10, SKILL-8.11, SKILL-8.12, SKILL-8.13, SKILL-12.1, SKILL-12.2, SKILL-12.3, SKILL-12.4, SKILL-12.5, SKILL-13.1, SKILL-13.2, RETRO-6.3
- **Status:** done

Implement the text checks and the trial break of `test-design.md`. Only the touched test file is run locally; CI runs the full suite on three platforms.

### T8: ADR, lifecycle and the other documents

- **Stream:** G
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** high
- **Owns:** `docs/adr/0012-stop-only-for-the-owners-decisions.md`, `docs/adr/0007-tiered-review-and-low-risk-merge.md`, `docs/adr/README.md`, `docs/lifecycle.md`, `docs/risk-assessment.md`, `docs/ai-review.md`, `docs/installing.md`, `README.md`, `CLAUDE.md`, `templates/CLAUDE.gimli.md`
- **Covers:** none
- **Status:** done

Everything in design.md's Where it lands that no other task owns. ADR 0012 records decisions 1 to 6 and the options: keep asking, drop for low only, an opt-in setting per repository. The auto mode text in `docs/installing.md` gives the `autoMode.allow` example with `$defaults`, names the user settings file, and links the official page. The Gimli block in `CLAUDE.md` and its template stay identical.

### T9: Fixture runs

- **Stream:** H
- **Depends on:** T3, T4, T5, T6, T7
- **Kind:** test-e2e
- **Complexity:** high
- **Owns:** `docs/changes/225-fewer-stops/fixtures.md`, `docs/specs/stage-skills/spec.md`, `docs/specs/retro/spec.md`
- **Covers:** SKILL-1.4, SKILL-3.13, SKILL-7.10, SKILL-8.4, SKILL-8.5, SKILL-8.10, SKILL-8.11, SKILL-8.12, SKILL-8.13, SKILL-12.1, SKILL-12.2, SKILL-12.3, SKILL-12.4, SKILL-12.5, SKILL-13.1, SKILL-13.2, RETRO-6.3
- **Status:** done

Run the fixtures of `test-design.md` against a fixture base branch, as #187 did, in parallel where they do not share an issue. Record each in `fixtures.md` and write the Verified by lines, `not yet: <reason>` where a run could not be made, such as a job that never started. Record what auto mode does with the medium merge, without changing any permission setting. Close the fixture issues.

### T10: Review the change

- **Stream:** I
- **Depends on:** T7, T8, T9
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** todo

Check the skills against the spec and design, that no path lets a high, critical or ADR pull request merge without the owner, that no check was weakened, that the documents and skills agree, and that `scripts/trace.sh` is green in CI.
