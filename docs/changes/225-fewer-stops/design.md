# Design: Stop only for decisions that are the owner's

Part of the [change folders](../README.md).

- **Issue:** #225, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #225, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md) and
  [retro](specs/retro/delta.md).

## Approach

The questions that ask the owner to approve Gimli's own draft go away for
`risk:low` and `risk:medium`. The answers that shape the work are still asked,
at Refine, and everything Gimli decided instead is written where the owner can
object. The merge gate for `risk:medium` moves from a question to the checks
`/gimli:merge` already makes, plus one new check: no open objection.

Four smaller stops from #214, #216, #222 and #223 go with it, because they
edit the same skills.

## Decisions

1. **What is a real choice.** One rule in `skills/_shared/grilling.md`: ask
   about product direction, scope, cost, or something hard to undo. Everything
   else takes the recommendation and is listed as `Decided without asking`,
   each with its reason: by Refine at the end of the issue body, by Plan in
   the `## Plan` comment.
2. **The tier decides whether a draft is confirmed.** Refine uses the
   preliminary tier in the body, Plan the tier it scored, Build the issue's
   label. High and critical keep today's confirmations and the plan
   acknowledgement. A split into several issues and a returned issue are still
   the owner's to decide. Plan never lowers a tier the issue has, in its body,
   label or newest plan: it keeps the higher one and records the proposal,
   without a question. Refine asks when the label is high, whatever the body says.
3. **Non-interactive runs.** Build and Merge get the same right at
   `risk:medium` as at `risk:low`: the interactive run no longer asks, so
   refusing the other mode would protect nothing. Refine and Plan stay as they
   are without a user, since they may have real choices to ask.
4. **Medium merges on a standing rule.** Before it merges, `/gimli:merge` posts
   `Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<date>).`
   It never writes `Human approval:` for such a merge. ADR 0012, which
   supersedes point 2 of ADR 0007 for `risk:medium`.
5. **An open objection.** Skills post under the owner's login, so an author
   check cannot tell them apart. A comment counts as a person's when its
   author is no bot and its first line is not one the skills and scripts really
   write: `## Plan`, `## Test`, `## AI review` or `## Retro` alone, a known
   colon heading such as `## Build: deviation`, the arrow line of `stage.sh` or
   `risk.sh`, or an approval line. Any other line is a person's, also
   `## Review` or `Risk: this breaks the export`. The check applies to
   `risk:low` too, which #225 asks for ("an unattended merge"); a low merge
   posts no `Standing approval:`. What the user says in the session always holds.
   When such a comment on the issue or pull request, made since the move to
   Plan, objects, asks for a change or asks a question that nothing after it
   settles, or a thumbs-down stands on the plan, issue or pull request, Merge
   posts `## Merge: waiting` and quotes it. In doubt, it waits.
6. **Auto mode.** Claude Code's auto mode blocks by default the merge of a
   pull request no person approved, and it reads the setting that allows it,
   `autoMode.allow`, only from user or managed settings, not from a project's.
   Gimli documents the rule to add and never writes it. A blocked merge becomes
   `## Merge: waiting` with a link to that section; Merge does not retry or
   use another command. The documentation does not say whether a project's
   `CLAUDE.md` is enough, so the fixture run in T9 records what happens.
7. **Cleanup after a merge.** Merge removes the worktree and branch only when
   the pull request is `MERGED`, the branch tip equals the merged head, the
   worktree is neither the main one nor the one the session started in, and
   `git status --porcelain --ignored=matching` lists nothing but known
   dependency, build and cache folders; any other ignored folder, an ignored
   single file, such as `.env`, or a worktree inside it keeps it. Never `--force`: the branch goes with
   `git update-ref -d refs/heads/<branch> <merged head>`, which refuses a
   branch that moved. It runs from the main worktree's root and does not
   update local `main`.
8. **A lesson its own author filed is accepted.** `/gimli:retro` files a
   lesson only after a person confirmed it. When the issue's author is the
   login running Refine, Refine does not ask again. A lesson from someone else
   is still a candidate.
9. **A missing Testing section.** Plan reads `CLAUDE.md` from `origin/main`
   with Test's rule. Missing, the plan gets a step that adds the section with
   the commands found in the repository. When none can be found, the commands
   are a real choice and are asked.
10. **The slow-check limit is 10 minutes.** The plan's Tests table names the
    expected duration above it. A baseline of old behaviour above it is not
    planned, unless an acceptance criterion requires it.
11. **Re-running a CI job.** Only when no check failed and every cancelled job
    has no steps: `gh run rerun <run-id> --failed`, once per head commit. The
    run's `run_attempt` is 2 or higher after a re-run, so no other record is
    needed to count.
12. **The review workflow changed.** Review looks at the file list before it
    waits, and puts the reason first in its table.
13. **The review names the commit it reviewed.** Merge accepts a `## AI review`
    comment only when it names the head commit. A commit made before the
    review and pushed after it passed the date check alone, which matters more
    once medium merges without a person.

## Where it lands

This section is the plan's Documentation entry.

- `docs/adr/0012-stop-only-for-the-owners-decisions.md` (new), its row in
  `docs/adr/README.md`, and the status line of ADR 0007.
- `docs/specs/stage-skills/spec.md` and `docs/specs/retro/spec.md`: the deltas.
- `docs/lifecycle.md`: the principle on human involvement, Refine, Plan,
  Build, Test, the Review tier table and Human approval, Merge, worktree
  removal, and lesson triage.
- `docs/risk-assessment.md`: what `risk:medium` means for a person.
- `docs/repository-settings.md`: what Merge checks.
- The status lines of ADR 0003 and ADR 0011, which ADR 0012 supersedes in part.
- `docs/ai-review.md`: a pull request that changes the review workflow.
- `docs/installing.md`: what auto mode needs for unattended medium merges.
- `README.md`: Human involvement, the Tooling map and the quick start.
- `CLAUDE.md` and `templates/CLAUDE.gimli.md`: the merge rule.
- `docs/changes/README.md`: the index row.
- `skills/_shared/grilling.md`, `skills/_shared/preamble.md`, and the
  `refine`, `plan`, `build`, `test`, `assess`, `review` and `merge` skills.
- `scripts/tests/skills_test.sh`: the checks in the test design.

## Risks

- **A wrong `risk:medium` change reaches `main` unseen.** Every existing check
  still gates it, the head is pinned, an objection stops it, and a squash
  commit can be reverted.
- **A real choice is taken as a default.** It is listed with its reason, and
  the pull request stays open for objections until the merge.
- **An objection is misread.** Merge waits in doubt; a false wait costs one
  answer.
- **Cleanup deletes work.** Decision 7 leaves everything it cannot prove
  merged or reproducible.
- **Adopters get the wider merge rule with an update.** The next release notes
  say so first.
- **#220 changes the Test and Review skills and the same spec at the same time.**
  It uses SKILL-3.10 to 3.12 and SKILL-7.9; this change starts at SKILL-3.13 and
  SKILL-7.10. Whichever merges second merges `main` into its branch first.
