---
name: refine
description: Run the Refine stage of the Gimli lifecycle on a GitHub issue. Started by the user. Reads the issue, first asks whether a `lesson` issue somebody else filed elevates the framework and closes a declined one, reports gaps against the work item template, asks the user only the real choices among them by the shared grilling method, drafts the refined body, writes it back (at a preliminary tier of Low or Medium without a question, at High or Critical once the user confirms), moves the issue to the Plan stage and hands on to /gimli:plan.
argument-hint: <issue-number>
---

# /gimli:refine $ARGUMENTS

You are running the **Refine** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Refine is a
conversation, not a rewrite: the goal is to leave the issue sufficiently
defined for Plan, with the user's decisions recorded, and yours listed where
the user can object.

The section list comes from `.github/ISSUE_TEMPLATE/work-item.yml` and the
exit criteria from the Refine stage in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Read both before
you start; do not work from memory of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:refine`;
- comment headings a non-interactive run may post: `## Refine: proposals`.

A comment headed `## Refine: proposals` by an owner, member or collaborator is a
previous non-interactive run of this skill; start from it.

**An open issue without a stage label.** Only when the issue is open and has no
`stage:*` label, this takes the place of the stop in the stage check. First
find out whether it is a parent issue:

```sh
gh api "repos/{owner}/{repo}/issues/<n>" --jq 'if .pull_request then "pull request" else .sub_issues_summary.total end'
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
```

If the first command prints `pull request`, the number is not an issue: say so,
change nothing and stop. If a command fails (any exit status but 0), or the first
prints nothing, name the failed read, change nothing and stop. A failed read never
means "no parent issue". It is a parent issue when the first command prints more
than 0, the last record of the second ends its first line with `→ parent`, or the
body says that this issue is a parent issue (naming another issue as its parent
does not count). Then say that it is a parent issue, change nothing and stop. If it
is not one:

- **Interactive:** run this, then go on at step 0a without a question about it.
  If it fails, say so and stop.

  ```sh
  "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> refine "Started by /gimli:refine: the issue had no stage label."
  ```

- **Non-interactive:** change nothing. Say that the `stage:refine` label is
  missing, and stop.

## 0a. A lesson is a candidate

Only for an issue labelled `lesson`, a lesson filed by `/gimli:retro`, and
before the gap report: decide whether it elevates the framework, that is,
whether it is true to the vision in the README and general beyond the
repository it came from.

First compare the issue's author with the login running this skill:

```sh
gh issue view <n> --json author --jq .author.login
gh api user --jq .login
```

- **The same login:** the lesson was accepted when it was filed. Do not ask,
  in either mode; continue at step 1. The step 5 stage note starts with
  `Lesson accepted when it was filed.`
- **Another login, interactive:** ask that one question with
  `AskUserQuestion`, before any other question and any write, with your
  recommendation and its reason as the first option.
  - **Accepted:** continue at step 1 as for any issue. The step 5 stage note
    starts with `Lesson accepted.`
  - **Declined:** the user gives the reason; if they did not, ask for it.
    Post the reason as a comment, close the issue as not planned, then close
    its stage. The order matters: `stage.sh close` closes an issue that is
    still open as completed.

    ```sh
    gh issue comment <n> --body-file <path-to-reason>
    gh issue close <n> --reason "not planned"
    "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> close "Lesson declined: <reason>"
    ```

    Hand on to nothing; go to the report (step 6).
- **Another login, non-interactive:** step 1's comment puts this question
  first, with your recommended answer.

## 1. Gap report, before any question

Compare the body against the template sections, in template order. For each
section say one of: **complete**, **weak** (present but not meeting the Refine
exit criteria), or **missing**. Judge against the exit criteria:

- acceptance criteria are specific and testable, numbered `AC1`, `AC2`, ...;
- expected test evidence names what will prove each criterion;
- scope states what is in and what is out;
- a preliminary risk tier is proposed with a reason. `Unknown` is the form
  default, not a tier; only Low, Medium, High, or Critical count.

Show the gap report to the user as a short table. Then:

- **Every section complete, interactive session:** say so. The tier is the
  higher of the body's and the issue's `risk:*` label, as in step 4. At Low or
  Medium, or at High or Critical once the user agrees to move to Plan, skip
  straight to the `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` call in step 5 and leave the body untouched.
- **Non-interactive session:** apply the preamble's duplicate guard for the
  heading `## Refine: proposals`. If it allows posting, post the gap report,
  the open real choices (`../_shared/grilling.md`) as numbered questions, each
  with your recommended answer (step 0a's question first, if it applies), and
  the other decisions with their reasons under `Decided without asking`, as
  one comment under that heading.
  Either way, stop here. Do not edit the body or move the stage.
- Otherwise continue.

## 2. Ground yourself in the codebase

Before asking anything, look at the parts of the repository the issue touches
so your questions and proposed answers are concrete. Use `Grep`, `Glob`, and
`Read`. Note affected files and existing patterns for the Technical
considerations section. Keep this short; you are refining, not planning.

## 3. Ask about gaps, by the grilling method

Read `../_shared/grilling.md`, relative to this skill's base directory, and
follow it for the gaps:

- Ask only the gaps that are real choices. The ones that change the shape of
  the work (goal, scope, acceptance criteria) are usually the first frontier;
  the rest often hang on them. Step 4 lists what you decided instead.
- A gap the code or an existing doc answers is not a question: state the
  answer as a proposal, with where you found it.
- Step 4 waits until the frontier is empty.
- If the issue is too large for one pull request, say so and propose a split:
  what stays in this issue and what becomes new issues. Ask this at every
  tier. Only after the user agrees, create each new issue with the template's
  title prefix and a body that carries every template heading, with a link
  back to the parent:

  ```sh
  gh issue create --title "[Work item]: <title>" --label stage:refine --body-file <path>
  ```

## 4. Draft, and confirm at High or Critical

Write the full refined body using the headings you read from the template, as
`### <Label>` in template order, with the Scope section's **In scope** and
**Out of scope** lists and acceptance criteria as `- [ ] AC<n>: ...` lines,
one per criterion.

Keep the user's wording where it was good; tighten where it was vague. Keep
any content that sits outside the template sections. End the body, after the
template sections, with `### Decided without asking`: one bullet per decision
you took instead of asking, with its reason. Leave it out when there is none.

Never lower a preliminary tier the body already has, also when the scope got
smaller: keep it and list the lower tier you propose under
`### Decided without asking`.

Then, by the higher of the draft's preliminary tier and the issue's `risk:*`
label, which an issue returned to Refine still has:

- **Low or Medium:** go on to step 5 in the same turn, without a question.
- **High or Critical:** show the complete draft and ask for confirmation.
  **Do not write to the issue until the user confirms.** If they ask for
  changes, revise and show again.

## 5. Write back and move the stage

Save the body to a file in your scratchpad and apply it:

```sh
gh issue edit <n> --body-file <path-to-draft>
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> plan "Refine complete: <one line on what changed>."
```

The note should say what the conversation decided, for example which scope
items were cut or which criteria were added, so the Plan stage can see it
without diffing the body. If the body was already complete and left
untouched, say so in the note. For a lesson, the note starts with the words
step 0a gives.

If `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` posted the `Stage: refine → plan` comment, hand on:
tell the user in a sentence what was finished and what comes next, then invoke the Skill tool with skill `gimli:plan` and arguments `<n>`, the number
alone. Hand on only after a stage move this run made; a non-interactive run
never moves the stage, so it never hands on.

## 6. Report

Tell the user: the issue link, the stage it is now at, the decisions recorded,
what you decided without asking, and any new issues created by a split. For a
declined lesson, say it was closed as not planned and why. Say that you
handed on to `/gimli:plan <n>`, or, if the stage was not moved, that nothing
was handed on. If step 0 moved an issue without a stage label to
`stage:refine`, say so.
