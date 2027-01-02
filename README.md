# Gimli

<p align="center">
	<img src="assets/gimli-logo.png" alt="Gimli logo" width="100%">
</p>

Gimli is an agentic software development system that takes work from idea to proven implementation, with human involvement based on risk rather than fixed process gates.

To use Gimli in your own repository, pin a release and set it up as [`docs/installing.md`](docs/installing.md) describes: `claude plugin marketplace add schalkje/Gimli#<tag> --scope project`, `claude plugin install gimli@gimli --scope project`, then `/gimli:setup` in Claude Code.

This README is the starting point. Each section gives the short version and links to the document that holds the detail; the [documentation map](#documentation) lists the documents to start from, and each layer's index lists the rest.

## How it works

Start with a PBI or issue. Gimli helps refine it interactively, clarifying the goal, scope, requirements, acceptance criteria, technical considerations, and expected test evidence. Once the work is sufficiently defined, Gimli takes responsibility for moving it through the development lifecycle.

Gimli plans the implementation, delegates work to appropriate coding agents, implements the change, and runs automated tests. It validates the result against the acceptance criteria and adds test evidence to the pull request.

Gimli is more than an AI coding agent: it orchestrates the development process. Coding agents are workers Gimli can employ; GitHub provides work items, source control, pull requests, and an audit trail. Humans remain responsible for decisions where human judgment is valuable.

This repository is both the product and its first user: every change to Gimli goes through the lifecycle below.

## Development lifecycle

```mermaid
flowchart LR
	idea[Idea] --> refine[Refine] --> plan[Plan] --> build[Build]
	build --> test[Test] --> evidence[Evidence] --> assess[Assess]
	assess --> aiReview[AI review]
	aiReview -->|Low or medium risk| merge[Merge, when ready]
	aiReview -->|High or critical risk| humanReview[Human review]
	humanReview --> merge

	classDef human fill:#fde68a,stroke:#b45309,color:#1f2937
	classDef skill fill:#bfdbfe,stroke:#1d4ed8,color:#1f2937
	classDef workflow fill:#bbf7d0,stroke:#15803d,color:#1f2937
	classDef manual fill:#e5e7eb,stroke:#4b5563,color:#1f2937,stroke-dasharray:4 3
	class idea,humanReview human
	class refine,plan,build,test,evidence,assess skill
	class aiReview workflow
	class merge skill

	click idea "docs/lifecycle.md#1-idea" "Idea stage" _blank
	click refine "docs/lifecycle.md#2-refine" "Refine stage" _blank
	click plan "docs/lifecycle.md#3-plan" "Plan stage" _blank
	click build "docs/lifecycle.md#4-build" "Build stage" _blank
	click test "docs/lifecycle.md#5-test" "Test stage" _blank
	click evidence "docs/lifecycle.md#6-evidence" "Evidence stage" _blank
	click assess "docs/lifecycle.md#7-assess" "Assess stage" _blank
	click aiReview "docs/ai-review.md" "AI review" _blank
	click humanReview "docs/lifecycle.md#8-review" "Review stage" _blank
	click merge "docs/lifecycle.md#9-merge" "Merge stage" _blank
```

The colours show who carries out each stage today:
🟨 a human decides ·
🟦 a Claude Code skill does the work, asks a human only where the stage or risk tier needs one, and hands on to the next stage's skill ·
🟩 a GitHub workflow runs it automatically ·
⬜ done by hand today, to be automated (dashed).
Click a stage to open its definition.

Each stage has entry and exit criteria and leaves an artifact on GitHub. The specification is [`docs/lifecycle.md`](docs/lifecycle.md):

| Stage | What happens | Artifact |
|---|---|---|
| [Idea](docs/lifecycle.md#1-idea) | A need is captured as an issue from the work item template. | Issue with `stage:refine` |
| [Refine](docs/lifecycle.md#2-refine) | The issue is clarified until its acceptance criteria are testable and its scope is stated. | Refined issue body |
| [Plan](docs/lifecycle.md#3-plan) | Steps, affected files, documentation to update, tests per criterion and a risk tier are decided. | `## Plan` comment, `risk:*` label |
| [Build](docs/lifecycle.md#4-build) | The plan is implemented on a branch. | Commits and a draft pull request |
| [Test](docs/lifecycle.md#5-test) | Automated and planned manual checks run. | Green CI, captured output |
| [Evidence](docs/lifecycle.md#6-evidence) | The pull request body proves each acceptance criterion and lists the documentation updated; the pull request is marked ready. | Completed pull request body |
| [Assess](docs/lifecycle.md#7-assess) | The final risk tier is set against the actual diff. | Risk assessment section, `risk:*` label |
| [Review](docs/lifecycle.md#8-review) | AI review always; human review as the tier requires. | `## AI review` comment, approvals |
| [Merge](docs/lifecycle.md#9-merge) | Squash merge; the issue is closed. | Commit on `main` |

Work can go back to an earlier stage at any time ([returning to an earlier stage](docs/lifecycle.md#returning-to-an-earlier-stage)). After Merge, `/gimli:retro` reviews the change and proposes lessons; it is not a stage ([After Merge: retro](docs/lifecycle.md#after-merge-retro)).

## Human involvement

Gimli assesses the complexity, impact, and risk of every change. Low- and medium-risk changes follow a highly autonomous path through implementation, testing, and AI review, and may merge without manual intervention. Higher-risk changes are presented to a human with the implementation, reasoning, test results, and evidence needed for an effective review.

Gimli asks only for the decisions that are the owner's: product direction, scope, cost, or something hard to undo. It takes the others itself and lists them with the reason on the issue, where anyone can object ([Gimli's ADR 0012](docs/adr/0012-stop-only-for-the-owners-decisions.md)).

The tier is scored on impact, reversibility, uncertainty, size and test coverage, as [`docs/risk-assessment.md`](docs/risk-assessment.md) defines:

| Tier | Review before merge |
|---|---|
| `risk:low` | AI review, green checks and no open objection. A human may review but is not required, unless the pull request adds an ADR. |
| `risk:medium` | AI review, always with a local review of the whole diff, green checks and no open objection. A human may review but is not required, unless the pull request adds an ADR. |
| `risk:high` | AI review as at medium, plus the owner's explicit instruction to merge; the owner also acknowledges the plan before Build and confirms the evidence. |
| `risk:critical` | As high, plus a second human approval, which one maintainer cannot give today. |

A pull request that adds an architecture decision record is left to the owner, whatever its tier. The exact review paths and what counts as human approval are in the [Review stage](docs/lifecycle.md#8-review). How the AI review runs is in [`docs/ai-review.md`](docs/ai-review.md).

## Status

The lifecycle above is the target. Today the stages are carried out like this (from [what is not yet automated](docs/lifecycle.md#what-is-not-yet-automated)):

| | Stage | Today |
|---|---|---|
| 🟨 | Idea | Issue template [`.github/ISSUE_TEMPLATE/work-item.yml`](.github/ISSUE_TEMPLATE/work-item.yml) |
| 🟦 | Refine | `/gimli:refine <issue>` skill |
| 🟦 | Plan | `/gimli:plan <issue>` skill |
| 🟦 | Build | `/gimli:build <issue>` skill; runs unattended only for `risk:low` and `risk:medium` issues; hands on to `/gimli:test` |
| 🟦 | Test | `/gimli:test <issue>` skill: uses CI's result for the test commands CI runs and runs the others, fixes failures within the change or returns them to Build; for a small documentation-only change at `risk:low` it does Evidence and Assess too ([the short path](docs/lifecycle.md#the-short-path)) |
| 🟦 | Evidence | `/gimli:evidence <issue>` skill: fills the pull request template [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md) and marks the pull request ready |
| 🟦 | Assess | `/gimli:assess <issue>` skill: scores the diff and labels the pull request |
| 🟦 🟨 | Review | `/gimli:review <issue>` skill: uses the AI review the workflow posts when the pull request is marked ready, the local review, or from `risk:medium` up both, fixes findings in rounds capped by the risk tier; human approval as the tier requires |
| 🟦 | Merge | `/gimli:merge <issue>` skill: merges `risk:low` and `risk:medium` with no human step, and `risk:high` and a pull request that adds an ADR on the owner's instruction; leaves `risk:critical` to the owner |
| 🟦 | (not a stage) Retro | `/gimli:retro <issue>` skill, run after a merge `/gimli:merge` made: proposes lessons from the change |

The symbols match the diagram colours above.

`main` accepts changes only through a squash-merged pull request, enforced by a GitHub ruleset ([`docs/repository-settings.md`](docs/repository-settings.md)). The other Review rules, including human approval, are process rules that GitHub does not check.

## Working on Gimli

You need [Claude Code](https://claude.com/claude-code) 2.1.339 or later, the [GitHub CLI](https://cli.github.com/) (`gh`) signed in to this repository, and a POSIX shell for the scripts (Git Bash on Windows).

1. Open an issue from the **Work item** template.
2. In Claude Code, run `/gimli:refine <issue>`, then `/gimli:plan <issue>`, then `/gimli:build <issue>`. Refine and Plan ask you the decisions that are yours. For high and critical risk, all three also ask for your confirmation before they write their draft to GitHub.
3. Test, fill in the pull request's evidence, and mark it ready for review; that starts the AI review.
4. Set the final tier, resolve the review findings, and merge.

Move an issue between stages and set its tier only with the scripts, never by editing the labels directly:

```sh
scripts/stage.sh <issue> <stage> [note]   # refine, plan, build, test, evidence, assess, review, merge, close, parent
scripts/risk.sh <issue-or-pr> <tier> [note]   # low, medium, high, critical
```

[`CLAUDE.md`](CLAUDE.md) holds the rules Claude follows in this repository, including branch and commit conventions.

## Documentation

### Specification and architecture

The documentation is layered: start here and follow the links down. The
[documentation model](docs/documentation-model.md) explains the layers.

| Document | What it covers |
|---|---|
| [`docs/documentation-model.md`](docs/documentation-model.md) | The layers of Gimli's documentation, how they link, and where a new document goes. |
| [`docs/specs/README.md`](docs/specs/README.md) | What Gimli does: the capability spec format, scenario IDs, and the index of specs. |
| [`docs/architecture/README.md`](docs/architecture/README.md) | How Gimli is built: its parts, the principles changes are reviewed against, and where the process documents fit. |
| [`docs/adr/README.md`](docs/adr/README.md) | Why Gimli is built this way: when to write an architecture decision record, the format, and the index of decisions. |
| [`docs/changes/README.md`](docs/changes/README.md) | How each large change is planned: the change folder, the `tasks.md` and spec delta formats, and how to find one. |

### Process

| Document | What it covers |
|---|---|
| [`docs/lifecycle.md`](docs/lifecycle.md) | The specification: principles, stage labels, every stage's entry and exit criteria and artifact, the documentation rule, returning to an earlier stage, and what is automated. |
| [`docs/risk-assessment.md`](docs/risk-assessment.md) | Risk tiers, the dimensions that score them, the procedure, and escalation. |
| [`docs/installing.md`](docs/installing.md) | How another repository installs Gimli as a plugin, runs `/gimli:setup`, gives Claude access on GitHub (the app and the token), pins a release, updates, and sees what changed, and what auto mode needs to merge `risk:medium` unattended. |
| [`docs/releasing.md`](docs/releasing.md) | How the owner cuts a release: the version bump, the tag and the release notes. |

### Review and repository controls

| Document | What it covers |
|---|---|
| [`docs/ai-review.md`](docs/ai-review.md) | How the AI review workflow behaves, the local `/code-review` fallback, asking Claude on a pull request, and the cases where the workflow skips. |
| [`docs/workflow-dependencies.md`](docs/workflow-dependencies.md) | The pinned actions and vendored plugin the workflows run, what the review loads from `main` and from the pull request, its limits, and how to update a pin or re-vendor the plugin. |
| [`docs/repository-settings.md`](docs/repository-settings.md) | The `protect-main` ruleset, the `protect-tags` and `protect-tag-names` rulesets for release tags, and the merge settings, what they enforce and what stays a process rule, the exact API calls, and recovery. |
| [`vendor/claude-plugins/README.md`](vendor/claude-plugins/README.md) | Provenance of the vendored `code-review` plugin: upstream commit, tree hash, version. |

### Tooling

| Document | What it covers |
|---|---|
| [`scripts/README.md`](scripts/README.md) | `stage.sh`, `risk.sh`, `guard.sh`, `gap-record.sh`, `comments.sh`, `short-path.sh`, `route.sh`, `trace.sh`, `setup.sh`, `protect-main.sh`, `protect-tags.sh`, the shared `lib.sh` and the tests: usage, behaviour and exit codes. |
| [`skills/_shared/preamble.md`](skills/_shared/preamble.md) | The steps every stage skill starts with: argument parsing, interactive or not, stage check, and the duplicate guard. |
| [`skills/_shared/grilling.md`](skills/_shared/grilling.md) | The method Refine and Plan ask their questions by: which decisions are the owner's, rounds over the open ones, a recommended answer each, facts looked up. |
| [`skills/retro/SKILL.md`](skills/retro/SKILL.md) | The `/gimli:retro` skill, run after Merge. |
| [`skills/setup/SKILL.md`](skills/setup/SKILL.md) | The `/gimli:setup` skill. |
| [`skills/refine/SKILL.md`](skills/refine/SKILL.md) | The `/gimli:refine` skill. |
| [`skills/plan/SKILL.md`](skills/plan/SKILL.md) | The `/gimli:plan` skill. |
| [`skills/build/SKILL.md`](skills/build/SKILL.md) | The `/gimli:build` skill. |
| [`agents/design.md`](agents/design.md) | The agent `gimli:design`, for `design` tasks. |
| [`agents/spec.md`](agents/spec.md) | The agent `gimli:spec`, for `spec` tasks. |
| [`agents/implement.md`](agents/implement.md) | The agent `gimli:implement`, for `implement` tasks. |
| [`agents/test-unit.md`](agents/test-unit.md) | The agent `gimli:test-unit`, for `test-unit` tasks. |
| [`agents/test-e2e.md`](agents/test-e2e.md) | The agent `gimli:test-e2e`, for `test-e2e` tasks. |
| [`agents/test-design.md`](agents/test-design.md) | The agent `gimli:test-design`, for `test-design` tasks. |
| [`agents/docs.md`](agents/docs.md) | The agent `gimli:docs`, for `docs` tasks. |
| [`agents/review.md`](agents/review.md) | The agent `gimli:review`, for `review` tasks. |
| [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md) | The pull request body that carries the evidence and the final risk assessment. |

### Agent instructions

| Document | What it covers |
|---|---|
| [`CLAUDE.md`](CLAUDE.md) | The rules Claude Code follows in this repository: how work happens, merge and ruleset rules, layout, and conventions. |

## Repository layout

```text
.
├── README.md                     this overview
├── CLAUDE.md                     instructions for Claude Code
├── docs/                         the specification (see Documentation)
│   ├── specs/                    capability specs: what Gimli does
│   ├── architecture/             how Gimli is built
│   ├── adr/                      architecture decision records: why
│   └── changes/                  change folders: how each large change is planned
├── scripts/                      stage, risk, guard, routing and traceability helpers, setup.sh, ruleset setup, tests
├── skills/                       one skill per automated lifecycle stage, and setup
├── agents/                       one agent per task kind, for /gimli:build
├── templates/                    what setup.sh writes into another repository: workflows, settings, CLAUDE.md block
├── .github/ISSUE_TEMPLATE/       the work item template that starts the cycle
├── .github/PULL_REQUEST_TEMPLATE.md
├── .github/workflows/            CI, AI review and @claude workflows
├── .claude-plugin/               plugin.json (the gimli plugin) and marketplace.json (the gimli marketplace, which also serves the vendored plugin)
├── vendor/claude-plugins/        the code-review plugin, vendored verbatim
└── assets/                       logo
```

## Licence

MIT, see [`LICENSE`](LICENSE).
