# Retro reference

Read by `SKILL.md` in this folder, one section at a time, where a step says
so. Not a skill.

## Range

The range is by merge time of the pull requests.

1. List the merged pull requests and the issues they close:

   ```sh
   gh pr list --state merged --limit 200 --json number,body,mergedAt,url
   ```

   An issue `<k>` belongs to a pull request whose body has `Closes #<k>`
   followed by a non-digit or the end of a line, and counts only if it is
   closed. Order by `mergedAt`, newest first.
2. Find the last range retro: issues with a comment whose first line, with a
   trailing carriage return and spaces removed, is exactly `## Retro: range`.
   `## Retro` alone is not one.

   ```sh
   gh issue list --state all --search '"Retro: range" in:comments' --json number --limit 100
   ```

   Check each hit's comments. The marker is the hit whose pull request merged
   last; the range is the issues merged strictly after it. With no marker,
   the range is the last ten.
3. Search lags behind new comments, so read the comments of each issue in
   the range so found (`gh issue view <k> --json comments`): one that carries
   a marker cuts the range to the issues merged after it.
4. The cutoff is older than every pull request listed: raise `--limit` and
   list again. The newest issue of the range is the one whose pull request
   merged last; it gets the `## Retro: range` comment.

## Pull request

Find an issue's merged pull request as `/gimli:build` finds its open one:

```sh
gh pr list --state merged --search "Closes #<n> in:body" --json number,title,body,url,createdAt,mergedAt,mergeCommit,baseRefName
```

Keep only a pull request whose body has `Closes #<n>` followed by a non-digit
or the end of a line. GitHub's closing link is not used: it exists only for
merges into the default branch.

Read its record with `gh pr view <pr> --json body,comments,reviews,commits,files`
and its inline review comments with
`gh api repos/<owner>/<repo>/pulls/<pr>/comments --paginate`.


## Transcripts

Claude Code keeps one folder per working directory under
`~/.claude/projects/`, named after the directory's absolute path with every
character other than a letter or a digit replaced by `-` (`C:/repo/Gimli`
gives `C--repo-Gimli`). Search only the folders of the repository this
session runs in: the working directory's repository. Run the git commands
below in the working directory, never in `${CLAUDE_PLUGIN_ROOT}` or this
skill's folder, which can be another checkout of Gimli:

- the folder of the main worktree's root, the parent of
  `git rev-parse --path-format=absolute --git-common-dir`;
- the folder of every path `git worktree list --porcelain` lists;
- every folder whose name is the root's followed by `--claude-worktrees-`,
  for worktrees since removed.

A transcript is a `*.jsonl` file in those folders, at any depth: those
directly in a folder are sessions; those deeper down are subagents. It
mentions the issue when it holds `#<n>`, `/issues/<n>`, or a skill started on
it (`<command-args><n>` for a typed command, `"args":"<n>"` for a hand-on),
or the pull request as `#<pr>` or `/pull/<pr>`, the number followed by a
non-digit or the end of a line, so `#<n>9` is another issue:

```sh
grep -rlE --include='*.jsonl' '(#|/issues/|<command-args>#?|"args":"#?)<n>([^0-9]|$)|(#|/pull/)<pr>([^0-9]|$)' <folders>
```

Read the matching files; skip a line that is not JSON.

## Time report

Compute with a short script in the scratchpad, in whatever the machine has
(`node`, `python`, `jq`), never by reading timestamps by eye. Only lines with
a `timestamp` count.

- **Total time:** the sum, over the sessions, of last timestamp minus first.
  Subagent files run inside a session and are not added again.
- **Five slowest tool calls:** for each `tool_use` block, the timestamp of the
  line holding the `tool_result` with its `id` as `tool_use_id`, minus the
  timestamp of its own line; from every file, subagents included. A call
  with no result (interrupted) is not counted. List the five longest, longest
  first, each with its tool and what it ran, in your own words.
- **Longest silent stretches:** within a session, from its first line and
  from each assistant message with a `text` block, to the next assistant
  message with a `text` block. List at least the three longest, longest
  first, each with what ran during it.
- **Without transcripts:** coarse, and say so: the total from the issue's
  `createdAt` to the pull request's `mergedAt`, and the time between the
  `Stage:` comments. No tool calls and no silent stretches.
- **A range:** the total per issue and summed; the slowest calls and
  stretches across the range, each with its issue.

## Categories

Each proposal has one:

- `navigation`: a file or fact was hard to find; the fix is a pointer where
  the agent looks first (`CLAUDE.md`, the README's map, a skill).
- `automated checks`: a check could have caught the mistake. Read the
  repository's own check command first (`CLAUDE.md`, section Testing); a
  missing guardrail is itself a finding.
- `codify`: a step was worked out by reasoning in more than one run, such as
  the same `gh` and `jq` pipeline rebuilt; the fix is a script, check or
  snippet. One run is not a recurrence.
- `review rules`: a judgement call a mechanical check cannot make; the fix is
  a rule for the AI review, which has the least context pressure and is where
  a standard is best imposed.
- `steering`: a skill, agent or `CLAUDE.md` instruction that misled, was
  ignored, or changes nothing; or one a check would enforce better. Judge it
  against the best practices page fetched in this run, and cite that page and
  the point of guidance it departs from.
- `time and visibility`: a slow step, or a long stretch with no output to the
  user.
- `tool economy`: tool calls that cost more than they gave: large outputs,
  repeated reads, a search where a pointer would do.
- `information access`: something the agent needed and could not reach.
- `process`: a lifecycle stage, its criteria, a return to an earlier stage,
  or the risk tier, did not fit what happened.

A `codify` or `time and visibility` proposal names the step, how often it
recurred (in how many runs or issues), and the fix. For `codify`: the script,
check or snippet and the repository path where it would live. For `time and
visibility`: fewer calls, a background run, caching, a script, or a progress
line or status update before the step.

**Mark.** `upstream` when the fix belongs in Gimli (its skills, agents,
scripts, process documents or templates); `local` when it belongs in the
current repository (its code, its own documents, its `CLAUDE.md` outside the
Gimli block, its checks).

**Source.** A comment's URL (ending `#issuecomment-<id>`, or a review
comment's URL) or a commit's short SHA, on the issue or its pull request.
A transcript fact cites the record it explains when there is one, and says
it comes from a transcript.

## Severity

- `high`: it broke something, returned the change to an earlier stage, let a
  defect or a leak through, or would have without a person catching it.
- `medium`: it cost a retry, a second pass or real time, or recurred.
- `low`: friction a small change removes.

The list never rises: every `high` before every `medium`, every `medium`
before every `low`.

## Filing

- **Where.** A `local` lesson in the current repository
  (`gh repo view --json nameWithOwner --jq .nameWithOwner`, run in the
  working directory), an `upstream`
  one in schalkje/Gimli. When the current repository is schalkje/Gimli, the
  two are one place: one issue per confirmed proposal.
- **Label.** If `gh label list -R <repo> --search lesson --json name --jq '.[].name'`
  has no line exactly `lesson`, create it:
  `gh label create lesson -R <repo> --description "A lesson to feed back into the Gimli lifecycle"`.
- **Issue.** Title: the template's `title` value followed by the lesson in a
  few words. Body: a first line linking the source issue by its full URL and
  the proposal's sources; then one `### <label>` section for each `label:`
  of the template's body fields, in its order, each filled. Technical
  considerations hold the fix and where it lives; Preliminary risk tier is
  your estimate. An upstream lesson is public in Gimli: describe the source
  repository only as far as the lesson needs. Check the body as the preamble's
  section 6 says, then:

  ```sh
  gh issue create -R <repo> --title "<title>" --body-file <path> --label lesson --label stage:refine
  ```

  `stage:refine` puts it where Refine triages lessons. Afterwards read its
  labels (`gh issue view <url> --json labels`); one missing, for lack of
  rights in that repository, is said in the comment and the report.
