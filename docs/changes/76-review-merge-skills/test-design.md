# Test design: skills for the Review and Merge stages

Part of the [change folder for #76](design.md).

The cases are written by T2 from the [delta](specs/stage-skills/delta.md),
in the template's form. This file states what T2 starts from; T2 replaces
the starting points with the full case tables.

## Shared fixtures and conventions

- **Automated checks.** `scripts/tests/skills_test.sh` covers SKILL-2.1 and
  2.2 for the two new skills without a change; T2 says whether a new check
  is worth adding for SKILL-7.7 (no trigger text in the skill files).
- **Runs as evidence**, as in #74: a fixture base branch at the change
  branch's head, one git worktree per fixture,
  `MSYS_NO_PATHCONV=1 claude -p "/<skill> <n>" --output-format stream-json --verbose`
  to capture the Skill calls, and fixture issues titled `[Fixture] ...`,
  closed afterwards with their branches deleted.
- **Never merge a fixture into `main`.** Every fixture pull request targets
  the fixture base branch. `/merge` merges into the pull request's base, so
  its runs merge into that branch.
- **A fixture review.** Pull requests to the fixture base branch get the AI
  review workflow when marked ready, but a comment posted with the owner's
  credentials is not a Claude review. T2 decides how a fixture gets review
  findings; the local review, which `/review` runs itself, is the reliable
  source.

## Cases

Starting points, one run per group:

- SKILL-1.10, 1.11, 7.1, 8.1: a `risk:low` fixture from `/assess` to a
  closed issue, merged into the fixture base branch.
- SKILL-7.2, 7.3: a fixture with a seeded slip the local review finds, fixed
  in place in round 1, clean in round 2.
- SKILL-7.4: a `risk:low` fixture whose finding survives two rounds, giving
  a follow-up issue.
- SKILL-1.12: a finding whose fix needs a file outside the change.
- SKILL-7.5: a pull request whose review run failed (a run re-used from
  Shifu's history, or the workflow cancelled), or `not yet` with the reason.
- SKILL-7.6, 8.6: a pull request with an unresolved review thread.
- SKILL-7.7: the comments of every run, searched for the trigger text.
- SKILL-8.2, 8.3: a `risk:low` fixture that adds an ADR with a free number,
  and one whose number the base branch has taken.
- SKILL-8.4: an interactive `/merge` on a `risk:medium` fixture: refused,
  then instructed.
- SKILL-8.5, 6.1, 6.2: `claude -p "/merge <n>"` on a `risk:medium` fixture,
  then repeated.
- SKILL-8.7: the branch of the run's checkout before and after every
  `/merge` run.
