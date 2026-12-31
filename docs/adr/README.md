# Architecture decision records

Part of the [Gimli documentation](../../README.md#documentation), in the
decision layer of the [documentation model](../documentation-model.md).

An architecture decision record (ADR) records one decision that shapes Gimli:
the context, the decision, the options that were considered, and the
consequences. ADRs say *why* Gimli is the way it is; the
[specs](../specs/README.md) and the [architecture](../architecture/README.md)
say *what* it is now.

## When to write an ADR

Write an ADR when a change makes a decision that does at least one of these:

- constrains how later changes are made;
- chooses between real alternatives, so the reason is worth keeping;
- would be costly to reverse.

The decision is made during the Plan stage of [`lifecycle.md`](../lifecycle.md):
the plan names the new ADR in its Documentation entry, and Build writes it with
status `Accepted`. Merging the pull request is the acceptance: an ADR on `main`
with status `Accepted` applies, and one in a pull request that never merges
never reaches `main`. A routine change that follows an existing decision needs
no ADR.

Only when the owner wants the options on record before deciding does a plan
name an ADR with status `Proposed`. A later pull request then changes it to
`Accepted` or `Rejected`.

## Format

ADRs use a lightweight form of [MADR](https://adr.github.io/madr/): Status,
Date, Issue, Context, Decision, Considered options, Consequences. Start from
[`template.md`](template.md).

## Numbering

Each ADR is a file `NNNN-<slug>.md`: a four-digit number and a few lowercase
words joined with hyphens. Build takes the next number not yet used on `main`
when it writes the file. If another pull request merges an ADR with the same
number first, the later pull request renumbers its ADR, and the links to it,
before it merges. A number on `main` is never reused, not even for an ADR that
is superseded or deprecated.

## Citing an ADR, and an adopter's own numbers

A repository that uses Gimli has ADRs of its own in its `docs/adr/`, numbered
from 0001, and never copies Gimli's. The same number then names two decisions:
its ADR 0006 is not Gimli's. So:

- Gimli's own documents and skills cite one as "Gimli's ADR 0006", linked. Only
  the ADRs themselves, the change folders and Gimli's `CLAUDE.md` leave
  "Gimli's" out.
- An adopter's "ADR 0006" is its own. It cites Gimli's as "Gimli's ADR 0006",
  linked at the release it uses, for example
  `https://github.com/schalkje/Gimli/blob/v0.3.0/docs/adr/0006-stage-skills-hand-on.md`.

An adopter does not skip or reserve numbers for Gimli's: `/gimli:merge`
compares a new number only with the repository's own `docs/adr/` on `main`.

## Status

| Status | Meaning |
|---|---|
| `Proposed` | On `main` for discussion, without a decision yet. |
| `Accepted` | The decision applies. An ADR is written with this status in the pull request that makes the decision. |
| `Rejected` | A proposal that was decided against; it never applied. |
| `Superseded by NNNN` | Applied, then replaced by a later ADR, which links back to this one. |
| `Accepted; point <n> superseded by NNNN` | Still applies, except for that point, which a later ADR replaced. The status names the case when only part of the point is replaced. |
| `Deprecated` | Applied, but no longer does, and nothing replaces it. |

A `Proposed` ADR may be edited until it is decided, and the pull request that
accepts or rejects it may change its content along with its status. An
accepted ADR is not rewritten once it is on `main`. A changed decision is a
new ADR that supersedes the old one; the only edit to the old ADR is its
status line.

## Index

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-progressive-disclosure.md) | Progressive disclosure | Accepted |
| [0002](0002-documentation-model.md) | Documentation model: specs, architecture and ADRs under `docs/` | Accepted |
| [0003](0003-change-folders.md) | Change folders, parent issues and one pull request per large change | Accepted; point 2 superseded by [0012](0012-stop-only-for-the-owners-decisions.md) for the confirmation at `risk:low` and `risk:medium` |
| [0004](0004-task-routing.md) | Route tasks to agents by kind and complexity | Accepted |
| [0005](0005-traceability.md) | Trace every scenario to a passing check, evidence or a stated gap | Accepted |
| [0006](0006-stage-skills-hand-on.md) | Stage skills hand on to the next stage | Accepted |
| [0007](0007-tiered-review-and-low-risk-merge.md) | Review rounds capped by risk tier, and unattended merge for low risk | Accepted; point 2 superseded by [0012](0012-stop-only-for-the-owners-decisions.md) for `risk:medium` |
| [0008](0008-one-change-one-worktree.md) | One change, one worktree: stage skills never switch a checkout | Accepted |
| [0009](0009-parallel-streams-in-build.md) | Build runs streams in parallel in detached stream worktrees, and escalates failed tasks | Accepted |
| [0010](0010-gimli-as-a-plugin.md) | Gimli as a Claude Code plugin: the repository root is the plugin, released as git tags | Accepted; point 4 superseded by [0015](0015-gimli-loads-itself-with-plugin-dir.md) for how Gimli loads itself |
| [0011](0011-retro-after-merge.md) | Retro after Merge: lessons proposed unattended, filed on confirmation, triaged upstream as candidates | Accepted; point 4 superseded by [0012](0012-stop-only-for-the-owners-decisions.md) for a lesson its own author filed |
| [0012](0012-stop-only-for-the-owners-decisions.md) | Stop only for the owner's decisions: no confirmation of Gimli's own drafts for low and medium risk, and unattended merge for medium risk on a standing approval | Accepted; point 5 superseded by [0014](0014-scripts-decide-skills-judge.md) for a comment by someone without a role |
| [0013](0013-ci-proves-what-ci-runs.md) | CI proves what CI runs: a test command CI clearly ran on the head commit is not run locally | Accepted |
| [0014](0014-scripts-decide-skills-judge.md) | Scripts decide what a rule can decide about GitHub's records, skills judge the rest | Accepted |
| [0015](0015-gimli-loads-itself-with-plugin-dir.md) | Gimli loads itself with `claude --plugin-dir .`; the local marketplace is the alternative | Accepted |
| [0016](0016-a-check-that-never-ran.md) | A check that never ran, also after its re-run, does not hold a change | Accepted |
| [0017](0017-one-record-on-the-short-path.md) | One record on the short path: for a small documentation-only change, records are combined and no stage is skipped | Accepted |
