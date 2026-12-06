# Tasks: skills for the Review and Merge stages

Part of the [change folder for #76](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2 | The SKILL spec changes and their test design |
| B | T3 | `/review` |
| C | T4 | `/merge` |
| D | T5, T6, T7 | ADR and documentation |
| E | T8 | Review of the whole change |

### T1: Apply the stage skills delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-1.10, SKILL-1.11, SKILL-1.12, SKILL-6.1, SKILL-6.2, SKILL-7.1, SKILL-7.2, SKILL-7.3, SKILL-7.4, SKILL-7.5, SKILL-7.6, SKILL-7.7, SKILL-7.8, SKILL-8.1, SKILL-8.2, SKILL-8.3, SKILL-8.4, SKILL-8.5, SKILL-8.6, SKILL-8.7
- **Status:** done

Add SKILL-1.10 to 1.12 to SKILL-1, add SKILL-7 and SKILL-8 after SKILL-6,
and replace SKILL-6's statement and scenarios 6.1 and 6.2 with the delta's
MODIFIED text, keeping their IDs. Every added scenario gets
`**Verified by:** not yet: verified by a run in the Test stage of #76.`;
6.1 and 6.2 keep their links and get the same note added for the two new
skills. Add `.claude/skills/review/SKILL.md`, `.claude/skills/merge/SKILL.md`
and ADR 0007 to the header, and say Review and Merge are covered.

### T2: Design the cases

- **Stream:** A
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/76-review-merge-skills/test-design.md`
- **Covers:** SKILL-1.10, SKILL-1.11, SKILL-1.12, SKILL-6.1, SKILL-6.2, SKILL-7.1, SKILL-7.2, SKILL-7.3, SKILL-7.4, SKILL-7.5, SKILL-7.6, SKILL-7.7, SKILL-7.8, SKILL-8.1, SKILL-8.2, SKILL-8.3, SKILL-8.4, SKILL-8.5, SKILL-8.6, SKILL-8.7
- **Status:** done

Replace the starting points with one case table per scenario: the fixture
issue or pull request, the run, and the exact comments, stage transitions,
merges and Skill calls expected. Settle how a fixture gets review findings
and how each run avoids merging into `main`.

### T3: Write /review

- **Stream:** B
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/review/SKILL.md`
- **Covers:** SKILL-1.11, SKILL-1.12, SKILL-6.1, SKILL-6.2, SKILL-7.1, SKILL-7.2, SKILL-7.3, SKILL-7.4, SKILL-7.5, SKILL-7.6, SKILL-7.7, SKILL-7.8
- **Status:** done

Write the skill from the Review stage of `lifecycle.md`, the SKILL-7
scenarios and design decisions 1 to 3, 7 and 8, matching `/test`,
`/evidence` and `/assess` in structure: preamble and declared writes, the
present-complete-current check, the local review through the Skill tool,
rounds capped by tier, fixes in place or a return to Build, the follow-up
issue, the `## AI review` comment, the other exit criteria, the stage move
and the hand-on to `/merge`.

### T4: Write /merge

- **Stream:** C
- **Depends on:** T2
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/merge/SKILL.md`
- **Covers:** SKILL-6.1, SKILL-6.2, SKILL-8.1, SKILL-8.2, SKILL-8.3, SKILL-8.4, SKILL-8.5, SKILL-8.6, SKILL-8.7
- **Status:** done

Write the skill from the Merge stage of `lifecycle.md`, the SKILL-8
scenarios and design decisions 4 to 8: preamble and declared writes, the
checks before merging, the ADR rules, unattended `risk:low`, the owner's
instruction and the `Human approval:` comment for `risk:medium` and higher,
`gh pr merge --squash`, `scripts/stage.sh <issue> close`, and never touching
the local checkout's branch.

### T5: Record the review and merge decisions

- **Stream:** D
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0007-tiered-review-and-low-risk-merge.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** done

Write ADR 0007, status `Accepted`, from design decisions 1 and 4: review
rounds capped by tier, and `/merge` merging `risk:low` unattended while
`risk:medium` and higher need the owner's instruction. Alternatives: a flat
cap of five rounds (the owner's earlier rule for Gimli pull requests), a
flat cap of two, and no unattended merge. Add it to the index.

### T6: Update the lifecycle

- **Stream:** D
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`
- **Covers:** none
- **Status:** done

Update the Principles line on what runs unattended; the Review stage: the
round cap per tier and when a loop ends, the fix-or-return rule, and a
pointer to `/review` and SKILL-7; the Merge stage: a pointer to `/merge`,
SKILL-8 and what it checks before merging; the "What is not yet automated"
rows for Review and Merge.

### T7: Update the AI review, README, CLAUDE.md and settings documents

- **Stream:** D
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/ai-review.md`, `README.md`, `CLAUDE.md`, `docs/repository-settings.md`
- **Covers:** none
- **Status:** done

`docs/ai-review.md`: a section on a failed workflow run, naming the empty
`CLAUDE_CODE_OAUTH_TOKEN` failure Shifu hit and how to set the secret, and
how `/review` chooses the workflow's review or the local one. `README.md`:
Review and Merge in the diagram and status table. `CLAUDE.md`: the merge rule
names `/merge`. `docs/repository-settings.md`: `/merge` checks the process
rules before it merges.

### T8: Review the change

- **Stream:** E
- **Depends on:** T3, T4, T5, T6, T7
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** done

Check both skills against the SKILL spec, the shared preamble, the design
decisions and the lifecycle text, and that they read like `/test`,
`/evidence` and `/assess`. Search both for the trigger text. Run
`sh scripts/tests/skills_test.sh` and `scripts/trace.sh`; both must exit 0.
Report every mismatch.
