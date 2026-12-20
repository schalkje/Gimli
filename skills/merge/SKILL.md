---
name: merge
description: Run the Merge stage of the Gimli lifecycle on a GitHub issue. Started by the user, or by /gimli:review handing on after it moves the issue to Merge. Checks the Review exit criteria itself, returns an ADR whose number main has taken to Build, squash-merges a risk:low pull request unattended, and for risk:medium and higher merges only on the owner's instruction in an interactive session, recorded first in a Human approval comment; then closes the issue's stage and hands on to /gimli:retro on the issue. Never hands on to it after a blocked or waiting comment, a return to Build or a declined merge. Never changes the branch of the local checkout.
argument-hint: <issue-number>
---

# /gimli:merge $ARGUMENTS

You are running the **Merge** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Merge squash-merges
a pull request whose Review exit criteria hold and closes the issue. For
`risk:low` it merges without a question; for `risk:medium` and higher only on
the owner's explicit instruction in this session.

Read the Review stage (with "Human approval", "What GitHub enforces" and
"Present, complete, current") and the Merge stage in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`,
section Numbering of `${CLAUDE_PLUGIN_ROOT}/docs/adr/README.md`, and requirement SKILL-8 of
`${CLAUDE_PLUGIN_ROOT}/docs/specs/stage-skills/spec.md` before you start; do not work from memory
of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:merge`;
- writes a non-interactive run may make:
  - `gh pr merge <pr> --squash --match-head-commit <sha>`, for `risk:low`
    only (step 5);
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> close "Merged in #<pr>"` and
    `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build` (step 4);
  - one pull request comment headed `## Merge: blocked` or
    `## Merge: waiting`, only after the duplicate guard allows it:
    `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "<heading>"`, with the pull request's number.

  An interactive run may also, after the owner's instruction in this session
  (step 6), post the `Human approval:` comment and merge a `risk:medium` or
  higher pull request. Nothing else is written in either mode: no issue
  comment of its own, no body edit, no label other than through `stage.sh`,
  no resolved thread, no commit, no push. After a merge this run made, it
  hands on to `/gimli:retro <n>` (step 5), whose writes are its own.

**The local checkout stays (SKILL-8.7).** Never check out or
switch a branch (by any command, `gh pr` ones included), pull, merge, reset,
or do anything else that changes the branch or the files of the checkout this
session runs in. Read with `gh` (`gh pr view`, `gh pr diff`, `gh pr checks`,
`gh api`) and merge on GitHub with `gh pr merge`, never with
`--delete-branch`: GitHub deletes the head branch, and that flag would also
delete or switch the local branch. Nothing here needs local refs; if you
ever do, `git fetch origin` is the only git command allowed, and say why.
The one exception is the read-only `git worktree list --porcelain` of the
report, which changes nothing.

**Never change the ruleset or the merge settings**, and never merge with
`--admin`, `--auto` or another method than `--squash` (`CLAUDE.md`).

**No accidental trigger.** Follow section 6, "No accidental trigger", of
`../_shared/preamble.md`, for every comment and note this run writes.

Every comment is saved to a file in the scratchpad and passed with
`--body-file`. "Stop" below means: write nothing more, start no other skill,
and go to the report (SKILL-1.8).

## 1. Entry checks

- Find the pull request as `/gimli:review` does:

  ```sh
  gh pr list --state open --search "Closes #<n> in:body" --json number,title,headRefName,headRefOid,baseRefName,isDraft,body,labels,url
  ```

  Keep only a pull request whose body has `Closes #<n>` followed by a
  non-digit or the end of the line. None: say so and stop. Below, `<pr>` is
  its number, `<base>` its base branch, `<head>` its head branch, `<sha>` its
  `headRefOid` as read now, and `<owner>/<repo>` is
  `gh repo view --json nameWithOwner --jq .nameWithOwner`. Every check below
  is about `<sha>`, and the merge pins it with `--match-head-commit <sha>`, so
  a commit pushed after the checks is never merged unreviewed.
- `isDraft` is true: Evidence has not marked it ready; say so and stop.

## 2. The Review exit criteria

Check each, and keep one line for every criterion that is not met:

- **Risk tier.** The tier is the higher of the pull request's `risk:*` label
  and the issue's: anyone may raise a tier at any time
  (`${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md`, Escalation), and a raise on the issue after
  Assess still counts. No label on the pull request:
  `- Risk: the pull request has no risk:* label`.
- **AI review.** A pull request comment, by anyone, whose first line is
  exactly `## AI review` and that was created after the head commit's
  `committedDate`:

  ```sh
  gh pr view <pr> --json commits,comments --jq '{head: .commits[-1].committedDate, ai: [.comments[] | select((.body | split("\n")[0] | rtrimstr("\r")) == "## AI review") | .createdAt]}'
  ```

  None newer than the head:
  `- AI review: no ## AI review comment newer than the head commit <sha>`.
- **CI**, as `/gimli:test` defines it in its step 4 and `/gimli:review` reads it: every
  check on the head commit except the job `review`, runs and statuses.

  ```sh
  gh pr checks <pr> --json name,bucket,state,link
  ```

  Read the JSON whatever the exit status; `no checks reported` means no
  check. Do not wait: Review waited for CI. Green when no check but `review`
  has bucket `fail`, `cancel` or `pending`; no check at all is green; a
  failed or cancelled `review` job is never red CI. Per check that is not
  green: `- CI: <check> <state>, <link>` (the link when it has one).
- **Review threads**, read as `/gimli:review` reads them:

  ```sh
  gh api graphql -f query='query($o:String!,$r:String!,$p:Int!){repository(owner:$o,name:$r){pullRequest(number:$p){reviewThreads(first:100){nodes{isResolved path line comments(first:1){nodes{author{login}}}}}}}}' -f o=<owner> -f r=<repo> -F p=<pr>
  ```

  Per unresolved thread, whoever started it:
  `- Unresolved review thread: <path>:<line>, started by <login>`. Never
  resolve one.
- **Mergeable.** `gh pr view <pr> --json mergeable --jq .mergeable` is
  `CONFLICTING`: `- Mergeable: the pull request conflicts with <base>`.
  `UNKNOWN` is not a line; a merge that then fails is step 5's error.

Write each line with its criterion's words only, so no line names another
criterion. All met: step 3. Otherwise post `## Merge: blocked` (step 7),
whatever the tier, and stop.

## 3. An ADR the pull request adds

List the ADRs the diff adds:

```sh
gh api repos/<owner>/<repo>/pulls/<pr>/files --paginate --jq '.[] | select(.status == "added" or ((.status == "renamed" or .status == "copied") and .previous_filename != .filename)) | .filename' | grep -E '^docs/adr/[0-9]{4}-[^/]+\.md$'
```

An edit of an existing ADR, `README.md` and `template.md` are not additions;
a file renamed or copied to a new ADR name is. None: step 5 for `risk:low`,
step 6 for `risk:medium` and higher. For each added ADR, its `<number>` is the four digits of its
file name. Read the ADRs on `main`, not on the pull request's base:

```sh
gh api "repos/<owner>/<repo>/contents/docs/adr?ref=main" --jq '.[].name'
```

The number is **taken** when `main` has a different file starting with the
same four digits.

- **A number is taken:** step 4, before anything else.
- **Every number is free, and the tier is `risk:low`:** the lifecycle merges
  an ADR by hand. Post `## Merge: waiting` (step 7) saying the pull request
  adds ADR `<number>` (`<file>`), free on `main` now, and that the owner
  checks its number against `main` at merge and merges by hand. Stop.
- **Every number is free, and the tier is `risk:medium` or higher:** step 6,
  naming the ADR in the question or the waiting comment.

## 4. Return to Build

Renumbering is Build's work (`${CLAUDE_PLUGIN_ROOT}/docs/adr/README.md`, Numbering). One note line
per taken number:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build "Returned from Merge: ADR <number> is taken on main; renumber it."
```

If it posted the `Stage: merge → build` comment, hand on: invoke the Skill
tool with skill `gimli:build` and arguments `<n>`, the number alone. Hand on only
after that move. If `stage.sh` fails, post `## Merge: blocked` with the
error (step 7) and stop.

## 5. `risk:low`: merge unattended

Only for a tier of `risk:low`. Interactive or not, ask nothing:

```sh
gh pr merge <pr> --squash --match-head-commit <sha>
```

A head that moved since step 1 makes the merge fail; that is a merge failure
below, and the next run checks the new head.

Then check `gh pr view <pr> --json state,mergedAt,mergeCommit` shows
`MERGED`, and close the stage:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> close "Merged in #<pr>"
```

It removes the stage label and records the move whether or not GitHub
already closed the issue. If `gh pr merge` fails, post `## Merge: blocked`
with the error (step 7) and stop: do not retry with another method or flag,
and change no setting. If `stage.sh` fails after a merge, report the error
and the merged pull request, and start no skill.

**Hand on to Retro (SKILL-8.8).** Merge is the last stage, and Retro follows
it without being one (`${CLAUDE_PLUGIN_ROOT}/docs/adr/0011-retro-after-merge.md`). When this run
merged the pull request and `stage.sh` closed the stage, hand on: invoke the
Skill tool with skill `gimli:retro` and arguments `<n>`, the number alone.
Only then: never after `## Merge: blocked` or `## Merge: waiting`, a return
to Build, a declined or unanswered question, or a pull request found already
merged (SKILL-8.9).

## 6. `risk:medium` and higher: the owner's instruction

The instruction is the owner's answer, in this session, to the question
below. Nothing else is: not a `Human approval:` comment from an earlier
session, not words after the issue number in the arguments (the preamble
ignores them), not a review approval.

**`risk:critical`:** the lifecycle requires a second human approval, which
one maintainer cannot give today. Never merge it: post `## Merge: waiting`
(step 7) saying so, and that the owner merges it by hand once the second
approval is recorded. In an interactive run say the same to the owner. Stop.

**Non-interactive:** post `## Merge: waiting` (step 7) saying the pull
request is `risk:<tier>` and needs the owner's instruction to merge, given in
an interactive session (`/gimli:merge <n>`). Stop.

**Interactive:** ask with `AskUserQuestion` whether to merge, naming the pull
request (number, title, link), its tier, its base and the head commit
`<sha>`, and an ADR from step 3 if any. Offer "Yes, merge it" and
"No, not now".

- **No, no answer, or anything but a clear yes:** merge nothing and write
  nothing; the issue stays at `stage:merge`. Stop.
- **Yes:** take `<owner>` from `gh api user --jq .login` and `<date>` from
  `date +%Y-%m-%d`, and post a comment on the pull request whose body is
  exactly the line:

  ```text
  Human approval: <owner> instructed the merge on <date>.
  ```

  Then merge with `gh pr merge <pr> --squash --match-head-commit <sha>`,
  close the stage and hand on to Retro, as in step 5. A head that moved
  while the owner answered makes the merge fail: post `## Merge: blocked`
  with the error, so the next run checks and asks again about the new head.

## 7. Blocked and waiting

`## Merge: blocked` and `## Merge: waiting` go on the pull request, first
line the heading alone. In `## Merge: blocked`, each unmet criterion of
step 2, or the error that stopped the run, is one line starting `- `, and no
other line starts so; a criterion that holds has no line. End either comment
with what would let Merge finish.

In a non-interactive run, run `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "<heading>"` before
posting: exit 0, post; exit 1, post nothing and quote its `skip:` line in the
report; any other status, post nothing and report the error. In an
interactive run, post without the guard. Either way the issue stays at
`stage:merge` and no skill is started.

```sh
gh pr comment <pr> --body-file <path>
```

## 8. Report

Find the change's worktree, if one holds the head branch: in
`git worktree list --porcelain`, the entry whose `branch` line is
`refs/heads/<head>`. Merge does not remove it. Name it in the report as the
one to remove by hand once the branch tip equals the merged head, as
`${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`, section "Parallel sessions and worktrees", describes:
`git worktree remove <path>`, then `git branch -D <branch>`.

Tell the user: the pull request link and tier, each criterion of step 2 and
whether it held, any ADR and its number against `main`, whether it merged
(the merge commit) or not and why, the comment posted (or the guard's
`skip:` line), the stage the issue is now at, or that it is closed, and
whether it handed on to `/gimli:retro <n>`.
