---
name: assess
description: Run the Assess stage of the Gimli lifecycle on a GitHub issue. Started by the user, or by /gimli:evidence handing on after it marks the pull request ready and moves the issue to Assess. Scores the pull request's actual diff against Gimli's risk assessment, compares it with the tier set at Plan, fills the Risk assessment section of the pull request body, labels the pull request with risk.sh and moves the issue to Review.
argument-hint: <issue-number>
---

# /gimli:assess $ARGUMENTS

You are running the **Assess** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Assess sets the
final risk tier from the actual diff, not the plan, and so selects the review
path. It changes no code, no other section of the pull request body, and not
the issue's risk label.

Read the Assess and Review stages in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`, all of
`${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md`, and requirement SKILL-5 of
`${CLAUDE_PLUGIN_ROOT}/docs/specs/stage-skills/spec.md` before you start; do not work from memory
of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:assess`;
- writes a non-interactive run may make, the same as an interactive run:
  - the Risk assessment section of the pull request body, and nothing else
    in it (`pr-section.sh`, step 5);
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr> <tier>`, with the pull request's number;
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> review`.

  Nothing else is written in either mode: no comment of its own, no issue
  body edit, no `risk:*` label on the issue, no commit.

Every body is saved to a file in the scratchpad and passed with
`--body-file`. "Stop" below means: write nothing more, start no other skill,
and go to the report (SKILL-1.8). Assess posts no blocked comment; the report
says what is missing.

## 1. Entry checks

- Find the pull request as `/gimli:evidence` does:

  ```sh
  gh pr list --state open --search "Closes #<n> in:body" --json number,headRefName,headRefOid,baseRefName,isDraft,body,labels,url
  ```

  Keep only a pull request whose body has `Closes #<n>` followed by a
  non-digit or the end of the line. None, such as one closed unmerged: say
  there is no open pull request to label and stop. Below, `<pr>` is its
  number and `<base>` its base branch.
- `isDraft` is true: the Assess entry criterion (ready for review) is not
  met. Say so, for `/gimli:evidence` to finish, and stop.
- The body has no `## Risk assessment` heading: Evidence did not leave the
  template's section. Say so and stop.
- Follow section 5, "The change's worktree", of `../_shared/preamble.md` with
  the head branch (the pull request's `headRefName`). It finds the worktree that holds the branch or
  adds one, and brings the branch up to date with `git pull --ff-only` when it
  has an upstream. If it says the branch has diverged from the remote, stop and
  say so rather than merging. From here on every command of this skill, git
  and test commands included, runs in the worktree, and every file is read and
  written under its path; the checkout the session started in is left as it
  is, whatever branch it is on.
- Refuse a dirty working tree in the worktree (`git status --porcelain` there
  is not empty): say what is uncommitted and stop.
- In the worktree, `git rev-parse HEAD` must equal the pull request's
  `headRefOid`; if not, say so and stop.

## 2. The Plan tier and the tier to keep

The tier set at Plan is the issue's `risk:*` label. It includes any raise
made after Plan, each explained by a `Risk:` comment. Also read the newest
plan (`${CLAUDE_PLUGIN_ROOT}/scripts/README.md`, section `comments.sh`):

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <n> "## Plan"
```

Exit 1: there is no plan. Any other exit status but 0 is a failed read: say so
and stop. Take its tier
(`**Tier: `risk:<tier>`.**`) and its Risk assessment table; if it differs
from the label, the label is the Plan tier and the justification says so.
No label and no plan tier: Plan's artifact is missing. Say so and stop.

Then read the labels of both, as anyone may raise the tier on either:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <n>
"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr>
```

The **tier to keep** is the highest tier they print, whoever set it, an earlier
Assess included; `none` counts for nothing. Without a label on the issue the Plan
tier counts too. A command that fails is a failed read: say so and stop.

Lowering a tier is the owner's decision: Assess may raise the tier to keep but
never goes below it (design decision 10 of #74, SKILL-5.4).

## 3. Score the diff

Read the diff itself, not the plan's description of it:

```sh
git diff --stat origin/<base>...HEAD
git diff origin/<base>...HEAD
```

Read every changed file's hunks. For context, also read the issue's
acceptance criteria, the plan's Tests table, the pull request's Acceptance
criteria and evidence table, and these records, each a command of its own:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Build: deviation"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <pr> "## Test"
```

The `Returned from Test:` notes are in the `Stage:` records. `newest` exits 1
when there is no `## Test`; any other exit status but 0 is a failed read: say
so and stop.

Score each dimension of `${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md` with its tables:
**Impact**, **Reversibility**, **Uncertainty** and **Size**, each with a
finding that names the files or facts behind it and its tier floor. Take the
highest floor, then apply the **Test coverage** adjustment, never below the
Impact floor. When in doubt between two tiers, choose the higher. The result
is the scored tier.

## 4. Compare and choose the tier

Compare the scored tier with the tier to keep:

- **Same:** that tier. The justification contains the words
  `unchanged from Plan` (SKILL-5.1).
- **Higher:** the scored tier. The justification says it is higher than the
  Plan's `risk:<plan>` and names the dimension and the files or findings that
  raised it (SKILL-5.2).
- **Lower:** the tier to keep stays, in either mode. The justification says the
  diff scores lower and has a line of its own, after a blank line, starting
  `Proposal for the owner:` that names the scored tier as `risk:<tier>` and
  the reason (SKILL-5.3). The owner lowers it later, with
  `"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr> <tier>` and the same for `<n>`, if
  they agree: Review and Merge go by the highest of both labels.

**When the tier to keep is higher than the Plan tier,** because the pull request's
label is, the justification of Same and Lower says `the tier on the pull request was kept`
and names the Plan's `risk:<plan>`, in place of `unchanged from Plan`. With Same it
also names the dimension that scores above the Plan's tier.

Only the pull request is labelled; the issue keeps its Plan label in every
case.

## 5. The Risk assessment section

Write the section's text to a file in the scratchpad:

```text
**Tier:** risk:<tier>

| Dimension | Finding | Floor |
|---|---|---|
| Impact | <finding, with files> | <Low/Medium/High/Critical> |
| Reversibility | <finding> | <floor> |
| Uncertainty | <finding> | <floor> |
| Size | <finding, from the stat> | <floor> |
| Test coverage | <finding> | <lower one step / none / raise one step> |

**Justification:** <one or two sentences, as step 4 requires>

Proposal for the owner: risk:<scored>, because <reason>.
```

The `Proposal for the owner:` line appears only when the diff scores lower.
`<tier>` is the tier chosen in step 4. Escape a `|` in a cell as `\|`. A
section filled by an earlier run is replaced the same way.

Then put it in the body:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/pr-section.sh" <pr> "## Risk assessment" <path>
```

It keeps the heading, its HTML comment and every other byte of the body, and
restores the old body when anything else changed. Any exit status but 0: say
what it printed and stop.

## 6. Label, move and hand on

1. Read both labels again, with the two commands of step 2. When one is now higher
   than `<tier>`, it is the tier to keep: go back to step 4. Otherwise label the pull
   request:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr> <tier> "Assess: <unchanged from Plan | raised from risk:<plan> by <dimension> | the tier on the pull request was kept | <Plan | pull request> tier kept, risk:<scored> proposed>."
   ```

   It posts `Risk: <old> → <tier>` first, or prints `#<pr>: already
   risk:<tier>` and changes nothing; both are fine. Then check
   `gh pr view <pr> --json labels`: exactly one `risk:*` label, `risk:<tier>`.
   If the script fails or the label is not there, the exit criterion is not
   met: the issue stays at `stage:assess`; say what failed and stop.
2. Move the stage:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> review "Assessed PR #<pr>: risk:<tier>, <unchanged from Plan | raised from risk:<plan> | the tier on the pull request was kept | <Plan | pull request> tier kept, risk:<scored> proposed>."
   ```

3. Hand on only if that posted the `Stage: assess → review` comment. If
   `../review/SKILL.md`, relative to this skill's base directory, exists,
   tell the user in a sentence what was finished and what comes next, then invoke the Skill tool with skill `gimli:review` and arguments `<n>`, the number
   alone. Otherwise start no skill: the chain ends here until Review has a
   skill (SKILL-1.9), and the report says `Review is next`.

## 7. Report

Tell the user: the pull request link, the Plan tier, the tier to keep and the
scored tier, the tier set and why, any proposal for the owner, the `Risk:`
comment (or the `already` line), and the stage the issue is now at. If the run
stopped, say what is missing and what would let Assess finish.

After a stage move with no `/gimli:review` skill, say `Review is next` and what it
needs for this tier, from the Review stage in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`: an AI
review that is present, complete and current for every tier, with its
findings resolved in a `## AI review` comment; for `risk:low` no human is
required; for `risk:medium` none either, if every check is green or never ran and no
objection is open, and Merge records a `Standing approval:` comment. For
`risk:high`, `risk:critical` and a pull request that adds an ADR the owner is
needed: the owner's instruction to merge, recorded as a `Human approval:`
comment. For `risk:high` the
owner also confirms the evidence against the acceptance criteria, and
`risk:critical` needs a second human approval, which one maintainer cannot
give today.
