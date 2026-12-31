# Development lifecycle

Part of the [Gimli documentation](../README.md#documentation).

This document defines the Gimli development lifecycle. It is the specification
that Gimli's skills, agents, and GitHub automation implement. When tooling and
this document disagree, one of them is wrong and must be fixed.

```mermaid
flowchart LR
	idea[Idea] --> refine[Refine] --> plan[Plan] --> build[Build]
	build --> test[Test] --> evidence[Evidence] --> assess[Assess]
	assess --> aiReview[AI review]
	aiReview -->|Low or medium risk| merge[Merge, when ready]
	aiReview -->|High or critical risk| humanReview[Human review]
	humanReview --> merge
```

## Principles

- **GitHub is the system of record.** Issues are work items, pull requests are
  the unit of delivery, and comments and labels form the audit trail. Anything
  that matters is written there, not only in an agent conversation.
- **Human involvement follows risk, not ceremony.** Every change is assessed
  using `risk-assessment.md`. Low- and medium-risk changes may proceed
  autonomously; higher-risk changes are presented to a human with everything
  needed for an effective review. The skills ask only for decisions that are
  the owner's, and for `risk:low` and `risk:medium` they do not ask anyone to
  confirm Gimli's own draft
  ([SKILL-12](specs/stage-skills/spec.md#requirement-skill-12-stop-only-for-the-owners-decisions),
  [Gimli's ADR 0012](adr/0012-stop-only-for-the-owners-decisions.md)). The stage
  skills hand on to the next stage's skill
  ([Gimli's ADR 0006](adr/0006-stage-skills-hand-on.md)), so the work runs through to
  Merge without the owner invoking each stage, and stops where the tier needs
  a human. The [Review stage](#8-review) says which pull requests merge
  without one.
- **Each stage has explicit exit criteria.** A stage is complete only when its
  exit criteria are met and its artifact exists. Stages are not skipped. On
  [the short path](#the-short-path) one record is the artifact of three stages.
- **Evidence over assertion.** A claim that something works is backed by test
  output, screenshots, or logs attached to the pull request.
- **Documentation is part of the change.** A change updates the documentation
  that describes what it changes, in the same pull request. The
  [documentation rule](#documentation-rule) says what that covers and where it
  is checked.

## Stage status

Stage progress is recorded on the issue with labels of the form
`stage:<name>`, for example `stage:refine` or `stage:build`. A work item
carries exactly one stage label at any time; a [parent issue](#parent-issues)
carries none. The risk tier is recorded with `risk:<tier>`.

Change the stage with `scripts/stage.sh <issue> <stage> [note]`. It swaps the
label and posts a `Stage: <old> → <new>` comment so the transition is in the
audit trail. The script refuses a move that skips a stage unless `--skip`
asks for it. Change the tier with `scripts/risk.sh <issue> <tier> [note]`,
which does the same with a `Risk: <old> → <new>` comment. Do not edit stage
or risk labels by hand.

The scripts named `scripts/<name>.sh` in this document are the plugin's: a
skill runs them from `${CLAUDE_PLUGIN_ROOT}/scripts/`, and in Gimli's own
repository that is `scripts/` ([Gimli's ADR 0010](adr/0010-gimli-as-a-plugin.md)).

## Parent issues

One change is one issue and one pull request, however large: a large change
gets a [change folder](changes/README.md) at Plan instead of being split.
Work that is really several changes, such as a roadmap, is a **parent
issue**:

- it holds the plan of the whole, and its children are work items, linked as
  GitHub sub-issues, that each run the lifecycle;
- it carries no `stage:*` label; `scripts/stage.sh <issue> parent` removes
  one with a recorded `Stage: <old> → parent` transition;
- it is closed when every child is closed or dropped, with a comment linking
  each child.

## Parallel sessions and worktrees

Sessions on different issues run side by side, so no session may change what
another session has checked out. The rules ([Gimli's ADR
0008](adr/0008-one-change-one-worktree.md)):

- One issue has one worktree, under `.claude/worktrees/`, with the change's
  branch checked out in it. The stage skills create and use it as
  [the shared preamble](../skills/_shared/preamble.md) section 5
  describes.
- While Build runs the streams of a change folder in parallel, the change
  also gets temporary stream worktrees beside its own. They are detached, so
  they hold no branch, and Build removes them when the task ends
  ([Gimli's ADR 0009](adr/0009-parallel-streams-in-build.md)).
- Never run `git checkout` or `git switch` in a checkout another session may
  use.
- Branch from `origin/main` after `git fetch origin`, and compare with
  `origin/main`. `git fetch origin main:main` is refused while any worktree
  has `main` checked out. Update a checkout that is on `main` only with
  `git pull --ff-only` in that checkout, never from another worktree.
- After the pull request is merged, remove the worktree and the branch, but
  only once the branch tip equals the merged pull request's head commit.
  `/gimli:merge` does this after a merge it made, without force, and only when
  nothing can be lost
  ([SKILL-8.12](specs/stage-skills/spec.md#scenario-skill-812-cleanup-after-a-merge)):
  ignored dependency, build and cache folders do not keep the worktree; any
  other ignored folder, an ignored single file, such as `.env`, or another
  worktree inside it does. Otherwise it leaves both and its report says why.
  On Windows a process that has the worktree as its working directory can keep
  the emptied folder: the branch is removed all the same, and the report names
  the folder.
- Each worktree needs its own dependency install, for a project that has one.
  A test suite sensitive to CPU contention, such as a browser end-to-end
  suite, may need to run in one session at a time.

## Documentation rule

Documentation is the specification, so a change that alters what a document
describes updates that document in the same pull request. Documentation means
everything that describes behaviour:

- every document under `docs/`, including the three layers of the
  [documentation model](documentation-model.md): the capability specs in
  `docs/specs/`, the architecture in `docs/architecture/`, and the
  architecture decision records in `docs/adr/`;
- `README.md`: its stage, status and documentation map tables, and the
  colours of its lifecycle diagram, which show who carries out each stage;
- `scripts/README.md`, when a script's behaviour changes;
- the skill files under `skills/`, when a stage's procedure changes;
- the issue and pull request templates under `.github/`;
- the Repository layout section of `CLAUDE.md`.

Where a new document goes, which index lists it, and whether the documentation
map in `README.md` lists it are set in
[where a new document goes](documentation-model.md#where-a-new-document-goes).

The rule is applied at three stages:

- **Plan** names the documents the change updates, or says
  `None, because <reason>`.
- **Evidence** lists the documents updated in the pull request's
  Documentation section, or says `None, because <reason>`. An empty section,
  or a bare `None`, does not meet the Evidence exit criteria.
- **Review** checks the Documentation section against the diff: every
  behaviour the diff changes is reflected in a listed document.

The skills, the pull request template and `CLAUDE.md` refer to this section
rather than repeating the list.

## Stages

### 1. Idea

A need, bug, or improvement is captured as a GitHub issue using the work item
template.

| | |
|---|---|
| Entry | Someone has something they want changed. |
| Artifact | A GitHub issue created from the work item template. |
| Exit | The issue exists with at least a title and a goal statement. Fields may be incomplete. |
| Label | `stage:refine` is applied on creation. An older work item without it gets it when an interactive `/gimli:refine` starts on it. |

### 2. Refine

The issue is clarified interactively until it is sufficiently defined to plan.
Gimli asks questions, proposes wording, and updates the issue body.
It asks by the [grilling method](../skills/_shared/grilling.md)
([SKILL-11](specs/stage-skills/spec.md#requirement-skill-11-ask-by-the-grilling-method)),
and only for decisions that are the owner's; the others it takes itself and
lists with the reason under `Decided without asking` at the end of the issue
body. With a preliminary tier of Low or Medium it then writes the body without
asking for confirmation; at High or Critical it asks first
([SKILL-12](specs/stage-skills/spec.md#requirement-skill-12-stop-only-for-the-owners-decisions)).
Splitting an issue is always the owner's decision.
An issue labelled `lesson` is triaged first: see
[After Merge: retro](#after-merge-retro).

| | |
|---|---|
| Entry | Issue exists with `stage:refine`. |
| Activity | Clarify goal, scope (in and out), requirements, acceptance criteria, technical considerations, and expected test evidence. If the issue is really several changes, split it into children of a [parent issue](#parent-issues); a single large change stays one issue. |
| Artifact | Updated issue body with all template sections filled. |
| Exit | Acceptance criteria are specific and testable. Expected test evidence is named. Scope boundaries are stated. A preliminary risk tier is proposed. |
| Label | `stage:plan` |

### 3. Plan

An implementation plan is produced and recorded on the issue.

| | |
|---|---|
| Entry | Issue has `stage:plan`. |
| Activity | Inspect the codebase, identify affected files and components, decide on approach, list steps, identify tests to add or change, identify the documentation to update under the [documentation rule](#documentation-rule), decide whether the change needs an architecture decision record under [`adr/README.md`](adr/README.md#when-to-write-an-adr), decide whether it gets a [change folder](changes/README.md#when-a-change-gets-a-folder), confirm or revise the risk tier, never lowering one a person set: a lower score is recorded as a proposal; after the owner lowers a tier, the floor is the higher of the current label and the highest tier since that lowering, that one included ([SKILL-12.6](specs/stage-skills/spec.md#scenario-skill-126-a-raise-after-the-owner-lowered-the-tier)). Find what would stop or slow Test later ([SKILL-13](specs/stage-skills/spec.md#requirement-skill-13-plan-checks-what-later-stages-need)). When the change adds or changes a check that must block something, such as a build gate, a permission check or a validation, list the ways to make it pass without checking: settings, environment variables, config files, missing data and unusual input. When only a person can judge an acceptance criterion, such as how something looks, sounds or feels in use, plan a rough trial of it for Build to make first, with the question the person is asked. Open decisions that are the owner's are asked by the same [grilling method](../skills/_shared/grilling.md); the others are listed in the plan under `Decided without asking`. An interactive run publishes a `risk:low` or `risk:medium` plan without asking for confirmation, and asks first for `risk:high` and above ([SKILL-12](specs/stage-skills/spec.md#requirement-skill-12-stop-only-for-the-owners-decisions)). For a change with a folder, write the folder and, when an interactive run publishes the plan, create the branch, commit the folder and open the draft pull request before posting the plan comment. |
| Artifact | A plan posted as an issue comment, headed `## Plan`. For a change with a folder, the comment links to the folder on the change branch, and to where it lands on `main` at merge, and holds the Tests table and the risk assessment; the folder holds the rest. A comment headed `## Plan: draft` is an unconfirmed draft from a non-interactive run and `## Plan: not ready` records that the Refine exit criteria were not met; neither is the Plan artifact. |
| Exit | The plan, in the comment or in the comment and its change folder, lists concrete steps (the tasks, for a folder), files or areas affected, the documents the change updates under the documentation rule or `None, because <reason>`, including a new architecture decision record when [`adr/README.md`](adr/README.md#when-to-write-an-adr) calls for one, the tests that will prove each acceptance criterion, for a blocking check a test or an accepted limit for each way around it, and the assessed risk tier with reasoning. For `risk:high` and above, an owner, member or collaborator has acknowledged the plan before Build starts, with a reaction other than thumbs-down or confused, or a comment that does not object, ask for a change or ask a question, and no thumbs-down or objection by one of them stands ([SKILL-14.7](specs/stage-skills/spec.md#scenario-skill-147-who-acknowledges-a-plan)). |
| Label | `risk:<tier>` applied with `scripts/risk.sh`. `stage:build` for low and medium. High and critical stay at `stage:plan` until the plan is acknowledged; the next interactive `/gimli:plan <issue>` then finds the acknowledgement and moves the issue to Build. |

A small documentation-only change at `risk:low` gets a brief plan, as
[the short path](#the-short-path) says.

### 4. Build

The change is implemented on a branch.

| | |
|---|---|
| Entry | Issue has `stage:build`. |
| Activity | Create a branch named per `CLAUDE.md` conventions in its own worktree ([Parallel sessions and worktrees](#parallel-sessions-and-worktrees)), or, for a change with a folder, continue on the branch and draft pull request Plan opened. When the plan has a trial, make it before anything else, uncommitted, and go on only after the person's answer is recorded in a `## Build: trial` comment; a non-interactive run stops there. Implement following the plan; with a change folder, follow `tasks.md` in dependency order, running ready tasks of different streams in parallel, each in its own temporary stream worktree when they run together; hand each task to the agent, model and effort the [task routing spec](specs/task-routing/spec.md) gives and commit its work, set each task's status in the commit that completes it, and apply each spec delta to its living spec. Add or update tests. Commit in logical steps. Deviations from the plan and deferred steps are noted as issue comments headed `## Build: deviation`. For an issue that carries `risk:low` or `risk:medium`, `/gimli:build` pushes and opens or updates the draft pull request without asking, interactive or not. For any other issue it stops for confirmation before anything is pushed, and a non-interactive run refuses ([SKILL-12](specs/stage-skills/spec.md#requirement-skill-12-stop-only-for-the-owners-decisions)). |
| Artifact | A branch with commits, and a draft pull request referencing the issue, opened by Build or, for a change with a folder, by Plan. |
| Exit | All planned steps are implemented or explicitly deferred with a reason recorded on the issue. The draft pull request exists. |
| Label | `stage:test` |

### 5. Test

Automated tests are run against the change.

| | |
|---|---|
| Entry | Draft pull request exists with `stage:test`. A pull request that conflicts with its base goes back to Build first, with the files in the note ([SKILL-3.14](specs/stage-skills/spec.md#scenario-skill-314-test-finds-a-conflict-with-the-base)). |
| Activity | Prove every test command: by CI where CI runs it, and by a local run otherwise ([SKILL-3](specs/stage-skills/spec.md#requirement-skill-3-test), [Gimli's ADR 0013](adr/0013-ci-proves-what-ci-runs.md)). The project's test commands are the ones listed under `## Testing` in its `CLAUDE.md`; CI means every check on the pull request's head commit except the AI review. `scripts/trace.sh`, in CI or locally, runs every test, but for [a partial run](#5-test) in Gimli's own CI, and reports each spec scenario as tested, evidenced, not yet, failing or uncovered ([traceability spec](specs/traceability/spec.md)). Run any manual or exploratory checks the plan called for. Capture the output in a `## Test` comment on the pull request. Fix failures and return to Build if the fix is non-trivial. A fix is trivial, and made in place, when it touches only files the change already touches and changes no spec, plan, acceptance criterion or test expectation; it is recorded as a `## Build: deviation` comment. Any other fix returns to Build. Two failed attempts at the same check stop the stage. |
| Artifact | Green CI on the pull request, and the `## Test` comment. |
| Exit | CI is green ([a check that never ran](#5-test) aside), or, for a project's setup change only, the project has no CI yet, the full local test output is in the `## Test` comment with a `Setup-change exception:` line, and an open issue to add CI is linked; the exception is used once per repository. Every test command passed, in CI or in a local run. `scripts/trace.sh` exits 0, in CI or locally: no scenario is uncovered or failing, every test file exits 0, and every scenario heading is well formed with its own ID. Every acceptance criterion has at least one test or check that exercises it. |
| Label | `stage:evidence` |

`/gimli:test <issue>` does this stage; what it does is in
[SKILL-3](specs/stage-skills/spec.md#requirement-skill-3-test). For a small
documentation-only change at `risk:low` it also does Evidence and Assess, as
[the short path](#the-short-path) says.

**A partial run.** A part of a test command proves nothing about the whole, with
one exception. In Gimli's own CI, a pull request whose every file qualifies as
documentation ([`short-path.sh`](../scripts/README.md#short-pathsh)), whatever its
tier, runs only the tests that read documents
([`trace.sh`](../scripts/README.md#tracesh)). That run counts as the listed
`scripts/trace.sh`, and nothing runs locally
([SKILL-15.11](specs/stage-skills/spec.md#scenario-skill-1511-a-partial-run-proves-the-command)).
A scenario that only the other tests check is then `not-run`, which is neither
uncovered nor failing. The run on `main` after the merge runs every test.

A project's CI may leave a job out while the pull request is a draft. Test
does not wait for that job
([SKILL-3.17](specs/stage-skills/spec.md#scenario-skill-317-test-passes-on-a-draft-without-every-system));
[Review's exit criteria](#8-review) ask for the run that marking the pull
request ready starts. In Gimli's own CI that run leaves out a system that
already passed on the head commit
([`ci-systems.sh`](../scripts/README.md#ci-systemssh)), and that earlier pass
counts.

A CI job that was cancelled before it ran a step has tested nothing. Test and
Review re-run it, once per run on a head commit, and never re-run a job that
failed
([SKILL-3.13](specs/stage-skills/spec.md#scenario-skill-313-a-ci-job-that-never-started),
[SKILL-7.15](specs/stage-skills/spec.md#scenario-skill-715-review-waits-for-the-run-that-marking-ready-starts)).

**A check that never ran.** After that re-run a job can again get no machine.
When such a check **never ran**, as
[SKILL-3.18](specs/stage-skills/spec.md#scenario-skill-318-a-ci-job-that-never-ran-also-after-its-re-run)
defines it, it does not count against green CI or green checks, wherever this
document asks for them
([Gimli's ADR 0016](adr/0016-a-check-that-never-ran.md)). Test and Review go on
and name it, and a test command that only its job runs is run locally. Evidence
names it under Known limitations. Merge treats it as
[its stage](#9-merge) says.

### 6. Evidence

The pull request is completed with everything a reviewer needs.

| | |
|---|---|
| Entry | `stage:evidence`. A pull request that conflicts with its base goes back to Build first ([SKILL-4.5](specs/stage-skills/spec.md#scenario-skill-45-evidence-finds-a-conflict-with-the-base)). |
| Activity | Fill the pull request template: summary, linked issue, acceptance criteria and evidence (one row per criterion, keyed by the criterion's `AC<n>` identifier), documentation (the documents updated, starting from the plan's list), test output, including the `scripts/trace.sh` lines for the scenarios the change touches, or screenshots, known limitations, deviations from plan (summarising the deviation comments on the issue). Images are committed to `docs/changes/<n>-<slug>/evidence/`, or `docs/evidence/<n>/` for a change without a change folder, and linked by commit SHA with `?raw=true`, because `gh` cannot attach images. Leave the Risk assessment section for the Assess stage. |
| Artifact | A complete pull request body following `.github/PULL_REQUEST_TEMPLATE.md`. |
| Exit | Each acceptance criterion has a stated evidence item. The Documentation section lists the documents updated, or `None, because <reason>`; an empty section or a bare `None` does not meet this criterion (see the [documentation rule](#documentation-rule)). The pull request is marked ready for review, which starts the AI review workflow (see Review); it runs while Assess is under way. |
| Label | `stage:assess` |

`/gimli:evidence <issue>` does this stage; what it does is in
[SKILL-4](specs/stage-skills/spec.md#requirement-skill-4-evidence). On
[the short path](#the-short-path) `/gimli:test` has done it.

### 7. Assess

The final risk tier is determined and the review path is chosen.

| | |
|---|---|
| Entry | Pull request is ready for review with `stage:assess`. |
| Activity | Re-evaluate risk against `risk-assessment.md` using the actual diff, not the plan. Compare with the tier set at Plan. Fill the Risk assessment section of the pull request body with the tier and justification; if the tier changed, explain what changed. |
| Artifact | `risk:<tier>` label on the pull request, set with `scripts/risk.sh <pr> <tier>`, and a completed Risk assessment section in the pull request body. |
| Exit | Risk tier is final and the review path is selected. |
| Label | `stage:review` |

`/gimli:assess <issue>` does this stage
([SKILL-5](specs/stage-skills/spec.md#requirement-skill-5-assess)). Plan
labelled the issue; `/gimli:assess` labels the pull request with
`scripts/risk.sh <pr>`. It never goes below the highest label of the issue and the
pull request, whoever set it: a lower score is recorded as a proposal for the owner.
On [the short path](#the-short-path) `/gimli:test` has done this stage.

### 8. Review

The change is reviewed by the path the risk tier requires.

| Tier | Review path |
|---|---|
| `risk:low` | AI review, green checks and no open objection. A human may review but is not required, unless the pull request adds an ADR. |
| `risk:medium` | AI review plus a local review of the whole diff, also when the workflow's review found nothing ([SKILL-7.17](specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk)), green checks and no open objection. A human may review but is not required, unless the pull request adds an ADR. |
| `risk:high` | AI review plus human approval from the owner. The workflow's review is followed by a local review of the whole diff, also when it found nothing ([SKILL-7.14](specs/stage-skills/spec.md#scenario-skill-714-a-clean-workflow-review-at-high-risk)). The reviewer confirms evidence against acceptance criteria. |
| `risk:critical` | As high, the local review included, plus a second human approval. With one maintainer this cannot be met today. |

| | |
|---|---|
| Entry | `stage:review`. A pull request that conflicts with its base goes back to Build first, and that return is not one of the two counted below ([SKILL-7.13](specs/stage-skills/spec.md#scenario-skill-713-review-finds-a-conflict-with-the-base)). |
| Activity | AI review runs on every pull request (see below). Findings are addressed or explicitly dismissed with a reason in a `## AI review` comment, posted by whoever does Review. Review, fix and review again without asking the owner, other than about a finding outside this repository (below), stopping at the first round that finds nothing important, and after at most two rounds for `risk:low` (a full review and a pass over the fixes), three for `risk:medium` and five for `risk:high` and `risk:critical`. At `risk:medium`, `risk:high` and `risk:critical` the workflow's review is followed by a local review of the whole diff, also when it found nothing ([SKILL-7.14](specs/stage-skills/spec.md#scenario-skill-714-a-clean-workflow-review-at-high-risk), [SKILL-7.17](specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk)). Important findings left at the cap go to one follow-up issue linked from the `## AI review` comment; nits are fixed or dismissed with a reason. A fix within the change is made in Review. An important finding whose fix is not within it returns to Build, unless it is accepted as outside this repository; a nit whose fix is not within it is dismissed. Outside this repository is an important finding that is right, in a file that another repository writes (Gimli's setup, a vendored copy, a generated file) and about lines that are as that repository writes them, where a fix here would be overwritten or break an acceptance criterion; a finding this repository can fix, however hard, is not one, and in doubt it is not. Only the owner accepts it, one finding at a time, and only with an open issue where it is fixed; the `## AI review` comment then records it as accepted, and no answer is a no ([SKILL-7.18](specs/stage-skills/spec.md#scenario-skill-718-the-owner-accepts-a-finding-that-only-another-repository-can-fix)). A run without a person, or with one who has no admin permission on the repository, accepts nothing and posts `## Review: blocked` ([SKILL-7.19](specs/stage-skills/spec.md#scenario-skill-719-such-a-finding-without-a-person)). A finding that shows an earlier fix left a case of the same rule wrong or uncovered is marked as a gap in that fix, and its own fix restates the rule as a whole instead of adding an exception: first as a rule without exceptions that fails safe, with an exception only where a case that really occurs needs one, and the record says which it became and why. CI proves the test commands it runs on such a fix after the push ([Gimli's ADR 0013](adr/0013-ci-proves-what-ci-runs.md)), so a fix that then fails in CI returns to Build. After two returns to Build since the last `## AI review`, one that leaves a finding open as outside this repository aside, Review stops and waits for the owner instead of returning a third time. The Documentation section is checked against the diff: every behaviour the diff changes is reflected in a listed document. Human review as required by tier. |
| Artifact | A `## AI review` comment resolving every AI review finding, the `Human approval:` comment where the tier requires one, and resolved review threads on the pull request. |
| Exit | An AI review that is present, complete, and current (see below) exists, and its findings are fixed or dismissed in the `## AI review` comment, or accepted there by the owner as outside this repository (see Activity), or, at the round cap, moved to the follow-up issue it links. At `risk:medium`, `risk:high` and `risk:critical` a local review of the whole diff is among them. Every required human approval is recorded in a `Human approval:` comment (see below), in Review or, by `/gimli:merge`, at Merge before merging. The Documentation section matches the diff. All review threads are resolved. CI is green, [a check that never ran](#5-test) aside. Where a CI workflow of the project, the AI review aside, listens for `ready_for_review`, CI has also started on the head commit since the pull request was last marked ready, and every such run has finished with all its jobs there, since until then green checks can be the draft's or not yet all there ([SKILL-7.15](specs/stage-skills/spec.md#scenario-skill-715-review-waits-for-the-run-that-marking-ready-starts)); [`ci.sh`](../scripts/README.md#cish) says whether it has. |
| Label | `stage:merge` |

**Human approval.** For `risk:high` and higher, and for a pull request that
adds an ADR, human approval is the
owner's instruction to merge. It is not a GitHub review approval: GitHub never
counts the author's own approval, and the owner authors every pull request.
Whoever merges records the instruction in a pull request comment before
merging:

```text
Human approval: <owner> instructed the merge on <date>.
```

Claude merges such a pull request only on the owner's explicit instruction in
that session.

**Standing approval.** Any other `risk:medium` pull request merges on the
project's rule, not on an instruction
([Gimli's ADR 0012](adr/0012-stop-only-for-the-owners-decisions.md)). `/gimli:merge`
records that in a pull request comment before merging, and never writes a
`Human approval:` comment for it:

```text
Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<date>).
```

**Whose comments count.** A comment counts as a plan, a Test result, a short
path record, an AI review, a stage note or an approval only when someone with a
role in the repository wrote it: an owner, member or collaborator. The stages read
comments with [`comments.sh`](../scripts/README.md#commentssh), which holds
the exact rules, and judge only what the words mean
([Gimli's ADR 0014](adr/0014-scripts-decide-skills-judge.md)).

**Open objection.** A merge without the owner's instruction, at `risk:low` or
`risk:medium`, waits while a person's objection is open. A comment or review
on the issue or the pull request, replies in review threads included, made or
edited since the move to Plan, is one when it objects, asks for a change or
asks a question, and nothing settles it. So is a thumbs-down that stands on
the plan, the issue or the pull request. A bot's text never objects. A
skill's comment that was edited is judged by the text it has now, as
[an edited record](../skills/_shared/preamble.md#10-an-edited-record) says.
Dismissing a review, a later approval by its author, or resolving the thread a
comment opened can settle one without a reply, as
[`comments.sh`](../scripts/README.md#commentssh) says. Otherwise only the
person who objected, or someone with a role, can settle one. In doubt, Merge
waits.

When Review has handled a person's request in a thread Claude started, it
replies there with `## Review: answered` and what it did, and resolves the
thread
([SKILL-7.11](specs/stage-skills/spec.md#scenario-skill-711-review-answers-a-request-in-claudes-thread)).

**What GitHub enforces.** The ruleset `protect-main` (see
`repository-settings.md`) makes changes reach `main` only through a pull
request, blocks force pushes and deletion of `main`, allows only squash merge,
and has no bypass for anyone, including the owner and the Claude GitHub App.
Everything else in the Review exit criteria, including the AI review, human
approval, resolved threads and green CI, is a process rule: GitHub does not
check it, and Claude runs with the owner's admin credentials, which could
change or remove the ruleset itself. Claude does not change the ruleset or the
merge settings unless the owner asks in that session.

**The AI review.** `.github/workflows/claude-code-review.yml` runs the
`code-review` plugin on GitHub when a pull request is marked ready and posts
its findings as the Claude GitHub App. It reviews a pull request only once: it
skips any pull request that already has a Claude comment, or one it judges
trivial. `/code-review <pr>` in Claude Code is the local review. How the workflow behaves, when it skips,
and how to ask Claude on a pull request with a mention are in
[`ai-review.md`](ai-review.md).

**Present, complete, current.** Review needs an AI review that ran, finished,
and covers the diff being merged. The workflow's review counts only when a
Claude comment, inline or summary, was posted on the pull request after its
head commit. It does not count when it skipped (for example because an
`@claude` reply already counts as a Claude comment), when its run finished
without posting anything because the plugin judged the change trivial, when
its run is held as `action_required` after a commit by the `claude.yml`
workflow, when its run was cancelled or failed, or when commits landed after
it, including after a return to Build or commits by `@claude`. In any of
those cases, run `/code-review <pr>` in Claude Code on the final diff and
resolve its findings in the `## AI review` comment as well.

`/gimli:review <issue>` does this stage
([SKILL-7](specs/stage-skills/spec.md#requirement-skill-7-review)). It uses
the workflow's review when it is present, complete and current, and the local
review otherwise; at `risk:medium`, `risk:high` and `risk:critical` always the local review too
([SKILL-7.17](specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk)).
Only `risk:low` can finish on the workflow's review alone.
It never merges
([Gimli's ADR 0007](adr/0007-tiered-review-and-low-risk-merge.md)).
A change that rests on a short path record must still qualify when Review
starts and when it finishes; otherwise it goes back to Test
([the short path](#the-short-path)).

### 9. Merge

The change is merged and the issue is closed.

| | |
|---|---|
| Entry | `stage:merge`. |
| Activity | First post the comment the tier needs, `Human approval:` (if Review has not) or `Standing approval:`, as [Review](#8-review) says. If the pull request adds an ADR whose number `main` has taken since, renumber it as [`adr/README.md`](adr/README.md#numbering) says, which means a return to Build. Squash merge, the only method the repository allows. `/gimli:merge` merges `risk:low` and `risk:medium` pull requests with no human step, except one that adds an ADR: its number is checked against `main` at merge, and it is merged only on the owner's instruction. Then run `scripts/stage.sh <issue> close "Merged in #<pr>"`: it removes the stage label and records the transition whether or not GitHub already closed the issue through a closing keyword. The head branch is deleted automatically on GitHub; the change's worktree and local branch are removed as [Parallel sessions and worktrees](#parallel-sessions-and-worktrees) says. |
| Artifact | Squash commit on `main`; closed issue. |
| Exit | Change is on `main`. Issue is closed. |
| Label | None; the issue is closed. |

`/gimli:merge <issue>` does this stage
([SKILL-8](specs/stage-skills/spec.md#requirement-skill-8-merge)). It checks
the Review exit criteria itself, with
[`merge-check.sh`](../scripts/README.md#merge-checksh), and once more right
before the merge: the `risk:*` label, a `## AI review` comment
newer than the head commit with a line `Head: <sha>` that names it in full, green
CI and resolved threads, and that a change which rests on a short path record still
qualifies for [the short path](#the-short-path). The objections are read last, just before the merge. For CI
this includes the run since the pull request was marked ready: without one, or
when it cannot read whether there is one, it merges nothing
([SKILL-8.17](specs/stage-skills/spec.md#scenario-skill-817-no-ci-run-since-the-pull-request-became-ready)).
It returns a pull request whose ADR number `main` has taken to Build. It merges `risk:low` with
no question unless it adds an ADR or an objection is open, and `risk:medium`
likewise, recording the `Standing approval:` comment first. It merges
`risk:high`, and a pull request that adds an ADR, only on the owner's
instruction in an interactive session, recording the `Human approval:`
comment first, and never merges `risk:critical`
([Gimli's ADR 0007](adr/0007-tiered-review-and-low-risk-merge.md),
[Gimli's ADR 0012](adr/0012-stop-only-for-the-owners-decisions.md)). When Claude
Code's permission mode refuses the merge, it waits for the owner
([unattended merges in auto mode](installing.md#unattended-merges-in-auto-mode)).

[A check that never ran](#5-test) does not change which tiers Merge merges.
Where Merge asks the owner, the question names the check
([SKILL-8.20](specs/stage-skills/spec.md#scenario-skill-820-merge-with-a-check-that-never-ran)),
and each finding that the owner accepted in Review
([SKILL-8.4](specs/stage-skills/spec.md#scenario-skill-84-high-or-an-adr-at-low-or-medium-interactive)).
The note that closes the stage then also says what became of the missing result
([SKILL-8.21](specs/stage-skills/spec.md#scenario-skill-821-the-missing-result-after-the-merge),
[Gimli's ADR 0016](adr/0016-a-check-that-never-ran.md)).
Merge never changes the local checkout's branch. After a merge it
made, it hands on to `/gimli:retro`, which is not a stage (below).

## The short path

A small change to documentation only goes through every stage with fewer records
([SKILL-15](specs/stage-skills/spec.md#requirement-skill-15-the-short-path),
[Gimli's ADR 0017](adr/0017-one-record-on-the-short-path.md)).

**Which changes take it.** Those for which all of this holds. In doubt a change
takes the full path.

- Every file the change adds, edits, renames or removes is a document that defines
  no behaviour. `scripts/short-path.sh` decides that;
  [its section](../scripts/README.md#short-pathsh) says what qualifies.
- The issue is `risk:low`, no higher tier is on the pull request, and the diff
  scores Low on every dimension of [`risk-assessment.md`](risk-assessment.md).
- CI is green and covers every test command, so nothing has to run locally.
- Every acceptance criterion has evidence, and none of it is an image, which would
  need a commit.

Plan goes by the files it expects to change. Test decides, on the diff, before it
writes anything.

**What is combined.**

| Stage | On the short path |
|---|---|
| Plan | The `## Plan` comment is brief: it has a line `Short path: <n> documents`, and gives the tier with one sentence instead of the table of dimensions. The rest of the plan stays, the Tests table included. |
| Test, Evidence, Assess | One run of `/gimli:test` does all three. It posts one `## Short path` record on the pull request, with the tested head, each command and check, the evidence per criterion, the documents changed, known limitations, deviations and the reason for the tier. It links the record from the pull request body, labels the pull request, marks it ready, makes the three stage moves and hands on to `/gimli:review`. |

**What stays.** Refine, Build, Review and Merge are as always, and so are:

- every stage move, in order, with its `Stage:` comment;
- the exit criteria of every stage. Where they ask for the `## Test` comment or a
  filled section of the pull request body, the record stands in for it;
- the AI review, the check for open objections and the merge check.

**A run that stopped.** When `/gimli:test` stops after it posted the record, run
`/gimli:test <issue>` again, also when the issue is already at `stage:evidence` or
`stage:assess`. It takes the issue back to Test and judges the change anew. It never uses
the record of an earlier run, since the issue can have other criteria by then: it writes a
new one, which is then the newest and the one the pull request body links, or takes the
full path when the change no longer qualifies. An unattended run that is repeated while
nobody commented on the pull request and no commit was added writes nothing
([SKILL-6.2](specs/stage-skills/spec.md#scenario-skill-62-repeated-blocked-run)).
`/gimli:evidence` does not finish a short path.

**Back to the full path.**

- When Test finds that one of the conditions does not hold, it goes on with the full
  path, and that run has written nothing of the short path.
- Test reads the tier of the issue and the pull request again just before it labels the
  pull request. When either was raised since, it leaves that tier and goes on with the
  full path
  ([SKILL-15.12](specs/stage-skills/spec.md#scenario-skill-1512-a-raise-during-the-run)).
- After the record, the files or the tier can change. Review asks about both again when
  it starts, before any round, and once more before it finishes. It moves a change that no
  longer qualifies back to Test
  ([SKILL-15.8](specs/stage-skills/spec.md#scenario-skill-158-review-sends-it-back-to-test)).
  That is no return to Build, so it is not one of the two that Review counts. When that
  Review had already moved findings to a follow-up issue, its note names the issue, and
  the next Review adds to it instead of creating a second one, while it is still at
  `stage:refine`. The merge check asks too; Merge then merges nothing and its
  `## Merge: blocked` comment names the way back to Test.
- `/gimli:test` then takes the full path, and its `## Test` comment replaces the short
  path record. A raised tier stays: [Assess](#7-assess) never goes below it.
- A later commit alone, such as a fix made in Review, needs no new record while the
  change still qualifies: CI and the AI review cover the new head.

## After Merge: retro

`/gimli:retro <issue>` reviews a merged change and proposes what to learn from
it. It is not a stage: it has no stage label, and it only checks that the
issue is closed by a merged pull request. Its rules are in the
[retro spec](specs/retro/spec.md) and
[Gimli's ADR 0011](adr/0011-retro-after-merge.md); the hand-on from Merge is in
[SKILL-8](specs/stage-skills/spec.md#requirement-skill-8-merge).

- Unattended, it posts one `## Retro` comment and files nothing. Interactively,
  it files each confirmed proposal as a work item labelled `lesson`.
- A lesson for Gimli itself is filed in `schalkje/Gimli` and is a candidate,
  not a decision. Refine on a `lesson` issue first asks whether it elevates the
  framework: true to the vision and general beyond the repository it came from.
  It does not ask when the person running Refine filed the lesson, because they
  accepted it by filing it. A declined lesson is closed as not planned with the reason, and its stage
  closed with `scripts/stage.sh <issue> close`
  ([RETRO-6](specs/retro/spec.md#requirement-retro-6-a-lesson-is-a-candidate)).
- `/gimli:retro range` reviews the issues merged since the last
  `## Retro: range` comment.

## Returning to an earlier stage

Any stage may send work back to an earlier one. When that happens:

1. Run `scripts/stage.sh <issue> <stage> "<reason>"`. It posts the comment and
   moves the label, and reopens the issue if it was closed.
2. Continue from that stage's entry criteria.

Common returns: Plan reveals the issue is underspecified (back to Refine);
Test reveals a design problem (back to Plan); Review requests changes
(back to Build), or finds that a change left [the short path](#the-short-path)
(back to Test).

## What is not yet automated

This document describes the target process. Every stage has a skill, a
workflow or, for Idea, an issue template; a person can still carry out any
stage interactively with Claude Code, using `scripts/stage.sh` for
transitions. The skills hand on to each other
([Gimli's ADR 0006](adr/0006-stage-skills-hand-on.md)).

| Stage | Implementation |
|---|---|
| Idea | Issue template `.github/ISSUE_TEMPLATE/work-item.yml` |
| Refine | `/gimli:refine <issue>` skill in `skills/refine/` |
| Plan | `/gimli:plan <issue>` skill in `skills/plan/` |
| Build | `/gimli:build <issue>` skill in `skills/build/` |
| Test | `/gimli:test <issue>` skill in `skills/test/`; on [the short path](#the-short-path) it does Evidence and Assess too |
| Evidence | `/gimli:evidence <issue>` skill in `skills/evidence/`, filling the pull request template `.github/PULL_REQUEST_TEMPLATE.md` |
| Assess | `/gimli:assess <issue>` skill in `skills/assess/` |
| Review | `/gimli:review <issue>` skill in `skills/review/`. The AI review workflow `.github/workflows/claude-code-review.yml` still runs when the pull request is marked ready; `/gimli:review` runs the local `/code-review <pr>` when that review does not count, and from `risk:medium` up always. See [`ai-review.md`](ai-review.md) |
| Merge | `/gimli:merge <issue>` skill in `skills/merge/` |
| (not a stage) | `/gimli:retro <issue>` skill in `skills/retro/`, run after Merge; see [After Merge: retro](#after-merge-retro) |

The skills ship in the `gimli` plugin, with `/gimli:setup`, which sets a
repository up ([installing Gimli](installing.md)).
