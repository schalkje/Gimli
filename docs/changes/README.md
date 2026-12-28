# Change folders

Part of the [Gimli documentation](../../README.md#documentation). The decisions
behind change folders are in [Gimli's ADR 0003](../adr/0003-change-folders.md).

A change folder holds the plan of one large change: how it is built, the work
split into tasks, and what it changes in the capability specs. It lets a large
change be delivered as one pull request, with work that Build runs in
parallel streams on the right agent.

A change folder does not restate what lives elsewhere:

| Where | Holds |
|---|---|
| The issue body | The proposal: goal, scope, requirements, acceptance criteria. |
| The `## Plan` comment | The link to the folder, the Tests table and the risk assessment. |
| The change folder | The design, including the plan's Documentation entry in `design.md`, the tasks and the spec deltas. |

## When a change gets a folder

The Plan stage decides. A change gets a folder when at least one of these
holds:

- it adds, changes or removes requirements in a capability spec;
- its work falls into more than one stream;
- it has more than about five steps.

Otherwise the `## Plan` comment is the whole plan, as described in the Plan
stage of [`lifecycle.md`](../lifecycle.md#3-plan).

## Location and files

A change folder is `docs/changes/<issue>-<slug>/`: the issue number and a few
lowercase words joined with hyphens. It holds:

| File | Holds | Template |
|---|---|---|
| `design.md` | How the change is built: approach, decisions, where they land, risks. | [`_template/design.md`](_template/design.md) |
| `test-design.md` | The cases the tests must cover, per scenario. | [`_template/test-design.md`](_template/test-design.md) |
| `tasks.md` | The work as tasks, in the format below. | [`_template/tasks.md`](_template/tasks.md) |
| `specs/<capability>/delta.md` | One per capability spec the change touches, in the format below. | [`_template/specs/capability/delta.md`](_template/specs/capability/delta.md) |
| `evidence/` | Images and other files that prove an acceptance criterion, committed by the Evidence stage and linked from the pull request by commit SHA, because `gh` cannot attach images. A change without a folder uses `docs/evidence/<issue>/`. | None |

The templates sit at the same depth as a real change folder, so their links
are right when copied.

## Life of a change folder

| Stage | What happens |
|---|---|
| Plan | Plan writes the folder, creates the change branch, commits the folder, opens the draft pull request, and posts the `## Plan` comment linking to it. When the issue returns to Plan, Plan updates the folder on the existing branch and pull request, keeping the status of tasks already done. |
| Build | Build follows `tasks.md`, runs ready tasks of different streams in parallel, and applies each delta to its living spec as a `spec` task, so the documentation rule holds. |
| Review | The folder is reviewed with the rest of the pull request. |
| Merge | The folder stays in `docs/changes/` as the record of the change. |

Merging deltas into the living specs automatically, and archiving old
folders, are later work (#46, Track A step 7).

## tasks.md

`tasks.md` starts with a table of streams, then one section per task:

```markdown
### T<n>: <title>

- **Stream:** <letter>
- **Depends on:** <task IDs, or none>
- **Kind:** <kind>
- **Complexity:** <low | medium | high>
- **Owns:** <files the task creates or changes, each in backticks, or none>
- **Covers:** <scenario IDs the task implements or tests, or none>
- **Status:** <todo | done | deferred>

<What the task does, in a few sentences.>
```

Each field is one line `- **<Field>:** <value>`. The line after a field line
is blank, another field line or a heading; `scripts/tasks.sh` rejects any
other line there, such as a wrapped value, and an Owns line with an odd
number of backticks, so no value is misread. Every task has a Stream, Depends
on, Owns and Status line, each once (Depends on and Owns may say `none`),
and its heading is `### T<n>: <title>`. Owns paths are written plainly,
without `./`, `//` or backslashes, separated by commas. Lines inside a fenced
code block are not read.

| Field | Rule |
|---|---|
| Task ID | `T1`, `T2`, ... in the order written; never reused within the folder. |
| Stream | One capital letter, `A` to `Z`. Tasks in different streams run in parallel once their dependencies are done; tasks of one stream run one after another. |
| Depends on | Task IDs that must be `done` first, or `none`; the line is required. The dependencies form no cycle. |
| Kind | One of `design`, `spec`, `test-design` (decides the cases the tests cover and writes `test-design.md`), `implement`, `test-unit`, `test-e2e`, `docs`, `review`. With Complexity, chooses the agent that does the task. |
| Complexity | `low`, `medium` or `high`. Chooses the agent's model and effort; what each level means for `docs` is in [ROUTE-1](../specs/task-routing/spec.md#requirement-route-1-route-a-task-by-kind-and-complexity). |
| Owns | The files the task changes, each in backticks on the Owns line, or `none`; the line is required; `scripts/tasks.sh` rejects any other value. Paths are compared ignoring case, and `docs` holds `docs/a.md` as `docs/` does. Two tasks in different streams should own different files, so parallel work does not conflict; Build checks the overlap itself and holds back a task that overlaps a running one ([ROUTE-5](../specs/task-routing/spec.md)). |
| Covers | The scenario IDs, in the form of [`specs/README.md`](../specs/README.md#scenario-ids), that the task implements or tests. |
| Status | `todo` until done. Build sets `done` in the commit that completes the task, or `deferred` with a `## Build: deviation` comment saying why. A task that depends on a `deferred` task is deferred too. On re-entry, a deferred task that review or the return note asks for goes back to `todo`, with the tasks deferred because of it. |

The kinds and complexity levels are a fixed list, so Build can choose an
agent, model and effort from them, as the
[task routing spec](../specs/task-routing/spec.md) says. Adding a kind is a
change to this document, and also needs an agent in `.claude/agents/`, a row
in the routing table and a change to `scripts/route.sh`;
`scripts/tests/route_test.sh` reads the kinds from the table and fails until
the table and the script agree.

A task that defines what other streams build on, such as an interface or a
format, comes first, and the other streams depend on it.

### Test design task

When a change's spec delta adds or modifies scenarios, `tasks.md` has a
`test-design` task covering them, and every `implement`, `test-unit` and
`test-e2e` task for those scenarios depends on it. The task writes `test-design.md`, so the
tests and the code are decided from the same cases: its Owns list names
`test-design.md`, and Build gives that file to each task that depends on it,
directly or through other tasks
([context packet](../architecture/agents.md#context-packet)).

### Final review and evidence

Evidence that Build saves, such as the output of a full test run or
screenshots, has to come from the final code. So the last tasks are, in this
order:

1. the final `review` task, which reads the whole change, so it depends,
   directly or through other tasks, on every task before it. It saves no
   evidence, and does not run a slow suite only for its output;
2. the task that gathers the evidence, which depends on the review task. Build
   commits the fixes of the findings with the review task, so they are in the
   code when this task runs.

A plan that adds work after these two are `done` sets both back to `todo`, with
the review depending on the new tasks. Evidence files have names that git does not
ignore: Build commits only what `git status` shows.

The evidence task has kind `test-e2e`, as its agent can run commands and a `docs`
agent cannot. When an earlier task is deferred, these two are deferred with it,
and Build does their work itself on what was built.

A change that saves no evidence in Build has no second task. How Build treats
evidence that a later fix makes outdated is in step 3 of
[`skills/build/SKILL.md`](../../skills/build/SKILL.md).

## Spec deltas

A delta says what a change does to one capability spec. It has four sections,
each `None.` when empty:

| Section | Holds |
|---|---|
| `## ADDED` | New requirements and scenarios, written as they will appear in the spec, with the next IDs never used on `main`. |
| `## MODIFIED` | Changed requirements and scenarios, each in full as it will read, keeping its ID. |
| `## REMOVED` | Removed requirements and scenarios, by ID and name, with the reason. |
| `## Retired by this change` | Every ID the change gives up: the removed ones, a removed requirement's number and all its scenario IDs. |

A delta follows the ID rules in [`specs/README.md`](../specs/README.md#scenario-ids):
a changed scenario that describes the same behaviour keeps its ID, a removed
one is retired, and no ID is ever reused. The section names follow OpenSpec's
ADDED, MODIFIED and REMOVED.

## Index

| Change folder | Issue |
|---|---|
| [`52-change-folder`](52-change-folder/design.md) | #52: the change folder and tasks format |
| [`58-task-routing`](58-task-routing/design.md) | #58: agent roster and model routing for tasks |
| [`65-traceability`](65-traceability/design.md) | #65: spec-driven test design and a traceability check |
| [`68-traceability-gaps`](68-traceability-gaps/design.md) | #68: close the remaining traceability gaps |
| [`71-trace-skips`](71-trace-skips/design.md) | #71: trace.sh skips and headings in any case |
| [`74-stage-skills`](74-stage-skills/design.md) | #74: skills for the Test, Evidence and Assess stages |
| [`75-process-rule`](75-process-rule/design.md) | #75: agents stop only the processes they started |
| [`76-review-merge-skills`](76-review-merge-skills/design.md) | #76: skills for the Review and Merge stages |
| [`102-skill-worktrees`](102-skill-worktrees/design.md) | #102: stage skills work in the change's worktree |
| [`81-trigger-guard`](81-trigger-guard/design.md) | #81: notes and comments do not start claude.yml by accident |
| [`135-parallel-build`](135-parallel-build/design.md) | #135: Build runs the streams of a change folder in parallel |
| [`165-stream-worktree-gaps`](165-stream-worktree-gaps/design.md) | #165: close the stream worktree and Owns gaps left by #136 |
| [`183-gimli-plugin`](183-gimli-plugin/design.md) | #183: package Gimli as a Claude Code plugin |
| [`185-setup-worktrees-line-endings`](185-setup-worktrees-line-endings/design.md) | #185: setup ignores Build's worktrees and keeps CLAUDE.md's line endings |
| [`187-grilling-and-retro`](187-grilling-and-retro/design.md) | #187: grilling in Refine and Plan, and a retro after Merge |
| [`213-fast-setup-test`](213-fast-setup-test/design.md) | #213: a fast setup_test.sh and visible trace.sh progress |
| [`220-test-uses-ci`](220-test-uses-ci/design.md) | #220: Test and Review use CI's result for the commands CI runs |
| [`225-fewer-stops`](225-fewer-stops/design.md) | #225: stop only for decisions that are the owner's |
| [`266-tested-comment-reads`](266-tested-comment-reads/design.md) | #266: read objections and records with a tested script |
| [`294-merge-low-adr`](294-merge-low-adr/design.md) | #294: Merge asks the owner about a low-risk pull request with an ADR |
| [`215-pin-review-and-templates`](215-pin-review-and-templates/design.md) | #215: pin the review plugin and the template links in a target repository |
| [`267-local-review-at-high`](267-local-review-at-high/design.md) | #267: always add a local review at high risk |
| [`271-conflicting-pull-request`](271-conflicting-pull-request/design.md) | #271: return a pull request that conflicts with its base |
| [`291-same-command-in-ci`](291-same-command-in-ci/design.md) | #291: say when CI runs a listed test command in another form |
| [`336-refuse-skipped-stage`](336-refuse-skipped-stage/design.md) | #336: refuse a stage move that skips a stage |
| [`339-ci-systems`](339-ci-systems/design.md) | #339: let a project choose which systems its CI runs on |
| [`268-macos-when-ready`](268-macos-when-ready/design.md) | #268: run macOS CI only when it is needed |
| [`285-judge-current-text`](285-judge-current-text/design.md) | #285: judge an edited record by its current text |
| [`338-refine-unlabelled-issue`](338-refine-unlabelled-issue/design.md) | #338: let Refine start an open issue without a stage label |
