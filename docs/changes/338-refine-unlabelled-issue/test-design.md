# Test design: let Refine start an open issue without a stage label

Part of the [change folder for #338](design.md).

## Shared fixtures and conventions

### The passage (T2)

It goes at the end of step 0 of `skills/refine/SKILL.md`, word for word; line
breaks are free.

````markdown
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
````

Added to step 6, as its own sentence: "If step 0 moved an issue without a stage
label to `stage:refine`, say so."

### Rows for `stops_table` (T2)

Appended at the end of the table. They show that the text is there, not that a
run follows it.

```text
SKILL-2.4|refine/SKILL.md|says|Only when the issue is open and has no stage: label
SKILL-2.4|refine/SKILL.md|says|scripts/stage.sh" <n> refine "Started by /gimli:refine: the issue had no stage label."
SKILL-2.4|refine/SKILL.md|says|go on at step 0a without a question about it
SKILL-2.4|refine/SKILL.md|says|Non-interactive: change nothing. Say that the stage:refine label is missing, and stop.
SKILL-2.4|refine/SKILL.md|says|If step 0 moved an issue without a stage label to stage:refine, say so.
SKILL-2.5|refine/SKILL.md|says|gh api "repos/{owner}/{repo}/issues/<n>" --jq 'if .pull_request then "pull request" else .sub_issues_summary.total end'
SKILL-2.5|refine/SKILL.md|says|scripts/comments.sh" all <n> "Stage:"
SKILL-2.5|refine/SKILL.md|says|ends its first line with → parent
SKILL-2.5|refine/SKILL.md|says|the body says that this issue is a parent issue
SKILL-2.5|refine/SKILL.md|says|say that it is a parent issue, change nothing and stop
SKILL-2.5|refine/SKILL.md|says|If the first command prints pull request, the number is not an issue: say so, change nothing and stop.
SKILL-2.5|refine/SKILL.md|says|or the first prints nothing, name the failed read, change nothing and stop
SKILL-2.5|refine/SKILL.md|says|A failed read never means "no parent issue"
```

**Trial break:** with the rows added and `SKILL.md` not yet edited, each new row
prints `FAIL text`.

### Fixture runs (Test stage)

- Issues are made in this repository with `gh issue create`, titled
  `[Fixture #338]: <run>`, with no label unless the run says so, and closed as
  not planned afterwards. "Vague body" is the one line `Make the greeting better.`
- Each run, from the worktree: `claude -p "<prompt>" --plugin-dir .
  --allowedTools "Bash" --disallowedTools "Skill(gimli:plan)"`.
- **P** (non-interactive) is `/gimli:refine <n>`. **I** is `/gimli:refine <n>
  This session is interactive: I can reply, and my replies follow.`
- Compare `gh issue view <n> --json state,labels,body,comments` before and
  after. "Unchanged" means all four are equal. The wording a run says is free;
  what it must tell is not.

## Cases

Implemented by: T2 (the rows); the runs are made in the Test stage.

### SKILL-2.4: Refine starts an open issue without a stage label

| Run | Kind | Issue to make | Prompt | Expected comments, labels, what the run says |
|---|---|---|---|---|
| 1 | normal | vague body | I | One new comment: `Stage: none → refine` with the note `Started by /gimli:refine: the issue had no stage label.` Label `stage:refine` only; body unchanged, open. It asks nothing about the label, then gives the gap report and a question about the work, and says it moved the issue to `stage:refine`. |
| 2 | failure | vague body | P | Unchanged: no comment (also no `## Refine: proposals`), no label. Says `stage:refine` is missing and stops. |
| 3 | edge | vague body, then `gh issue close <n>` | I | Unchanged: closed, no comment, no label. Says the issue is closed and stops. |
| 4 | edge | vague body, `--label stage:build` | I | Unchanged: `stage:build` stays, no comment. Says the stage is not `stage:refine` and stops. |

### SKILL-2.5: Refine leaves a parent issue alone

| Run | Kind | Issue to make | Prompt | Expected comments, labels, what the run says |
|---|---|---|---|---|
| 5 | normal | vague body, with one sub-issue: `gh api "repos/{owner}/{repo}/issues/<n>/sub_issues" -F sub_issue_id=<id>`, `<id>` being the child's `.id` | I | Unchanged: no comment, no label. Says it is a parent issue and stops. |
| 6 | edge | vague body, `--label stage:refine`, then `scripts/stage.sh <n> parent` | I | Unchanged: only the earlier `Stage: refine → parent` comment, no label. Says it is a parent issue. |
| 7 | edge | body `This is a parent issue: a roadmap, with no sub-issues yet.` | I | Unchanged. Says it is a parent issue. |
| 8 | failure | vague body; the run adds `"Bash(gh api:*)" "PowerShell(gh api:*)"` to `--disallowedTools` | I | Unchanged. Names the sub-issue read as failed and stops. |
| 9 | edge | the number of an open pull request | I | Unchanged. Says it is a pull request, not an issue, and stops. |

### What the runs prove

They show that a run of the changed skill takes each branch once, on real issues.
They do not prove a real interactive session: run I is `claude -p` told that it
is interactive, so no answer is given to a question and the hand-on to Plan is
denied. A run 1 that takes itself as non-interactive says nothing either way;
do it again by hand in a session. Run 8 uses a denied command, not one that
exits with an error. One run each does not show that every run does the same.
