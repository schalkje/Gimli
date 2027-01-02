# Architecture

Part of the [Gimli documentation](../../README.md#documentation), in the
architecture layer of the [documentation model](../documentation-model.md).

How Gimli is built today: its parts, how they work together, and the
principles changes are reviewed against. What Gimli does is in the
[specs](../specs/README.md); why it is built this way is in the
[ADRs](../adr/README.md).

## Parts

```mermaid
flowchart LR
	person[Owner] --> skills[Stage skills]
	plugin[gimli plugin] -. ships .-> skills
	plugin -. ships .-> agents
	plugin -. ships .-> scripts
	plugin -. ships .-> docs
	skills --> scripts
	skills --> agents[Agents]
	skills --> github[(GitHub: issues, PRs, labels, comments)]
	scripts --> github
	templates[Issue and PR templates] --> github
	github --> workflows[Workflows]
	workflows --> review[Vendored code-review plugin]
	workflows --> github
	docs[Lifecycle documents] -. specify .-> skills
	docs -. specify .-> scripts
	docs -. specify .-> workflows
```

| Part | Where | What it does |
|---|---|---|
| Lifecycle documents | `docs/` | The specification every other part implements. |
| Change folders | `docs/changes/` | The design, tasks and spec deltas of each large change, written at Plan and followed by Build. |
| The `gimli` plugin | `.claude-plugin/plugin.json`, the repository root | Packages the skills, agents, scripts and process documents so that another repository uses them without copying them; the skills are `/gimli:<stage>` and the agents `gimli:<kind>` ([Gimli's ADR 0010](../adr/0010-gimli-as-a-plugin.md), [installing](../installing.md)). |
| Stage skills | `skills/` | Run a lifecycle stage in Claude Code, invoked as `/gimli:<stage> <issue>` or by the previous stage's skill; each starts with the shared preamble and hands on to the next ([Gimli's ADR 0006](../adr/0006-stage-skills-hand-on.md)). `/gimli:setup` sets a repository up. |
| Agents | `agents/` | Do one task of a change folder each, for `/gimli:build`, on the model and effort the routing table gives; described in [Agents](agents.md). |
| Scripts | `scripts/` | Deterministic helpers for stage and risk labels, the duplicate guard, reading whose comments count (`comments.sh`), checking that CI ran since a pull request was marked ready, re-running a job that never started and telling when a check never ran (`ci.sh`), choosing the systems Gimli's own CI tests on (`ci-systems.sh`), saying whether the files of a change qualify for the short path (`short-path.sh`), checking the criteria of Merge (`merge-check.sh`), finding a conflict with the base branch (`conflicts.sh`), replacing one section of a pull request body (`pr-section.sh`), writing the records of Test and Evidence, or the one record of the short path, from green CI (`record.sh`), task routing, committing a task of a change folder (`task-commit.sh`), looking, before Build pushes, for the record of a rewritten rule (`gap-record.sh`), traceability (`trace.sh`), setup (`setup.sh`), a notice when the plugin's checkout is outdated or another release is loaded than the project names (`outdated.sh`), and the ruleset. |
| Templates | `.github/ISSUE_TEMPLATE/`, `.github/PULL_REQUEST_TEMPLATE.md`, `templates/` | Shape the work item that starts the cycle and the pull request that carries the evidence; `templates/` holds what `setup.sh` copies into a target repository besides those two. |
| Workflows | `.github/workflows/` | Run the tests and the traceability check on every pull request and push to `main` (CI), run the AI review when a pull request is marked ready, and answer `@claude` mentions. |
| Vendored plugin | `vendor/claude-plugins/`, `.claude-plugin/marketplace.json` | The `code-review` plugin the AI review runs, copied verbatim from upstream. |
| GitHub | the repository | The system of record: issues, pull requests, labels, comments, and the `protect-main` ruleset. |

## Principles

Changes are reviewed against these. Each links to where it is defined.

- **GitHub is the system of record.** Anything that matters is written to an
  issue or pull request, not only to a conversation
  ([`lifecycle.md`](../lifecycle.md#principles)).
- **Documentation is the specification.** A change updates the documents
  that describe what it changes, in the same pull request
  ([documentation rule](../lifecycle.md#documentation-rule)).
- **Progressive disclosure.** Short layers that link down to detail
  ([Gimli's ADR 0001](../adr/0001-progressive-disclosure.md)).
- **Scripts are small, deterministic, and use only `gh` and POSIX shell,** so
  they run on Windows and Linux, the systems CI tests on ([`scripts/README.md`](../../scripts/README.md)).
  They decide what a rule can decide, and a skill holds only the judgement
  ([Gimli's ADR 0014](../adr/0014-scripts-decide-skills-judge.md)).
- **A skill asks for an action in the step where it is taken.** An action a run
  must take at a certain moment stands in that step, as a numbered step of its
  own when it is easily skipped. The shared preamble may explain it, but is not
  the only place that asks for it.
- **Record before acting.** The scripts that change issue or pull request
  labels or state, `stage.sh` and `risk.sh`, post their comment first, so a
  failure part way leaves the change documented
  ([STAGE-4](../specs/stage-transitions/spec.md#requirement-stage-4-comment-before-label)).
- **Agents change only their task's files; Build commits.** An agent edits
  the files in its task's Owns list and never commits, pushes or labels;
  Build checks the files and commits
  ([ROUTE-3](../specs/task-routing/spec.md#requirement-route-3-delegate-the-tasks-of-a-change-folder)).
- **Every scenario is tested, evidenced or marked not yet.** `scripts/trace.sh`
  fails on a scenario that is none of these
  ([traceability spec](../specs/traceability/spec.md),
  [Gimli's ADR 0005](../adr/0005-traceability.md)).
- **Pinned and vendored dependencies.** Workflow actions are pinned and the
  review plugin is vendored, never edited by hand
  ([`workflow-dependencies.md`](../workflow-dependencies.md)).

## Where the documents in docs/ fit

The documents directly in `docs/`, outside the three layer folders, stay where
they are. This table places each one in a layer; a new one is added here.

| Document | Layer | Notes |
|---|---|---|
| [`documentation-model.md`](../documentation-model.md) | None: it describes the layers | The top of the documentation below `README.md`, and the rule for where a new document goes. |
| [`lifecycle.md`](../lifecycle.md) | Specs | The functional specification of the lifecycle, not yet in capability format. A candidate for conversion. |
| [`risk-assessment.md`](../risk-assessment.md) | Specs | The functional specification of risk tiers, not yet in capability format. A candidate for conversion. |
| [`ai-review.md`](../ai-review.md) | Architecture | How the AI review workflow and its fallback behave. |
| [`workflow-dependencies.md`](../workflow-dependencies.md) | Architecture | What the workflows pin and load, and how to update them. |
| [`repository-settings.md`](../repository-settings.md) | Architecture | The `protect-main`, `protect-tags` and `protect-tag-names` rulesets and merge settings. |
| [`installing.md`](../installing.md) | Architecture | How to install the plugin, set a repository up with `/gimli:setup` and update to a release. |
| [`releasing.md`](../releasing.md) | Architecture | How a Gimli release is made. |
