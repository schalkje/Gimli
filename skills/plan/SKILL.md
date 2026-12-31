---
name: plan
description: Run the Plan stage of the Gimli lifecycle on a GitHub issue. Started by the user, or by /gimli:refine handing on after it moves the issue to Plan. Checks the issue is ready, inspects the codebase, drafts an implementation plan with a risk tier (for a large change, as a change folder), posts it on the issue (at risk:low or risk:medium without a question, at risk:high or risk:critical once the user confirms; for a change folder, after committing the folder and opening the draft pull request), applies the risk label, moves the issue to Build and hands on to /gimli:build; a risk:high or risk:critical plan waits for a human to acknowledge it.
argument-hint: <issue-number>
---

# /gimli:plan $ARGUMENTS

You are running the **Plan** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. The exit criteria
come from the Plan stage there and the risk scoring from
`${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md`. Read both before you start; do not work from memory
of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:plan`;
- comment headings a non-interactive run may post: `## Plan: draft` and
  `## Plan: not ready`. A non-interactive run never posts a `## Plan`
  comment.

Read what earlier runs and Refine left with `comments.sh`
(`${CLAUDE_PLUGIN_ROOT}/scripts/README.md`, section `comments.sh`), which
counts only what someone with a role in the repository wrote. Run each as a
command of its own; they can run side by side:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <n> "## Plan"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Plan:"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Refine: proposals"
```

`newest` exits 1 when there is no plan; `all` ends with `complete`. Any other
exit status but 0 is a failed read: say so and stop, never treat it as none.

Classify the most recent comments from this skill:

- `## Plan: draft` from a previous non-interactive run: start from it.
- `## Plan: not ready`: the issue was already found unplannable. The
  preamble's duplicate guard decides in step 1 whether to say so again.
- `## Plan` (a posted plan) with the issue still at `stage:plan`: this is
  either a high or critical plan waiting for acknowledgement, or an issue
  returned to Plan from a later stage. If a `Stage: … → plan` comment is
  newer than the newest `## Plan`, the issue was returned with a reason:
  start from the existing plan and produce a superseding one. Keep the
  heading exactly `## Plan` and say on the line after it which comment it
  supersedes, so `/gimli:build` still recognises the plan. If the plan's tier is
  low or medium, step 5's transition failed after the plan was posted: run
  that transition and hand on as step 5 says, without re-planning. Otherwise
  read the acknowledgement (below). It has three outcomes: held back,
  acknowledged, or neither. With neither, do not re-plan: say the plan is
  waiting for a human to acknowledge it, start nothing, and stop.

  **The acknowledgement** of the newest plan is read with:

  ```sh
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" acknowledged <n>
  ```

  It prints one `acknowledged` line per acknowledgement by someone with a
  role, reactions first, then one `thumbs-down` line per thumbs-down by such a
  person that stands on the plan. Exit 1: there are no lines, so neither. Any other status but 0 is a
  failed read: say so and stop. Judge the `body` of each comment: one that
  objects, asks for a change or asks a question is no acknowledgement. A line
  with `"by":"reaction"` always is one.

  **Held back,** which goes before acknowledged: a `thumbs-down` line is there,
  or such a comment is not settled by a later one, whoever else acknowledged
  the plan. Name it. Non-interactive:
  start nothing and stop. Interactive: draft a superseding plan as above, which
  makes the change asked for or answers the question, and go on with step 1.
  When nothing says what to change, as with only a thumbs-down, ask the user
  first. The new plan needs its own acknowledgement.

  **Acknowledged, interactive session:** do not draft a new plan. Take the
  first line left and run, with `<login>` its `login`, `<reaction or comment>`
  its `by` and `<date>` the `YYYY-MM-DD` of its `created`:

  ```sh
  "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build "Plan acknowledged by <login> (<reaction or comment>, <date>)."
  ```

  Then, if it posted the `Stage: plan → build` comment, hand on: tell the user in a sentence what was finished and what comes next, then invoke the
  Skill tool with skill `gimli:build` and arguments `<n>`, the number alone, and
  go to the report (step 6). Exactly one such comment is posted, however many
  reactions and comments there are.

  **Acknowledged, non-interactive session:** a non-interactive run never
  moves the stage (it writes only the headings the preamble above lists), so
  it makes no transition and starts nothing: report that the plan is
  acknowledged and that an interactive `/gimli:plan <n>` moves it to Build.

The `Stage: refine → plan` note and any `## Refine: proposals` comment may
carry decisions the body summarises.

## 1. Check the Refine exit criteria

Before planning, confirm the body is plannable:

- the `### Acceptance criteria` section has one or more `AC<n>:` lines;
- each criterion is specific enough that you can name a test or check that
  would prove it;
- scope states what is in and what is out;
- expected test evidence is named;
- a preliminary risk tier is proposed: Low, Medium, High, or Critical.
  `Unknown` is the form default, not a tier.

If any of these fail, do **not** draft a plan. Name each failing criterion
and what is missing. In an interactive session, offer to return the issue to
Refine; only on the user's agreement run:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> refine "Returned from Plan: <what was missing>."
```

In a non-interactive session, apply the preamble's duplicate guard for the
heading `## Plan: not ready`; if it allows posting, post the failing criteria
as a comment under that heading. Either way, stop.

## 2. Inspect the codebase

Look at the parts of the repository the issue touches: the files that will
change, the patterns already in place that the change should follow, and the
tests or checks that exist. Bounded: enough to name files and tests, not to
implement. Use `Grep`, `Glob`, and `Read`.

Check that Test will find its commands: after `git fetch origin`, read
`git show origin/main:CLAUDE.md` by the rule of `/gimli:test` step 2, a
level-2 `## Testing` heading (`### Testing` is not it) with a backticked
command in its bullets. If that is missing, the plan says so and has a step
that adds the section with the test commands you find in the repository. When
you find none, the commands are a real choice: ask them as step 3 says.

## 2a. Choose the form of the plan

Read "When a change gets a folder" in `${CLAUDE_PLUGIN_ROOT}/docs/changes/README.md` and decide:

- **Comment plan:** none of the criteria hold. The plan is one comment, in the
  structure of step 3.
- **Change folder:** a criterion holds. Say which in the draft. The plan is a
  change folder plus a shorter comment, as step 3 describes.

For a change folder, find where it lives before drafting anything:

- **An open pull request for the issue:** look it up as `/gimli:build` does, with
  `gh pr list --state open --search "Closes #<n> in:body"` and the same check
  that `Closes #<n>` is followed by a non-digit or the end of the line. Its
  head branch is the change branch; never open a second branch or pull
  request for the issue.
- **Otherwise:** derive the branch name per the Conventions in `CLAUDE.md`.
  If that branch exists locally or on `origin`, a previous run got this far
  and it is the change branch. Otherwise the branch is created in step 5
  from `origin/main`.

If the change branch already holds `docs/changes/<n>-<slug>/`, read it
without checking the branch out (`git fetch origin` and
`git show <branch>:<path>`, or `origin/<branch>`) and start the draft from it:
keep every task's ID and status, give new tasks new IDs, and mark a task
whose work the new plan drops `deferred` with the reason in its text, never
deleting it. Otherwise start from the templates in
`${CLAUDE_PLUGIN_ROOT}/docs/changes/_template/`, following the formats in
`${CLAUDE_PLUGIN_ROOT}/docs/changes/README.md`.

Write the draft folder in your scratchpad, not in the repository: Plan does
not add a worktree or write repository files before step 5.
A non-interactive run never creates a branch or writes files in the
repository: its `## Plan: draft` comment carries the draft folder files
inline instead.

## 3. Draft the plan

For a comment plan, use exactly this structure.
In the plan you post, a document of the plugin is named as Gimli's, for
example "Gimli's lifecycle", never by its path on this machine.

```
## Plan

### Steps
Numbered, concrete, in build order. Say where to branch from.

### Files affected
One bullet per file or area, marked (new) where applicable.

**Documentation:** the documents this change updates under the
documentation rule in ${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md, each with what changes, or
`None, because <reason>`.

### Tests
| Criterion | Proof |
Exactly one row per AC<n> in the issue body, in order; never group
criteria. Proof is a named test, check, or evidence item.

### Risk assessment
| Dimension | Finding | Floor |
One row per dimension in ${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md, then the test coverage
adjustment, then:
**Tier: `risk:<tier>`.** One or two sentences of justification. State the
preliminary tier from the issue body and whether this confirms or raises
it, or keeps it over the lower tier you propose, and whether human
acknowledgement is required before Build.

### Decided without asking
One bullet per decision you took instead of asking, with its reason. Leave
the section out when there is none.
```

**The short path.** A comment plan is brief when its tier, after the tier rules below,
is `risk:low` and every file it adds, changes, renames or removes qualifies. Write
those names to a file in your scratchpad, one per line and both names of a renamed
file, and ask:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/short-path.sh" names < <path>
```

It sees only names. So use the brief form only when it exits 0, you can name every
file, and the change only edits the text of documents: no link, no executable file.
In doubt use the structure above; a change folder never has the brief form. `<n>` is
the number in the `short:` line it printed:

```
## Plan

Short path: <n> documents

### Steps
As above.

### Files affected
As above, with the Documentation entry.

### Tests
As above.

### Risk assessment
**Tier: `risk:low`.** One sentence: why every dimension is Low, and whether this
confirms the preliminary tier.

### Decided without asking
As above.
```

Score the dimensions all the same; only their table is left out.

When a change folder's spec delta adds or modifies scenarios, its `tasks.md`
has the `test-design` task that the test design task rule
(`${CLAUDE_PLUGIN_ROOT}/docs/changes/README.md`, section "Test design task")
requires, owning `test-design.md`, with the `implement`, `test-unit` and
`test-e2e` tasks for those scenarios depending on it.

The last tasks follow section "Final review and evidence" of the same
document: the final `review` task, then a separate task that gathers the
evidence and depends on it, when Build saves any.

For a change folder, the folder holds the steps (`tasks.md`), the design and
the spec deltas, and its `design.md` "Where it lands" section is the
Documentation entry. The comment holds only what the folder does not, in
this structure:

```
## Plan

Change folder: [docs/changes/<n>-<slug>/](<link on the change branch>), on
main after merge (<link on main>), and draft pull request #<pr>. Which
folder criterion applies.

### Tests
As above.

### Risk assessment
As above.

### Decided without asking
As above.
```

A blocking check: when the change adds or changes a check that must block
something, such as a build gate, a permission check or a validation, look for
the ways to make it pass without checking: settings, environment variables,
config files, missing data and unusual input. List those you find in a second
table under `### Tests`, for a change folder too, each with a named test or
`Accepted limit: <why>`. Without such a check, leave the table out and say
nothing about it.

```
| Way around the check | Proof |
```

A trial: when only a person can judge an acceptance criterion, such as how
something looks, sounds or feels in use, the plan has a section between `## Plan`
and `### Steps`, for a change folder in the comment too, before `### Tests`:

```
### Trial
What is tried for AC<n>, each such criterion named; how rough it may be; how the
person tries it; and the exact question they are asked.
```

Build makes the trial before every step and task, so nothing is built, tested or
written down in a direction the person turns out not to want. The criterion's row in
the Tests table stays: the person's final check before the merge is not replaced. A
criterion that a person only confirms, such as a setting on a device, gets no trial.
A trial that a `## Build: trial` comment has answered is not planned again, unless
the new plan changes what was tried; read them with
`"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Build: trial"`, and let the
plan's steps follow the answer. Without such a criterion, leave the section out and
say nothing about it.

Slow checks: a check you expect to take longer than 10 minutes has its
expected duration in its Tests row. Plan a baseline above that limit, a run
of the check on the old behaviour, only when an acceptance criterion requires
it.

Tier rules:

- Score the dimensions yourself; do not copy the preliminary tier.
- Never lower a tier that is already there. The floor is the highest of the
  preliminary tier, the issue's `risk:*` label and the tier of the newest
  `## Plan` comment. When the owner has lowered the tier, the floor is instead
  the higher of the label and the highest tier since the owner's last lowering,
  that one included, so a later raise counts, also one without a comment. Read the moves, oldest first, with
  `"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Risk:"`
  (any exit status but 0: say so and stop). A move to a lower tier is the
  owner's lowering, and so is an override a plan records, at that plan's time.
  A comment that command does not print does not count. If your tier is
  **lower** than the floor, keep the floor and record yours as a proposal in
  the justification, without a question.
- If your tier is **higher**, use yours and explain what raised it.

Documentation entry (in the comment, or in `design.md` for a change folder):
read the "Documentation rule" section of
`${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md` and name each document it covers whose described
behaviour this change alters, including the index and README map entries a
new document needs under "Where a new document goes" in
`${CLAUDE_PLUGIN_ROOT}/docs/documentation-model.md`. When the change makes a decision that
`${CLAUDE_PLUGIN_ROOT}/docs/adr/README.md` says needs an ADR, name the new ADR here too. `/gimli:build`
treats each named document as a step.
Write `None, because <reason>` only when no covered document describes what
the change alters; a bare `None` does not meet the Plan exit criteria.

Settle the open decisions before you draft, by the method in
`../_shared/grilling.md`, relative to this skill's base directory: ask the
real choices, show no draft while one is open, and list what you decided
yourself under `Decided without asking`. In a non-interactive run, list the
real choices in the `## Plan: draft` comment as numbered questions, each with
your recommended answer.

## 4. Confirm at high or critical, or post the draft and stop

- **Interactive, `risk:low` or `risk:medium`:** go on to step 5 in the same
  turn, without a question.
- **Interactive, `risk:high` or `risk:critical`:** show the complete draft,
  and for a change folder the draft folder's files from step 2a, and ask for
  confirmation. For a change folder, say which branch applying it commits to
  and pushes, and whether it opens a draft pull request or uses the existing
  one. Do not commit, push, post, change a label, or move the stage until the
  user confirms. If they ask for changes, revise and show again. The user
  may override the tier; record the override and its reason in the
  justification.
- **Non-interactive:** apply the preamble's duplicate guard for the heading
  `## Plan: draft`. If it allows posting, save the draft to a file in your
  scratchpad and post it with `gh issue comment <n> --body-file <path>` under
  the heading `## Plan: draft` instead of `## Plan`. Either way, stop.

## 5. Apply

Save the final plan to a file in your scratchpad and apply it
in this order. For a change folder, first bring the branch and pull request
up to date. Each step checks whether it is already done, so a rerun after a
failure repeats this list and skips what earlier runs completed:

1. Follow section 5, "The change's worktree", of `../_shared/preamble.md`
   with the change branch from step 2a. It finds the worktree that holds the
   branch or adds one, creating the branch from `origin/main` if it does not
   exist yet. If it says the branch has diverged from the remote, stop and
   say so. From here on every command runs in the worktree, and the starting
   checkout is left as it is.
2. Refuse to continue on a dirty working tree in the worktree
   (`git status --porcelain` there is not empty): say what is uncommitted
   and stop.
3. Copy the draft folder from the scratchpad to `docs/changes/<n>-<slug>/`
   in the worktree, and, when the repository keeps an index of its change
   folders in `docs/changes/README.md`, add the folder's row there if it
   is missing.
4. Commit only if `git status --porcelain` shows changes:
   `Add the change folder for #<n>`, or `Update the change folder for #<n>`
   when the folder existed, with `Refs #<n>` and this session's attribution
   lines in the body.
5. Push only if the branch has no upstream or is ahead of it
   (`git rev-list --count @{u}..HEAD` is not 0): `git push -u origin <branch>`.
6. Use the pull request from step 2a if there is one; otherwise look it up
   again as in step 2a, in case a previous run opened it, and if there is
   still none, open the draft pull request as `/gimli:build` does, from
   `.github/PULL_REQUEST_TEMPLATE.md` with the Summary written,
   `Closes #<n>`, and the attribution lines:
   `gh pr create --draft --base main --title "<issue title without the [Work item]: prefix>" --body-file <path>`.
7. Put the pull request number and the folder link in the comment.

If one of these fails, stop before posting anything and report which steps
completed; the next run repeats them and skips what is done. Then:

1. `gh issue comment <n> --body-file <path-to-plan>`
2. `"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <n> <tier> "Plan posted."` It leaves exactly one
   `risk:*` label on the issue and is a no-op when the tier already matches.
3. By tier:
   - **low or medium:** `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build "Plan posted, risk:<tier>."`
   - **high or critical:** leave the issue at `stage:plan`, start no skill,
     and tell the user that a human must acknowledge the plan on the issue,
     with a comment or reaction, before Build starts. The next `/gimli:plan <n>`
     finds the acknowledgement (step 0) and moves the issue to Build.
4. When step 3 posted the `Stage: plan → build` comment, hand on. First tell the user
   in a sentence what was finished and what comes next, such as "The plan is on #12
   at risk:low; Build starts now.", then invoke the Skill tool with skill
   `gimli:build` and arguments `<n>`, the number alone.

## 6. Report

Tell the user: the issue link, the plan comment link, for a change folder the
branch and draft pull request, the tier and whether it changed from the
preliminary one, what you decided without asking, the stage the issue is now
at, and whether you handed on to `/gimli:build <n>` or what the issue is
waiting for (a human acknowledgement, or an interactive run).
