---
name: retro
description: Review a merged change of the Gimli lifecycle and propose lessons for the repository and for Gimli, ranked by severity, with a time report. Started by /gimli:merge after a merge it made, or by the user on an issue number or on `range` (every issue merged since the last range retro). Unattended, it posts one Retro comment and files nothing; interactive, it files each lesson the user confirms as a work item labelled lesson. Not a stage skill.
argument-hint: <issue-number> | range
---

# /gimli:retro $ARGUMENTS

Adapted from [retro](https://github.com/mattpocock/skills/blob/main/skills/engineering/retro/SKILL.md)
in [mattpocock/skills](https://github.com/mattpocock/skills), Copyright (c)
Matt Pocock, MIT License.

You are reviewing a merged change to find what would make the next one go
better. Retro follows Merge and is not a stage: it has no stage label and
moves no issue (`${CLAUDE_PLUGIN_ROOT}/docs/adr/0011-retro-after-merge.md`;
requirements in `${CLAUDE_PLUGIN_ROOT}/docs/specs/retro/spec.md`). The
reading, judging and ranking are yours; each step says what must be done
before the next. Read `reference.md`, in this skill's folder, only where a
step says so.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow its sections 2, 4 and 6. Step 1 replaces section 1; there is no stage
check (section 3) and no worktree (section 5): retro changes no checkout.

Writes a non-interactive run may make: one comment headed `## Retro` on the
issue, or `## Retro: range` on the newest issue of a range, only after
`"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <n> "<heading>"` exits 0. An
interactive run may also create the `lesson` label where it is missing and
one issue per proposal the user confirms (step 6), and posts its comment
without the guard. Nothing else: no `stage.sh`, no label on an existing
issue, no body edit, no commit, no push. Each comment and issue body is a
scratchpad file passed with `--body-file`. "Stop": write nothing more and go
to the report.

## 1. Arguments

The first word decides: `range` is range mode; a plain number, any leading `#`
removed, is issue mode for `<n>`; anything else, or no argument: say so and
stop. Ignore later words; pass only the parsed number to a command.

Done when the mode, and in issue mode `<n>`, are fixed.

## 2. What is reviewed

**Issue mode.** `gh issue view <n> --json number,title,state,createdAt,url`;
not found: say so and stop. Find its pull request as `/gimli:build` does:

```sh
gh pr list --state merged --search "Closes #<n> in:body" --json number,title,body,url,createdAt,mergedAt,mergeCommit,baseRefName
```

Keep only a pull request whose body has `Closes #<n>` followed by a non-digit
or the end of a line; GitHub's closing link is not used, as it exists only for
merges into the default branch. The issue open, or no pull request left: say
it is not closed by a merged pull request, and stop. Non-interactive: run the
guard for `## Retro` now: exit 0, go on; 1, quote its `skip:` line and stop;
any other, report the error and stop.

**Range mode.** Build the list as `reference.md`, section "Range", says.
Empty: say no issue was merged since the last range retro, and stop.
Non-interactive: run the guard for `## Retro: range` on the newest issue now,
with the same outcomes.

Done when each reviewed issue has its merged pull request, and a due guard
said post.

## 3. Sources

For each reviewed issue, read:

- **The GitHub record:** the issue's comments, the pull request's body,
  comments, reviews and commits
  (`gh pr view <pr> --json body,comments,reviews,commits,files`) and its
  inline review comments (`gh api repos/<owner>/<repo>/pulls/<pr>/comments --paginate`).
  Note stage and risk notes, Build deviations, Test results, returns to
  earlier stages, AI review findings and their fixes. Keep each comment's
  `url` and each commit's short SHA: a proposal cites them as its sources.
- **The transcripts,** found as `reference.md`, section "Transcripts", says.
  None: note that no transcript was found and go on from GitHub alone. Tell
  what they show in your own words: never quote a secret, a token, an email
  address or other personal data, nor write a transcript's path to GitHub.
- **The best practices:** fetch
  https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices
  with `WebFetch`, once per run; it is the only basis for a `steering`
  proposal, and Gimli keeps no copy. Not fetched: make no `steering` proposal
  and say the best practices page could not be read.

Done when every source is read or noted as missing.

## 4. The time report

Build it as `reference.md`, section "Time report", says: from transcript
timestamps, or coarse from GitHub without them. Compute; never estimate.

Done when it has the total time, the five slowest tool calls and the longest
silent stretches, or says it is coarse.

## 5. Proposals

Judge with `reference.md`, sections "Categories" and "Severity". Each proposal
has a severity, one category, the mark `local` or `upstream`, what happened,
the fix and where it lives, and at least one source. A step that dominates
the time report gets a `time and visibility` proposal. In range mode a
pattern is a finding in two or more issues, and names each. Most severe first.

Done when the list is ranked, or there is nothing to propose.

## 6. Filing (interactive only)

Non-interactive, or no proposal: ask and file nothing; go to step 7.

Ask about every proposal with `AskUserQuestion`, at most four questions per
call. Each question starts with its number and a full stop (`1.`) and names
the proposal; the options file it or decline it, your recommendation first
with its label ending `(Recommended)`. No answer is a decline. File each
confirmed one as `reference.md`, section "Filing", says, with the headings of
`${CLAUDE_PLUGIN_ROOT}/.github/ISSUE_TEMPLATE/work-item.yml` and the `lesson`
label. A failed filing is reported, not retried another way.

Done when every proposal is filed, declined, or failed with its error.

## 7. The comment

First line the heading alone: `## Retro` on the issue, or `## Retro: range` on
the newest issue, naming the range by its first and last issue and listing
each issue. Then:

- the proposals in order, each with severity, category, mark, what happened,
  the fix and its sources; interactive, each ends with its filed issue's
  link, `declined`, or `not filed:` and the error;
- with none, "No proposal" and why;
- the time report;
- what was read: how many transcripts, or that no transcript was found; the
  best practices page, or that it could not be read.

Check the file as preamble section 6 says, then
`gh issue comment <issue> --body-file <path>`.

Done when the comment is posted, or the guard's `skip:` line is quoted.

## 8. Report

Tell the user what was reviewed, the proposals in order with severity,
category and mark, each filed issue's link and each declined proposal, the
comment's link or the guard's `skip:` line, and whether transcripts and the
best practices page were read. Start no other skill.
