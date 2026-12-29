---
name: evidence
description: Run the Evidence stage of the Gimli lifecycle on a GitHub issue. Started by the user, or by /gimli:test handing on after it moves the issue to Evidence. Fills every section of the pull request body except Risk assessment from the issue, the plan, the Build deviation comments and the Test comment, commits image evidence, then marks the pull request ready, moves the issue to Assess and hands on to /gimli:assess.
argument-hint: <issue-number>
---

# /gimli:evidence $ARGUMENTS

You are running the **Evidence** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Evidence
completes the pull request body so a reviewer has everything they need, and
marks the pull request ready. It runs no new tests (that is Test) and leaves
the Risk assessment section alone (that is Assess).

Read the Evidence stage and the Documentation rule in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`,
`.github/PULL_REQUEST_TEMPLATE.md`, and requirement SKILL-4 of
`${CLAUDE_PLUGIN_ROOT}/docs/specs/stage-skills/spec.md` before you start; do not work from memory
of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:evidence`;
- writes a non-interactive run may make, the same as an interactive run:
  - the pull request body, one section at a time (`pr-section.sh`, step 5);
  - commits on the pull request's head branch that add image evidence under
    `docs/changes/<n>-<slug>/evidence/` or `docs/evidence/<n>/` (step 4),
    and a plain `git push` of that branch;
  - one pull request comment headed `## Evidence: blocked`, only after the
    duplicate guard allows it: `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "## Evidence: blocked"`,
    with the pull request's number;
  - `gh pr ready <pr>`;
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> assess` and
    `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build` (a conflict, section 1).

  Nothing else is written in either mode: no issue body edit, no issue
  comment, no label other than the stage move, no other comment heading.

Every comment and body is saved to a file in the scratchpad and passed with
`--body-file`. "Stop" below means: write nothing more, start no other skill,
and go to the report (SKILL-1.8).

## 1. Entry checks

- Find the pull request as `/gimli:test` does:

  ```sh
  gh pr list --state open --search "Closes #<n> in:body" --json number,headRefName,headRefOid,baseRefName,isDraft,body,url
  ```

  Keep only a pull request whose body has `Closes #<n>` followed by a
  non-digit or the end of the line. None: say so and stop. Below, `<pr>` is
  its number, `<base>` its base branch, and `<owner>/<repo>` is
  `gh repo view --json nameWithOwner --jq .nameWithOwner`.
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
- Follow section 9, "A pull request that conflicts", of `../_shared/preamble.md`
  with `<base>`; the stage is `evidence`.

## 2. Inputs

Read the records with `comments.sh`
(`${CLAUDE_PLUGIN_ROOT}/scripts/README.md`, section `comments.sh`), each a command
of its own; they can run side by side:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <n> "## Plan"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Build: deviation"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <pr> "## Test"
```

`newest` exits 1 when there is none. Any other exit status but 0 is a failed
read: say so and stop, never treat it as none. Keep each record's `url` for
linking. The inputs are:

- the issue's acceptance criteria: its `AC<n>:` lines, in order;
- the newest `## Plan`: its
  `### Tests` table and its Documentation entry. For a change folder
  (`docs/changes/<n>-<slug>/` on the branch, which the plan links to), the
  Documentation entry is the "Where it lands" section of its `design.md`;
- every `## Build: deviation` record;
- the newest `## Test` record on the pull request;
- the files the change touches: `git diff --name-only origin/<base>...HEAD`.

**No `## Test` comment:** Test has not passed. Go to step 6 with that as the
only item, naming the missing `## Test` comment; do not write the body.

**Head moved after Test:** the `## Test` comment names the commit it tested.
If `git log <tested>..HEAD` has a commit that touches anything other than the
evidence folders of step 4, the Test result does not cover the head. Go to
step 6 naming the commits, for `/gimli:test` to be run again; do not write the
body.

## 3. Evidence per criterion

For each `AC<n>`, gather its evidence items from three sources:

- the `## Test` comment: its line for `AC<n>`, a command or CI check that
  passed, a `trace.sh` line for a scenario its Tests row names;
- the Tests table row: a test or check named there that the `## Test`
  comment shows passing, or a file it names that the diff changes;
- the diff: a file the criterion or its Tests row names.

Link each item: the `## Test` comment's URL, a CI run link
(`https://github.com/<owner>/<repo>/actions/runs/<id>`), or a file at the
head commit (`https://github.com/<owner>/<repo>/blob/<sha>/<path>`).

A manual or exploratory check the `## Test` comment left for Evidence: run
it now if you can and give the result. If it needs a person, ask the owner in
an interactive run and record their answer with their login; a
non-interactive run cannot, so it counts as no evidence.

A criterion with no item from any source, such as a Tests row that says
`TBD`, is **missing**: its evidence cell begins with the lowercase word
`missing`, followed by what is absent.

## 4. Image evidence

When an item is an image, such as a screenshot the plan or the `## Test`
comment names (SKILL-4.4, design decision 9 of #74):

1. Find the file in the working tree or the repository. Not found: the
   criterion is missing (step 3), and nothing is committed for it.
2. Its place is `docs/changes/<n>-<slug>/evidence/<file>` for a change with
   a folder, otherwise `docs/evidence/<n>/<file>`. If it is already
   committed there, use that commit. Otherwise it is copied there and
   committed (imperative message, `Refs #<n>`, the session's attribution
   lines), then pushed with `git push`, in step 6 or 7, before the body is
   written: a blocked non-interactive run that the guard skips commits
   nothing. If the push fails, go to step 6 with the error.
3. Link it by the commit SHA, never a branch name, so the link survives the
   branch's deletion:

   ```text
   https://github.com/<owner>/<repo>/blob/<sha>/<path>?raw=true
   ```

   `<sha>` is the 40-digit `git rev-parse HEAD` of the commit that added it,
   and `<path>` is percent-encoded (a space is `%20`). In the evidence cell,
   write it as an image: `![<what it shows>](<link>)`.

## 5. The body

Write the content of each section below to a file of its own in the
scratchpad. The files are, in the template's order, `summary.md`, `evidence.md`,
`documentation.md`, `test-output.md`, `limitations.md` and `deviations.md`, all in
one folder. When `/gimli:test` ran `record.sh` in this session, its folder has
`test-output.md` already; use that only when it links the newest `## Test` comment. Step 7 puts them in the body with:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/record.sh" body <n> <pr> <folder>
```

Exit 1: it wrote nothing and says why; put right what a file lacks, or add a missing
section as below, and run it again. When it refuses because the pull request has no check, or one that is not
green, such as after a push of images or with a check that never ran, and in step 6,
put them in with one call per section:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/pr-section.sh" <pr> "## <heading>" <path>
```

Any other refusal, such as a head that moved or a heading that is there twice, and any
other status of `record.sh`: go to step 6 with what it printed.

`pr-section.sh` keeps the heading, the template's HTML comment under it and every
other byte, so the Risk assessment section and the attribution lines stay as
they are. Without a file it prints a section's content. When it says that the
body has no such heading, first add the missing section to the body as the
template has it, `## Risk assessment` included, and run it again. Any other
exit status but 0: go to step 6 with what it printed.

- **Summary:** keep Build's text if it has any; otherwise one or two
  sentences on what changed and why, with any design choices the plan left
  open.
- **Linked issue:** unchanged: `Closes #<n>` as Build left it, and any
  `CI issue: #<ci>` line `/gimli:test` put under it.
- **Acceptance criteria and evidence:** the table, one row per `AC<n>` in
  the issue's order and no other rows, each with its items and links from
  steps 3 and 4. Escape a `|` in a cell as `\|`.
- **Documentation:** one bullet per document the diff updates, as the
  Documentation rule defines documents, each with what changed, starting
  from the plan's Documentation entry. The change folder's own files and the
  evidence folders are the plan and its proof, not documents updated. If the
  diff updates none, write `None, because <reason>` with the plan's reason.
  If the plan gives no reason (a bare `None`, or no entry), the section would
  be empty or a bare `None`: write `None` and go to step 6.
- **Test output:** a link to the `## Test` comment and the head it tested;
  each command with its result and where it ran (in CI, with the job and run
  link, or locally, with why) and each CI check with its run link, or the
  `Setup-change exception:` line; and the `trace.sh` lines the
  comment carries, verbatim, in a fenced block.
- **Known limitations:** deferred steps from the deviation comments,
  scenarios the trace lines show as `not-yet`, each `Never ran:` line of the
  `## Test` comment, checks left undone; else `None`.
- **Deviations from plan:** a digest of every `## Build: deviation` comment,
  one bullet per item with a link to its comment; `None` when there are none.

Exit checks, from the Evidence exit in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`: every `AC<n>`
row has evidence (no cell begins `missing`), and the Documentation section is
neither empty nor a bare `None`. Both hold: step 7. Otherwise: step 6.

## 6. Blocked

A `## Evidence: blocked` comment goes on the pull request. Its first line is
the heading alone; the rest names each `AC<n>` without evidence and what is
absent, says the Documentation section would be empty or a bare `None` when
that is the case, or names the missing `## Test` comment, the moved head or
the failed command, and what would unblock it.

In a non-interactive run, run `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "## Evidence: blocked"`
**before any write of this run**: exit 1, write nothing at all, not the body
and not an image, and quote its `skip:` line in the report; any other status
but 0, write nothing and report the error. Exit 0, or an interactive run:
commit the images that exist (step 4), write the sections (step 5) unless
step 2 said not to or `record.sh` or `pr-section.sh` is what failed, then post the comment, so
it is newer than the body edit.

Either way the pull request stays as it is (a draft is not marked ready),
the issue stays at `stage:evidence`, and no skill is started.

## 7. Ready and hand on

Commit and push the images (step 4), then write the sections (step 5).

Then, in this order:

1. `gh pr ready <pr>`, unless it is already ready. This starts the AI review
   workflow (`${CLAUDE_PLUGIN_ROOT}/docs/ai-review.md`), which runs while Assess is under way. If
   it fails, go to step 6 with the error.
2. Move the stage:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> assess "Evidence complete on PR #<pr>; marked ready for review."
   ```

3. If it posted the `Stage: evidence → assess` comment, hand on: tell the user in a sentence what was finished and what comes next, then invoke the
   Skill tool with skill `gimli:assess` and arguments `<n>`, the number alone.
   Hand on only after a stage move this run made.

## 8. Report

Tell the user: the pull request link, each `AC<n>` with its evidence or what
is missing, the Documentation entry, any image commits, whether the pull
request is ready, the comment posted (or the guard's `skip:` line), and the
stage the issue is now at. If the run was blocked, say what would unblock it.
