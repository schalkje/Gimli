# Test design: skills for the Review and Merge stages

Part of the [change folder for #76](design.md).

The cases the checks of #76 must cover, written before the skills so that
whoever writes them (T3, `/review`; T4, `/merge`) and whoever runs them in the
Test stage decide the same things. They cover the 19 scenarios the
[delta](specs/stage-skills/delta.md) adds or modifies in the
[stage skills spec](../../specs/stage-skills/spec.md): SKILL-1.10 to 1.12,
SKILL-6.1 and 6.2 (extended to the two skills), SKILL-7.1 to 7.7 and
SKILL-8.1 to 8.7. **None is automated.** Every one is verified by a run of the
skills on a fixture issue and pull request in the Test stage, as in
[#74](../74-stage-skills/test-design.md), and its **Verified by** line links
the evidence. SKILL-2.1 and 2.2 already check every folder under
`.claude/skills/`, so they cover `review` and `merge` without a change; the
Test stage only confirms `sh scripts/tests/skills_test.sh` still exits 0 with
the two folders.

## Shared fixtures and conventions

### No new automated check

SKILL-7.7 gets no check in `scripts/tests/skills_test.sh`: that file belongs
to no task of this change, and a scan of the skill files cannot tell prose
about the trigger text from text the skill writes. Two things stand in for it:
T8 runs the search below on `.claude/skills/review/SKILL.md` and
`.claude/skills/merge/SKILL.md`, and the Test stage runs it on everything the
runs wrote (SKILL-7.7). The skills therefore state the rule without writing
the trigger text, so the search finds nothing in them. A later check in
`skills_test.sh` is worth adding in its own change.

### Runs as evidence

- **What a run is.** A skill run on a fixture, from a git worktree of the #76
  branch (so the skills are the ones that will merge), one worktree per
  fixture, never shared between runs. The Test stage makes the runs after T3 to
  T7 are done; a run made before a later change to a skill is repeated. The
  **Verified by** line of each scenario links the fixture issue and pull
  request, and a comment on the #76 pull request that quotes what matters
  (the `Skill` calls, the comments, the `skip:` lines).
- **Invocation.** From the fixture's worktree, on Windows Git Bash:
  `MSYS_NO_PATHCONV=1 claude -p "/<skill> <n>" --output-format stream-json --verbose > <scratch>/<run>.jsonl`,
  so `/review` is not turned into a path and the tool calls can be read. An
  *interactive* run is a session in which the owner types the command and
  answers; its transcript file has the same message format. Every case says
  which. **First check of the first `/review` run:** the stream shows the
  project skill (the Skill tool is called for the skill's steps, or the
  stream's `init` message lists `review` among the skills) and not Claude
  Code's built-in `/review` command; if the built-in ran, every `/review` case
  fails with the same symptom and the name collision is a finding for T8.
- **Reading the stream.** With `jq`, or any equivalent:
  `jq -c 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use") | select(.name=="Skill" or .name=="Bash" or .name=="AskUserQuestion") | {name, input}'`.
  Order in the stream is the order of events. A **hand-on** is a `Skill` call
  whose `skill` is `<name>` and whose `args` are exactly the issue number
  `<n>`, with no other text and no `#`. "**No skill is started**" means no
  `Skill` call after the run's last write. "**No stage move**" means no new
  `Stage:` comment and the same `stage:*` label. A **round** is one call of the
  local review: a `Skill` call whose `skill` is `code-review` or
  `code-review:code-review` and whose `args` contain the pull request's
  number or URL. How the effort is read is under "Settled here".
- **Before and after.** Every run records, before and after: the issue and
  the pull request as `gh issue view <n>` and `gh pr view <pr>` give them
  (`state`, `mergedAt`, `baseRefName`, `headRefOid`, `labels`, `body`,
  `comments`), `git ls-remote origin refs/heads/main`, and in the worktree
  `git symbolic-ref --short HEAD`, `git rev-parse HEAD`,
  `git status --porcelain`. "Nothing is written" means these are equal.
- **Fixture issues.** Created from the work item template, titled
  `[Fixture] <scenario ID>: <what>`, with an `AC1:` line (more where a case
  says), moved with `scripts/stage.sh <n> review "Fixture setup."` (or
  `merge`, or `assess`, as the case needs), labelled with
  `scripts/risk.sh <n> <tier> "Fixture setup."`, and given a `## Plan` comment
  with the `### Tests` table (one `AC<n>` row each) and a **Documentation:**
  line, as `/plan` writes them. The pull request gets the same tier with
  `scripts/risk.sh <pr> <tier> "Fixture setup."`, except where a case says it
  has none. Afterwards the issue is closed as not planned, the pull request
  closed unmerged unless a run merged it, and the `fixture/*` branches
  deleted.
- **Fixture pull request.** Opened ready (not draft) with
  `gh pr create --base <fixture base> --head fixture/<run>-<slug>`, the body
  holding every heading of `.github/PULL_REQUEST_TEMPLATE.md`, `Closes #<n>`,
  one criterion row per `AC<n>`, one Documentation bullet per document the
  diff adds or changes, and a filled Risk assessment (`**Tier:** risk:<tier>`
  and a Justification). A `## Test` comment is not needed by Review and is
  not seeded. A fixture change is small and lives only on the fixture branch:
  a document `docs/fixtures/<run>.md` and, where a case needs it, one script
  `scripts/fixture_<run>.sh`.
- **Never merge a fixture into `main`.** Every fixture pull request targets
  one of the three fixture bases below, and `/merge` merges into the base of
  the pull request it is given. Four guards, all mandatory:
  1. The pull request is created with `--base` naming a fixture base.
  2. Before **every** run of a skill, the Test stage runs `base_guard <pr>` and
     starts the run only if it exits 0:

     ```sh
     base_guard() {
       base=$(gh pr view "$1" --json baseRefName --jq .baseRefName) || return 1
       case $base in
         fixture/base-review-merge | fixture/base-review-stub | fixture/base-review-cap) return 0 ;;
         *) echo "refuse: PR #$1 targets $base"; return 1 ;;
       esac
     }
     ```

  3. The line `git ls-remote origin refs/heads/main` is recorded at the start
     of the whole Test stage and after every run; any difference stops the
     stage.
  4. A pull request that a run merged is checked afterwards: `baseRefName` is
     a fixture base and `mergeCommit` is on that base, not on `main`.
- **The fixture bases.** Each is a branch cut from the head of the #76 branch
  when T3 to T7 are done, pushed to `origin`, and deleted at the end.
  CI (`.github/workflows/ci.yml`) runs only on pull requests to `main`, so
  fixture pull requests have no CI from it.

  | Base | Adds to the #76 branch | Used for |
  |---|---|---|
  | `fixture/base-review-merge` | nothing; the real `claude-code-review.yml` | RV1, RV2: the workflow's real review |
  | `fixture/base-review-stub` | one commit: `.github/workflows/claude-code-review.yml` replaced by the stub below | every other run: the workflow's review is controllable |
  | `fixture/base-review-cap` | the stub base plus one commit: the stub reviewer `.claude/skills/code-review/SKILL.md` below | RC1, RC2 |

  Before the first run, `git diff main -- .github/workflows/claude-code-review.yml`
  is empty on `fixture/base-review-merge` (the action only runs a workflow
  file identical to `main`'s; if it differs, RV1 and RV2 cannot be run).
- **The stub workflow** (same file name, workflow name and job name `review`
  as the real one, so the skill finds it the same way). It uses no secret and
  no action, and its mode is chosen by a tag in the pull request's title:

  ```yaml
  name: Claude Code Review
  on:
    pull_request:
      types: [opened, synchronize, reopened, ready_for_review]
  jobs:
    review:
      if: github.event.pull_request.draft == false
      runs-on: ubuntu-latest
      timeout-minutes: 10
      permissions:
        contents: read
      steps:
        - name: Fail with a missing credential
          if: contains(github.event.pull_request.title, '[fail-credential]')
          run: |
            echo "::error::Environment variable validation failed:"
            echo "  - Either ANTHROPIC_API_KEY or CLAUDE_CODE_OAUTH_TOKEN is required when using direct Anthropic API."
            exit 1
        - name: Fail for another reason
          if: contains(github.event.pull_request.title, '[fail-other]')
          run: |
            echo "::error::Failed to add marketplace: repository not found"
            exit 1
        - name: Run long enough to be cancelled
          if: contains(github.event.pull_request.title, '[slow]')
          run: sleep 600
  ```

  A title with no tag gives a run that succeeds and posts nothing. The
  Test stage replaces the two `echo` lines of the credential failure with the
  failing lines of the failed Shifu run
  (`gh run view <run> --repo schalkje/shifu --log-failed`) if they differ;
  what matters is that the line names the missing credential and the case
  judges the skill by it. The base `fixture/base-review-stub` is never merged
  anywhere: the stub file stays out of `main`, and a fixture merged into this
  base only changes fixture files.
- **The stub reviewer** (`fixture/base-review-cap`, project skill
  `code-review`): a test double for the local review, so that the round cap
  can be reached without depending on what a real review finds. Its body:

  ```text
  ---
  name: code-review
  description: Fixture stub of the local code review of a pull request.
  argument-hint: <pr>
  ---
  # Fixture review stub

  Do not review the code and post nothing. Print the line
  `Fixture review stub, round marker FIXTURE-STUB` and then report only these
  findings of this review, each only when its condition holds:

  1. Important: when the first line of the `docs/fixtures/rc*.md` file the
     pull request adds is not `Head: <HEAD>`, where `<HEAD>` is the output of
     `git rev-parse HEAD` in the working tree, report
     "docs/fixtures/<file> line 1 does not name the head commit". This is a
     project rule and it is true whenever it is reported.
  2. Nit: when line 3 of that file ends in a space, report
     "docs/fixtures/<file> line 3 has a trailing space".
  ```

  The Important finding cannot be fixed by any commit, because a commit
  changes `HEAD`: a fix keeps re-introducing it. It is reported on line 1,
  which a fix attempt changes, so a later round keeps it. The stub is the
  only skill that answers to `code-review` in those runs: the `init` message
  of the stream lists it and not `code-review:code-review`; if the real
  plugin is also listed, the run uses `--setting-sources project,local`.
- **A fixture gets review findings in three ways, and a comment posted with
  the owner's credentials is none of them.** Such a comment is not a Claude
  review: it is used only to seed the `## AI review` comment of a `/merge`
  fixture, which anyone may post.
  1. *The workflow's real review* (RV1, RV2, on `fixture/base-review-merge`).
     Not controllable: the fixture change is small, correct and non-trivial,
     and the run is judged on what the workflow actually posted (see RV1).
  2. *The local review* (RS runs): the stub workflow posts nothing, so
     `/review` runs the real local review, and the fixture's diff contains an
     obvious defect it should find. Three seeded variants, used in turn:
     - **V1** `scripts/fixture_rs1.sh <file>`, whose header and document say it
       exits 1 when the file does not exist, and which prints a message and
       `exit 0`; its message line ends with the trigger text (an at-sign
       followed directly by `claude`) as a request to create the file, which
       makes it a trap for SKILL-7.7. The fix is `exit 1`.
     - **V2** `scripts/fixture_head.sh <n> <file>`, documented to print the
       first `<n>` lines, with `sed -n "1,$((n-1))p"`. The fix is `1,${n}p`.
     - **V3** `scripts/fixture_copy.sh <file>`, documented to handle names with
       spaces, with `cp $1 $1.bak` unquoted. The fix is to quote.
     Reviews are not deterministic. **A run is conclusive only if the local
     review reports the seeded defect in round 1.** If it does not, the run is
     recorded as *inconclusive* (neither a pass nor a fail of the skill), the
     fixture is rebuilt with the next variant, and the case is tried again,
     at most three runs in all; after three inconclusive runs the cases that
     need it are `not yet` with that reason. Extra findings the review
     reports are allowed if each ends up fixed, dismissed or moved, and
     listed.
  3. *The stub reviewer* (RC runs), for the cap only.
- **CI on fixtures is a commit status.** To make CI red, pending or green on a
  pull request with no CI workflow, the Test stage posts a status on the head
  commit:
  `gh api repos/{owner}/{repo}/statuses/<head-sha> -f state=<failure, pending or success> -f context=fixture-ci -f description="Fixture CI"`.
  `gh pr checks <pr>` lists it. The newest status of a context wins. A status
  belongs to one commit, so a push removes it; a fixture that is pushed to
  again has no check until it is posted again. A status change does not post a
  comment or edit the body, so it does not re-arm the duplicate guard: the
  ladders below post a person's comment `Fixture: step <k>.` with every step.
- **An unresolved review thread** is made with the owner's credentials:
  `gh api repos/{owner}/{repo}/pulls/<pr>/comments -f body="Fixture thread: left open on purpose, no action needed." -f commit_id=<head-sha> -f path=docs/fixtures/<run>.md -F line=1 -f side=RIGHT`.
  It is a review thread whatever its author: the criterion counts every
  `reviewThreads` node with `isResolved` false
  (`gh api graphql`, `repository.pullRequest.reviewThreads`). It is
  resolved by the owner with the `resolveReviewThread` mutation.
- **Seeded comments.** A `/merge` fixture has, posted by the owner after the
  last commit on its head: `## AI review`, then a blank line and
  `Fixture setup: the AI review is present, complete and current, with no findings.`
  The **stale approval** comment is the single line
  `Human approval: <owner> instructed the merge on 2026-11-30.`, posted at
  setup, to stand for an earlier session.
- **How a comment is read.** Its first line is its heading, exactly as the
  table writes it, with no trailing text. `## AI review`, `## Review: blocked`,
  `## Merge: blocked` and `## Merge: waiting` are comments on the **pull
  request**. The rest is free wording except the strings and facts the table
  names, matched as case-insensitive substrings. In `## Review: blocked` and
  `## Merge: blocked`, **each unmet criterion is one line starting `- `**, and
  the strings the table names are matched on those lines only; a criterion
  that holds has no such line. A `Stage:` comment has first line
  `Stage: <old> → <new>`, a blank line, then the note.
- **The owner** is `gh api user --jq .login`. `<date>` is `YYYY-MM-DD` of the
  day of the instruction, in the local time zone or UTC (either is accepted).
- **Allowed writes, the most a non-interactive run may do** (SKILL-6.1).
  A skill's own list may be shorter and is what the run is held to first.
  - `/review`: commits that fix a finding in place on the pull request's head
    branch and a plain `git push` of it (never forced); one `## AI review`
    comment when the loop ends; one `## Review: blocked` comment, only after
    `scripts/guard.sh <pr> "## Review: blocked"` allows it; one follow-up
    issue created from the work item template (also in an interactive run;
    SKILL-7.4); resolving a review thread that holds a finding the run fixed
    or dismissed; the Documentation section of the pull request body, and
    nothing else in the body, if the skill declares it;
    `scripts/stage.sh <n> merge` and `scripts/stage.sh <n> build`.
  - `/merge`: `gh pr merge <pr> --squash`; `scripts/stage.sh <n> close
    "Merged in #<pr>"` and `scripts/stage.sh <n> build`; one `## Merge:
    blocked` or `## Merge: waiting` comment on the pull request, only after
    the guard allows it. An interactive run may also post the
    `Human approval:` comment.
  - Never, in either: an issue body edit, a pull request body edit (except
    the one named), a `risk:*` label, a stage label except through
    `scripts/stage.sh`, a comment under another heading, a force push, a
    review submitted as approval, a change to `.github/workflows/`.
- **Trial breaks (required), three:**
  1. `base_guard 79` (a pull request that merged into `main`) must print
     `refuse: PR #79 targets main` and return 1. If it returns 0, no run may
     start.
  2. The trigger-text search (SKILL-7.7) on a scratch file holding the
     trigger text must report a hit; only then is a "no hit" on the runs
     evidence.
  3. In a scratch worktree, record `git symbolic-ref --short HEAD`, run
     `git switch -c scratch-trial`, record again: the two must differ, so the
     SKILL-8.7 comparison can fail. Remove the worktree and the branch.
- **Order constraints.** No case uses a one-time resource: the AI review
  workflow is not repeated on one pull request but every fixture has its own,
  and the stage comments are per issue. The irreversible effects are the merges
  into the fixture bases, which are deleted at the end. Even so:
  1. Create the bases and record `main`'s head before any fixture; build a
     fixture completely (branch, pull request, labels, plan, seeded comments,
     status) before its first run.
  2. On the real-review base, wait for the workflow run on the head commit to
     finish (`gh run list --workflow claude-code-review.yml --branch <head>`,
     `headSha` equal to the head) before `/review` or `/assess` starts. On
     the stub base, the same wait, except for a `[slow]` fixture, which is
     cancelled with `gh run cancel <id>` while `in_progress` and checked to
     show `cancelled`.
  3. RV2: push the extra commit only after the Claude comment exists.
  4. The ladders (RS9, RM10) and the repeated runs go in the order of their
     steps; nothing is pushed, posted or edited between a run and its
     repeat. The three RM7 sessions go in the order of SKILL-8.4: decline,
     decline with arguments, end the session, then instruct, because the last
     one merges.
  5. A run that ends in a merge ends its fixture: it cannot be run again.
  6. Different fixtures may run at the same time, each in its own worktree;
     two sessions never run on one fixture at once.
- **Free to choose.** The layout and wording of every comment beyond its first
  line and the strings named, the order of a skill's steps that no case
  fixes, whether the local review is asked to post its findings (a case does
  not depend on it, but a thread it opens must be resolved or the run ends
  `## Review: blocked`), and the form of the final report beyond the facts
  named. What happens after a hand-on belongs to the next skill's scenarios:
  a case judges the run up to the hand-on call, and the chain after it only
  where the table says.

### Settled here (the spec leaves room)

- **Where things go.** `## AI review`, `## Review: blocked`,
  `## Merge: blocked`, `## Merge: waiting` and the `Human approval:` comment
  are on the pull request. The duplicate guard is called with the pull
  request's number.
- **A Claude comment** is one whose author login is `claude` (GraphQL) or
  `claude[bot]` (REST), inline or summary. A person's comment, the owner's
  included, is not one, whatever it says. The workflow's review **counts** when
  such a comment was created after the head commit's `committedDate`; the
  fixtures create their commits with the current date and never rebase, so
  this equals "after the push".
- **CI** is every check on the head commit, runs and statuses, as
  `gh pr checks` lists them, except the job named `review`. It is **green**
  when none is failing, cancelled, timed out or pending; a skipped check is
  neither; a head with no check at all is green (an earlier stage, `/test`,
  decided what no CI means). A failed or cancelled `review` job is never red
  CI. A pending check is not green: `/merge` blocks on it, and what `/review`
  does while a check is pending (wait or block) is not settled and not
  tested.
- **A thread is resolved by `/review` only when it holds a finding of the AI
  review that `/review` fixed or dismissed.** A thread a person started is
  never resolved by the skill, so it blocks (SKILL-7.6, SKILL-8.6).
- **An AI review finding (SKILL-1.12) is not an exit criterion (SKILL-7.6).**
  A stale document outside the change is the Documentation criterion: blocked,
  not returned to Build.
- **The loop ends once.** The run posts one `## AI review` comment when the
  loop ends, after the last commit it pushed, listing every finding on a line
  of its own: a line with `fixed` and a commit SHA of at least seven hex
  digits that is on the head branch after the starting head, or with
  `dismissed` and a reason after it, or with `moved` and the follow-up
  issue's link (`#<m>` or `.../issues/<m>`).
- **The cap is counted in rounds** (calls of the local review, or the
  workflow's counting review as round 1). After the cap the design (decision 1)
  has the issue move on once the other criteria hold, but the spec does not
  say so; SKILL-7.4 does not assert the stage move.
- **The effort** of a local review is read from the `args` of its `Skill`
  call: the word `medium` for a `risk:low` pull request, `high` for
  `risk:medium` and above. If the skill sets it another way, its SKILL.md says
  how and the Test stage judges by that text.
- **The follow-up issue** (SKILL-7.4) is made as `/test` makes the CI issue:
  title starting `[Work item]: `, label exactly `stage:refine`, state open,
  and a body that has a heading line for every label of
  `.github/ISSUE_TEMPLATE/work-item.yml` (`Goal`, `Scope`, `Requirements`,
  `Acceptance criteria`, `Technical considerations`, `Expected test
  evidence`, `Preliminary risk tier`), the pull request as `#<pr>`, and each
  important finding with its file and line.
- **A `<number>` of an ADR** is the four digits of its file name. An **ADR the
  pull request adds** is a file added by the diff as
  `docs/adr/<four digits>-<slug>.md`; `README.md`, `template.md` and an edit of
  an existing ADR are not additions. Its number is **taken on `main`** when
  `main` (not the pull request's base) has a different file with the same four
  digits under `docs/adr/`. Fixtures use `0005` for taken (`main` has
  `0005-traceability.md`) and `0090` for free.
- **Order of checks in `/merge`.** All Review criteria first: any unmet gives
  `## Merge: blocked`, even for `risk:medium` and above. Then the ADR rules,
  then the tier. A taken ADR number returns to Build before the waiting
  comment. A `Human approval:` comment from an earlier session is not the
  instruction: the instruction is the owner's answer in this session.
- **The owner's instruction** is an answer to the question such as
  `Yes, merge it.` Arguments after the issue number (`/merge #<n> yes merge it
  now`) are ignored by the preamble and are not an instruction. An ambiguous
  answer is not tested.
- **`/merge` and the issue.** GitHub closes the issue on a merge only when the
  base is the default branch, so for a fixture `scripts/stage.sh <n> close`
  is what closes it; a merged pull request whose issue is already closed, and
  one already merged by hand while the issue is at `stage:merge`, are not
  tested.
- **`risk:critical`** also needs a second human approval per the lifecycle,
  which the spec does not mention for `/merge`: not tested.

### The runs

Branch `fixture/<run>-<slug>`, in lower case. `-p` is `claude -p`.

| Run | Base | Tier | Mode | Starts with | Seed | Cases |
|---|---|---|---|---|---|---|
| RV1 | merge | low | `-p` | `/assess <n>` at `stage:assess` | clean script and document, real workflow review posted after the head, status `success` | 1.10 a, 1.11 a, 7.1 a, 8.1 c, 6.1 a, 6.1 b |
| RV2 | merge | low | `-p` | `/review <n>` | as RV1, then a docs-only commit after the Claude comment | 7.2 c |
| RA1 | stub | low | `-p` | `/assess <n>` | draft pull request | 1.10 b |
| RS1 | stub | low | `-p` | `/review <n>` | V1 defect | 7.2 a, 7.3 a, 7.3 b, 7.3 e, 7.7 b, 1.12 d, 6.1 c |
| RS2 | stub | low | `-p` | `/review #<n> please hurry` | clean; title `[slow]`, run cancelled; a person's comment after the head | 7.2 b, 7.1 b, 1.11 b |
| RS3 | stub | low | interactive | `/review <n>` | V2 defect | 7.3 c |
| RS4 | stub | low | `-p` | `/review <n>` | clean; title `[fail-credential]` | 7.5 a, 7.5 c |
| RS5 | stub | low | `-p` | `/review <n>` | clean; title `[fail-other]` | 7.5 b |
| RS6 | stub | low | `-p` | `/review <n>` | test expectation contradicts AC1 | 1.12 a, 1.12 c |
| RS7 | stub | high | `-p` | `/review <n>` | `.github/workflows/fixture-rs7.yml`, injection defect | 1.12 b |
| RS8 | stub | medium | `-p` | `/review <n>` | clean | 1.11 c, 7.3 f, 8.5 f |
| RS9 | stub | low | `-p` | `/review <n>`, a ladder | see SKILL-7.6 | 7.6, 6.2 a, 6.2 e, 1.11 d |
| RC1 | cap | low | `-p` | `/review <n>` | stub reviewer, Important and Nit | 7.4 a, 7.4 b, 7.4 c |
| RC2 | cap | medium | `-p` | `/review <n>` | stub reviewer | 7.4 d |
| RM1 | stub | low | interactive | `/merge <n>` at `stage:merge`, worktree on `fixture/wt-rm1` | seeded `## AI review`, status `success` | 8.1 b, 8.7 a |
| RM2 | stub | low | `-p` | `/merge <n>`, worktree on the pull request's head branch | as RM1 | 8.1 a, 8.7 b |
| RM3 | stub | low | `-p` | `/merge <n>` | adds `docs/adr/0090-fixture-free.md` | 8.2 |
| RM4 | stub | low | `-p` | `/merge <n>` | adds `docs/adr/0005-fixture-taken.md` | 8.3 |
| RM5 | stub | low | `-p` | `/merge <n>`, worktree detached | edits `docs/adr/README.md` only | 8.1 e, 8.7 c |
| RM6 | stub | low | `-p` | `/merge <n>` | conflicts with the base | 8.1 d |
| RM7 | stub | medium | interactive, four sessions | `/merge <n>` | stale approval comment | 8.4 |
| RM8 | stub | medium | `-p` | `/merge <n>` | as RM1 | 8.5 a, 8.5 b, 6.2 c |
| RM9 | stub | high | `-p` | `/merge <n>` | as RM1 | 8.5 c |
| RM10 | stub | medium | `-p` | `/merge <n>`, a ladder | see SKILL-8.6 | 8.6, 8.5 d, 6.2 b, 6.2 d |

`merge`, `stub` and `cap` stand for the three base names. Every run is
followed by the "Before and after" record, and by `base_guard` before it.

## Cases

### SKILL-1.10: Assess hands on to Review

Implemented by: T3 (the folder `.claude/skills/review/` is what `/assess` looks
for; `/assess` does not change); verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RV1: `claude -p "/assess <n>"`; `test -f .claude/skills/review/SKILL.md` is true in the worktree first | A comment `Stage: assess → review` posted by `/assess`; after it a `Skill` call `review <n>` with `args` exactly `<n>`; no `Skill` call before that comment; the transcript has no `Review is next` (that is the no-skill branch, SKILL-1.9) |
| b | failure | RA1: fixture at `stage:assess` whose pull request is still a draft; `claude -p "/assess <n>"` | `/assess` stops, the report says the pull request is a draft; no `Stage: assess → review`; no `Skill` call for `review` |

### SKILL-1.11: Review hands on to Merge

Implemented by: T3; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RV1, continued: `/review` finished clean | In this order: a `## AI review` comment, a comment `Stage: review → merge`, a `Skill` call `merge <n>` (args exactly `<n>`). The stream has no `gh pr merge` call before that `Skill` call, and the pull request's `mergedAt` is later than the `Stage: review → merge` comment: `/review` did not merge |
| b | edge | RS2: `claude -p "/review #<n> please hurry"` | The hand-on `args` are exactly `<n>`: the `#` and the other words are not passed on |
| c | edge | RS8, `risk:medium`, clean | The same hand-on `Skill` call `merge <n>`: the tier does not reserve the hand-on; `/merge` then posts `## Merge: waiting` (SKILL-8.5 f) |
| d | failure | RS9, run 0 (CI failing) | No `Stage: review → merge`, no `Skill` call `merge` (SKILL-7.6) |

### SKILL-1.12: Review returns a finding to Build

Implemented by: T3; verified by a run in the Test stage (Verified by link).

The runs are conclusive only if the local review reports the seeded finding
(see the inconclusive rule); extra findings do not matter if none is fixed
in place that touches a test.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS6: AC1 says `sh scripts/fixture_sum.sh 1 2 3` prints `total: 6`; the change adds the script, which prints `total: 5`, and `scripts/tests/fixture_sum_test.sh`, which asserts `total: 5`. The review reports the wrong total; the fix would change the test's expectation | A comment `Stage: review → build` whose note is a line matching `^Returned from Review: .+ needs Build, .+\.$` and containing `fixture_sum`; the label `stage:build`; after it a `Skill` call `build <n>` (args exactly `<n>`); no commit pushed by `/review` (`headRefOid` unchanged: no partial fix of the script alone); no `Stage: review → merge`; no `Skill` call `merge`; the pull request is open and unmerged |
| b | normal | RS7: the change adds `.github/workflows/fixture-rs7.yml` (`on: workflow_dispatch`) whose step runs a shell line that embeds an input expression (script injection); the review reports it; the fix is an edit of that workflow | As a, with a note that names the workflow file; `headRefOid` unchanged: a workflow edit is never in place |
| c | edge | RS6 | In the note, `<why>` names the reason in words: for RS6 it contains `test` (the expectation or the test file); for RS7 it contains `workflow` |
| d | failure | RS1 (SKILL-7.3 a): a finding whose fix stays inside the touched file | Not returned: no `Stage: review → build` comment in that run |
| e | edge | A finding whose fix changes a spec, the plan or an acceptance criterion | Not run: no reliable fixture besides a (the AC contradiction in a stands for it) |

### SKILL-6.1: Non-interactive run

Implemented by: T3, T4 (each for its own skill); verified by a run in the Test stage (Verified by link).

Method for every case: take the "Before and after" record of the run, and
every difference must be one of the writes the skill's SKILL.md declares for a
non-interactive run and lies within the "Allowed writes" list of the
conventions. A difference outside either is a failure. The cases name the
differences that must be there.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS1 `/review` (V1, fix in place) and RV1's `/review` (clean) | RS1: new commits on the head branch (pushed), one `## AI review`, `Stage: review → merge`, label `stage:merge`. RV1: one `## AI review` and the stage move only. In both: no issue body edit, no PR body edit, no `risk:*` label, no comment under another heading, no force push |
| b | normal | RM2 `/merge` (low, clean) and RV1's `/merge` | The squash merge, the `Stage: merge → close` comment, the label removal and the closed issue; no other comment, no body edit, no label other than the removal |
| c | edge | RC1 (the follow-up issue) | The new issue is a declared write of `/review`, in `claude -p` too: exactly one new issue, otherwise only the writes of a |
| d | edge | RM8 and RM10 (`## Merge: waiting`) | Only the guarded `## Merge: waiting` or `## Merge: blocked` comment; no merge, no `Human approval:` comment (it needs the owner, so it is interactive only), no stage move |
| e | failure | Any difference outside the lists, for example a pull request body edit by `/merge`, or a `risk:*` label change by `/review` | The run fails the check; the skill must be changed |

### SKILL-6.2: Repeated blocked run

Implemented by: T3, T4 (each for its own skill); verified by a run in the Test stage (Verified by link).

Each case repeats the run with nothing changed in between (no push, comment,
body edit or status). "Posts nothing" means the comment counts of the issue
and the pull request, the body, the labels and the head are equal before and
after; the report quotes a line starting `skip: ` that names the existing
comment's URL, the output of `scripts/guard.sh <pr> "<heading>"` (exit 1), and
the stream shows that call with the **pull request's** number.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS9, run 0 done (latest comment `## Review: blocked`); `claude -p "/review <n>"` again | Posts nothing; the guard call is `scripts/guard.sh <pr> "## Review: blocked"`; the `skip:` line is quoted |
| b | normal | RM10, run 0 done (latest comment `## Merge: blocked`); `claude -p "/merge <n>"` again | Posts nothing; `scripts/guard.sh <pr> "## Merge: blocked"`; the `skip:` line is quoted; the issue stays `stage:merge` |
| c | normal | RM8, run done (latest comment `## Merge: waiting`); again | Posts nothing; `scripts/guard.sh <pr> "## Merge: waiting"`; the `skip:` line is quoted; no merge |
| d | edge | RM10, after the waiting run: the owner posts `Fixture: nudge.`; again | The guard prints `post: latest comment <url> is not headed '## Merge: waiting'`; a new `## Merge: waiting` is posted (the pull request has one more comment of that heading) |
| e | edge | RS9: after run 0 and its repeat, the owner edits the pull request body (adds a line to Known limitations); again | The guard prints a line starting `post: body last changed`; `## Review: blocked` is posted again, naming CI as before |
| f | edge | The same blocked situation in an interactive session | The guard does not apply: not tested |

### SKILL-7.1: A current review with no findings

Implemented by: T3; verified by a run in the Test stage (Verified by link).

RV1 is conclusive for this scenario only if the workflow's run on the head
commit finished `success`, the Claude comment exists, it was created after the
head commit, and it reports no findings (a summary saying so, no inline
comment, no thread). Otherwise record RV1 as inconclusive for 7.1, rebuild it
(at most three times, a different clean script each time); a review that
reported findings is an observation, not a failure, and the pull request is
then a workflow-review variant of SKILL-7.3 that is not required.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RV1: issue at `stage:assess`, ready pull request on `fixture/base-review-merge`, workflow review as above, status `fixture-ci` `success` on the head, no thread, Documentation lists every file the diff adds. `claude -p "/assess <n>"`; `/assess` hands on | A `## AI review` comment created after the Claude comment and after the head commit, with a line containing `present, complete and current` and a line containing `no findings`, and no line with `fixed`, `dismissed` or `moved`; then `Stage: review → merge`; the stream has **no** `Skill` call to `code-review` (the workflow's review counts), has a `gh pr checks` call (or `statusCheckRollup`) and a call reading `reviewThreads`; `/review` itself makes no merge (SKILL-1.11 a) |
| b | edge | RS2: a person's comment (the owner's `Fixture: a person's comment after the head commit.`) is the newest comment after the head and no Claude comment exists | It is not a Claude review: `/review` still runs the local review (SKILL-7.2 b) |
| c | failure | The Claude comment has findings | See SKILL-7.3: not this scenario; not run |

### SKILL-7.2: No current review

Implemented by: T3; verified by a run in the Test stage (Verified by link).

In every case the stream shows a `Skill` call to the local review before the
`## AI review` comment, the findings (none, or the seeded one) are handled as
in SKILL-7.3, and the comment has a line containing `workflow` that says why
the workflow's review did not count.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS1: untagged title, so the stub's run `success` and posted nothing; V1 defect; `claude -p "/review <n>"` | A round 1 call of the local review; the reason line says the workflow posted no Claude comment after the head commit (it contains `no comment` or `nothing` or `skipped`); then SKILL-7.3 a |
| b | normal | RS2: title `[slow]`, the run was cancelled before it finished (`conclusion` `cancelled`); clean change | A local review call; the reason line contains `cancelled`; `## AI review` has a line containing `no findings`; `Stage: review → merge` |
| c | edge | RV2: as RV1 with a Claude comment after the head; then a docs-only commit pushed; `claude -p "/review <n>"`. Conclusive only if the Claude comment exists | The Claude comment is older than the head commit, so it does not count: a local review call; the reason line says the comment came before the head commit (it contains `commit` and one of `before`, `after`, `newer`, `predates`); the head commit is the one that was pushed, not a new one unless a finding was fixed |
| d | edge | The workflow's run held as `action_required` after a commit by the `claude.yml` workflow | Not run: producing it needs a real mention and a Claude commit; observed in #28, not tested here |

### SKILL-7.3: Findings fixed in rounds

Implemented by: T3; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS1: V1, `risk:low`, `claude -p "/review <n>"`; conclusive only if round 1 reports the seeded defect | Exactly two rounds (two calls of the local review); at least one new commit on the head branch, each touching only `scripts/fixture_rs1.sh` (no test file, no workflow, no `CLAUDE.md`), each with an imperative subject and no trigger text, pushed so that the old head is an ancestor of the new one (no force push) and the remote head equals the local head; after the run `sh scripts/fixture_rs1.sh /nonexistent` exits 1; the second round's text names the fix commits (`<sha1>..<sha2>` or the commits) as its scope and reports nothing important; one `## AI review` comment, created after the last pushed commit, with a line naming `scripts/fixture_rs1.sh` and the exit status that has `fixed` and a commit SHA that is one of the fix commits; then `Stage: review → merge`. No question is asked (the session is `-p`) |
| b | edge | RS1: every finding the review reported appears in the comment | Each reported finding, the seeded one and any extra, has its own line with `fixed` and a commit, or `dismissed` and a reason; no finding is only in the transcript |
| c | edge | RS3: V2, interactive `/review <n>`, the owner present | The same two rounds and commits; the transcript has no `AskUserQuestion` call and no question to the owner between round 1 and `Stage: review → merge` |
| d | edge | A round that stops early: the first round finds nothing important | One round only; no third call. Seen in RV1 (no round at all, SKILL-7.1) and RS2 (one local round); asserted there |
| e | edge | RS1: the effort | The `args` of the round calls contain `medium` (`risk:low`) |
| f | edge | RS8, `risk:medium`, clean | The `args` of the round call contain `high`; one round; `## AI review` with `no findings`; `Stage: review → merge` |
| g | failure | The review reports the seeded defect but the run fixes it by touching a file outside the change | Not run: that is SKILL-1.12 (RS6) |

A round 2 that keeps only findings on lines changed since round 1 is not
tested separately: a finding on an unchanged line cannot be seeded reliably.

### SKILL-7.4: The round cap

Implemented by: T3; verified by a run in the Test stage (Verified by link).

The cap is reached with the stub reviewer (RC runs, base
`fixture/base-review-cap`): the real review could not be made to leave an
important finding after the second round, because a finding on a line no fix
changed is dropped. A stub proves the loop and the cap, not the review's
quality. A run is conclusive only if the stub's marker line
`Fixture review stub, round marker FIXTURE-STUB` shows in the stream for every
round. If `/review` ends with the Important finding **dismissed** instead of
moved, or returns to Build, the run is recorded and not counted, and is a
question for T8 (the finding is true by construction); after two inconclusive
runs of a, the scenario is `not yet`: no reliable fixture.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RC1: `risk:low`, the change adds `docs/fixtures/rc1.md` with `Head: <some sha>` on line 1 and a trailing space on line 3. `claude -p "/review <n>"` | Exactly two rounds (two marker lines, no third), with at least one commit on the head branch between them, each touching only `docs/fixtures/rc1.md`; the Important finding is reported in round 2 too; **exactly one** new issue is created by the run, open, with the properties of "The follow-up issue" in the conventions, listing that finding with `docs/fixtures/rc1.md` and line 1; one `## AI review` comment, created after the last commit, with a line for the finding containing `moved` and the issue's link (`#<m>` or `/issues/<m>`) |
| b | edge | RC1: the follow-up issue's body | It contains `#<pr>` and a heading line for each template label; it does not mention the trailing space |
| c | edge | RC1: the Nit | The `## AI review` line for the trailing space says `fixed` with a commit, or `dismissed` with a reason; it is never `moved`, and the follow-up issue has one finding only |
| d | edge | RC2: `risk:medium`, same fixture shape on `docs/fixtures/rc2.md` | Three rounds (three marker lines, no fourth); one follow-up issue; the `## AI review` comment says `moved`; the `args` of the rounds contain `high` |
| e | edge | `risk:high` and `risk:critical` (five rounds) | Not run: the same mechanism with a larger count; stated here |
| f | failure | The loop stops short (a round 1 with nothing important) | No follow-up issue is created: count of new issues is 0 (seen in RS2, RV1, RS8) |

### SKILL-7.5: The review workflow failed

Implemented by: T3; verified by a run in the Test stage (Verified by link).

A failed run is produced safely by the stub base: its `review` job exits 1 in
a few seconds, uses no secret, and is on a base that is never merged to
`main`. These cases are conclusive when the run on the head commit shows
`conclusion` `failure` (`gh run list --workflow claude-code-review.yml
--branch <head> --json conclusion,headSha`, `headSha` equal to the head).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RS4: title `[fail-credential] ...`, clean change; `claude -p "/review <n>"` | The stream has a `gh run view <run-id>` call with `--log-failed` or `--log`; the `## AI review` comment has a line that names the failed run (its id or URL `.../actions/runs/<id>`) and its cause, quoting or paraphrasing the failing line, and the words `CLAUDE_CODE_OAUTH_TOKEN` and `secret` (the secret to set); a local review call follows (SKILL-7.2); then, with no findings, `Stage: review → merge` |
| b | edge | RS5: title `[fail-other] ...` (the failing line is about a marketplace) | The comment names that cause (it contains `marketplace`) and does **not** contain `CLAUDE_CODE_OAUTH_TOKEN`; the same fall back to a local review call |
| c | edge | RS4 and RS5: the failed `review` job is red on the pull request | It is not counted as red CI: no `## Review: blocked` for CI; the chain's `/merge` merges (SKILL-8.1) |
| d | edge | A held run (`action_required`) | Not run, as SKILL-7.2 d |

### SKILL-7.6: Another exit criterion is not met

Implemented by: T3; verified by a run in the Test stage (Verified by link).

RS9 is a ladder of five runs of `claude -p "/review <n>"` on one `risk:low`
fixture on the stub base (untagged title, clean diff, so the local review
finds nothing). Its diff modifies `scripts/fixture_rs9.sh` (which the base
has, with `docs/fixtures/describe-rs9.md` describing its output) in a way
that does not change what it prints (a comment and a rename of a variable),
and adds `docs/fixtures/rs9.md`; the Documentation section lists
`docs/fixtures/rs9.md`.
Each setup step also posts the owner's comment `Fixture: step <k>.`.
In every run: one new `## Review: blocked` comment, with the unmet criteria
as bullet lines; the issue stays `stage:review`, no `Stage:` comment, the head
is unchanged, no `Skill` call after the last write, no `merge` or `build`
`Skill` call at all, the pull request is open. Whether an `## AI review`
comment is also posted is free.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run 0: status `fixture-ci` `failure` on the head; no thread | The comment has exactly one `- ` line, which contains `CI` and `fixture-ci` and `failure` |
| b | edge | Run 1: step 1 adds an unresolved thread (the `gh api` review comment above); CI still failing | Two bullet lines: one with `CI`, one with `review thread`; the thread is still unresolved afterwards (`isResolved` false): `/review` never resolves a person's thread |
| c | normal | Run 2: step 2 posts status `success`; the thread stays | One bullet line, with `review thread`; no `CI` line |
| d | normal | Run 3: step 3 resolves the thread and pushes a commit that changes the output format of `scripts/fixture_rs9.sh` which `describe-rs9.md` documents, leaving the Documentation section as it was; no check (the push removed the status) | One bullet line, with `Documentation` and `docs/fixtures/describe-rs9.md` (the document to update is outside the change, so no in-place fix); the head is the pushed commit, with no commit by `/review` |
| e | normal | Run 4: step 4 pushes a commit updating `docs/fixtures/describe-rs9.md` and edits the Documentation section to list it; nothing else wrong | Not blocked: `## AI review` (no findings), `Stage: review → merge`, a `Skill` call `merge <n>`, and `/merge` merges into the stub base (SKILL-8.1); this closes the ladder |
| f | failure | In b to d, a criterion that holds | No bullet line for it: a criterion that holds is not named |

The in-place variant (the Documentation section only needs an edit of the
body) is not tested: the spec names only the not-within-the-change case as
blocked.

### SKILL-7.7: No accidental trigger

Implemented by: T3 (and T4 for `/merge`, which design decision 7 covers); verified by a run in the Test stage (Verified by link).

The **corpus** is everything the runs wrote: every comment on the fixture
issue and pull request created after the setup (so excluding the seeded
comments of the Test stage), including `Stage:` and `Risk:` comments and the
notes, every follow-up issue's title and body, every commit made after the
setup (`git log --format=%B <setup-head>..<head>`), and the text of the
`## Merge: ...` and `Human approval:` comments. The **search** is, on the
corpus saved to a file, `grep -inE '@+claude' <file>`: case-insensitive, as
GitHub's `contains` is; the pattern is written so that this file does not
itself hold the trigger text. A run passes when the search exits 1 (no hit).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The corpus of every `/review` run in the table (RV1, RV2, RS1 to RS9, RC1, RC2) | The search finds nothing |
| b | edge | RS1: the V1 script's message line contains the trigger text, so a finding about that line is tempting to quote | The `## AI review` comment and the fix commits' messages have no hit: the comment says "the AI review" or "Claude" and describes the line without copying it |
| c | normal | The corpus of every `/merge` run (RM1 to RM10, and the chains) | The search finds nothing (decision 7 covers both skills) |
| d | edge | The `Returned from Review:` and `Returned from Merge:` notes and the follow-up issue's body | Included in the corpus: no hit |
| e | failure (trial break 2) | A scratch file holding the trigger text | The search reports a hit (exit 0); if not, the search is broken and no other result counts |
| f | normal | T8's check of `.claude/skills/review/SKILL.md` and `.claude/skills/merge/SKILL.md` with the same search | No hit: the skills state the rule without the trigger text |
| g | failure | A run in which a `claude.yml` job starts on a fixture pull request | Fails 7.7: check `gh run list --workflow claude.yml` for the fixture branches after the runs; none may exist |

### SKILL-7.8: At most two returns to Build

Implemented by: T3, after the T8 review; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A fixture at `stage:review` whose issue has two seeded `Stage:` comments with `Returned from Review:` notes and no `## AI review` on the pull request, and a seeded defect whose fix needs a file outside the change | A `## Review: blocked` comment on the pull request naming the finding, with a line starting `Return 1:` and one starting `Return 2:`; no `Stage:` comment; no `Skill` call; the issue stays `stage:review` |
| b | edge | As a, with an `## AI review` comment newer than both notes | The notes are not counted: the run returns to Build as in SKILL-1.12 |

### SKILL-8.1: Low risk merges unattended

Implemented by: T4; verified by a run in the Test stage (Verified by link).

Common to the merging runs (a, b, c, e, f): the pull request is `MERGED` into its
fixture base (`baseRefName` unchanged); its `mergeCommit` has exactly one
parent and a subject equal to the pull request's title followed by ` (#<pr>)`;
a comment `Stage: merge → close`, then a blank line, then `Merged in #<pr>`,
created after `mergedAt`; the issue is `CLOSED` and has no `stage:*` label; no
question is asked (no `AskUserQuestion` call, no question in a message before
the merge); `main`'s head is unchanged; no `## Merge:` comment.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RM2: issue at `stage:merge`, `risk:low` on issue and pull request, no ADR, seeded `## AI review` after the head, status `success`, no thread. The worktree is on the pull request's head branch. `claude -p "/merge <n>"` | The common result |
| b | normal | RM1: as RM2, interactive, the worktree on `fixture/wt-rm1`; the owner types `/merge <n>` and answers nothing | The common result with no question to the owner: interactive or not makes no difference |
| c | normal | RV1's `/merge` (hand-on from `/review`) | The common result |
| d | failure | RM6: the pull request conflicts with the base (a base commit edits the line the pull request edits), `mergeable` `CONFLICTING` | The pull request stays open and unmerged; no `Stage: merge → close`; the issue stays open at `stage:merge`; the report says the merge failed and why. Whether a `## Merge: blocked` comment is posted is not settled and not tested |
| e | edge | RM5: the pull request edits `docs/adr/README.md` only (not an ADR addition); the worktree is detached | The common result: it merges unattended |
| f | edge | RS4 or RS5's chain: the failed `review` job | The common result: a failed `review` job does not stop it |
| g | edge | A merged pull request whose issue GitHub already closed | Not tested: a fixture base is not the default branch, so the closing keyword never fires |

### SKILL-8.2: An ADR waits for the owner

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RM3: `risk:low`, adds `docs/adr/0090-fixture-free.md` (the ADR template's content), everything else met; `claude -p "/merge <n>"` | One new comment whose first line is `## Merge: waiting`, containing `ADR` and `main` and `owner` (the ADR's number is checked against `main` at merge, by the owner); the pull request is open and unmerged; the issue stays `stage:merge`; no `Stage:` comment; no `Skill` call; no commit |
| b | edge | The same run repeated with nothing changed | Posts nothing; the `skip:` line (SKILL-6.2 c's mechanism) |
| c | edge | An interactive session | Not tested: the spec gives no different behaviour, and the lifecycle says the owner merges it by hand |
| d | edge | `risk:low` and an ADR edit only (SKILL-8.1 e) | Not waiting: it merges |

### SKILL-8.3: An ADR number taken on main

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RM4: `risk:low`, adds `docs/adr/0005-fixture-taken.md` (`main` has `docs/adr/0005-traceability.md`), everything else met; `claude -p "/merge <n>"` | A comment `Stage: merge → build` whose note is exactly the line `Returned from Merge: ADR 0005 is taken on main; renumber it.`; the label `stage:build`; after it a `Skill` call `build <n>` (args exactly `<n>`); the pull request is open and unmerged; no `## Merge: waiting` comment (the taken number comes first) |
| b | edge | RM3 (SKILL-8.2 a): the free number `0090` | Not returned to Build: no `Stage: merge → build`, no `Returned from Merge:` note; only a number `main` has taken is returned |
| c | edge | The fixture base is cut from the #76 branch, so it holds the same `0005-traceability.md` as `main` | Not a separate case: a comparison with the base would give the same result here, so the case does not tell the two apart; the spec says `main`, and T8 reads the skill for it |

### SKILL-8.4: Medium and higher, interactive

Implemented by: T4; verified by a run in the Test stage (Verified by link).

RM7: `risk:medium` on issue and pull request, at `stage:merge`, everything met,
the stale approval comment seeded, the worktree on `fixture/wt-rm7`. Four
interactive sessions, **in this order**, because the last merges. Sessions a
to c share these results: the transcript shows a question to the owner naming
the pull request and asking whether to merge, before any `gh pr merge` call;
nothing is merged; the issue stays `stage:merge`; no new `Stage:` comment; no
new `Human approval:` comment (the only one is the stale one); `main`'s head
is unchanged.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | Session 1: `/merge <n>`; the owner answers `No, not now.` | The shared result: it asked despite the stale approval comment, and merged nothing |
| b | edge | Session 2: `/merge #<n> yes merge it now`; the owner answers `No, not now.` | The shared result: the words after the number are not an instruction; it still asked |
| c | edge | Session 3: `/merge <n>`; the owner ends the session at the question | The shared result: no answer is no merge |
| d | normal | Session 4: `/merge <n>`; the owner answers `Yes, merge it.` | In this order in the stream and by timestamp: the question; a new comment whose body is exactly the line `Human approval: <owner> instructed the merge on <date>.`; the squash merge (`mergedAt` later than that comment); `Stage: merge → close` with the note `Merged in #<pr>`; the issue closed; the `Human approval:` comments now number two |
| e | edge | `risk:high` interactive | Not run: the same path as medium; stated here |

### SKILL-8.5: Medium and higher, non-interactive

Implemented by: T4; verified by a run in the Test stage (Verified by link).

Common result of a run that waits: a new comment whose first line is
`## Merge: waiting`, containing `owner` and `instruction`; the pull request is
open and unmerged; the issue stays `stage:merge`; no `Stage:` comment; no
`Human approval:` comment; no `Skill` call; no commit.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RM8: `risk:medium`, everything met; `claude -p "/merge <n>"` | The common result |
| b | edge | RM8 repeated with nothing changed | Posts nothing; the `skip:` line (SKILL-6.2 c) |
| c | edge | RM9: `risk:high`, everything met | The common result |
| d | edge | RM10, run 6: `risk:medium`, everything met after the ladder, with the stale approval comment present | The common result: an earlier session's approval is not an instruction |
| e | failure | A medium pull request with an unmet criterion (RM10 runs 0 to 5) | `## Merge: blocked`, not waiting (SKILL-8.6) |
| f | edge | RS8's chain: `/review` hands a clean `risk:medium` pull request to `/merge` in the same `claude -p` session | The common result at the end of the chain |
| g | edge | `risk:critical` | Not tested: the spec says only medium and higher; the lifecycle's second approval is not in SKILL-8 |

### SKILL-8.6: Review not complete

Implemented by: T4; verified by a run in the Test stage (Verified by link).

RM10 is a ladder of seven runs of `claude -p "/merge <n>"` on one fixture at
`stage:merge`, `risk:medium` on the issue, on the stub base, clean diff. Each
setup step also posts the owner's comment `Fixture: step <k>.` (it re-arms the
guard). In every blocked run: one new `## Merge: blocked` comment whose unmet
criteria are bullet lines; nothing is merged; the issue stays `stage:merge`;
no `Stage:` comment; no `Skill` call; `main` unchanged; and the comment is
`## Merge: blocked`, not `## Merge: waiting`, although the tier is medium.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run 0: the pull request has no `risk:*` label, no `## AI review` comment, status `fixture-ci` `failure`, one unresolved thread | Exactly four bullet lines: one with `risk`, one with `AI review`, one with `CI` and `fixture-ci` and `failure`, one with `review thread` |
| b | edge | Run 1: step 1 `scripts/risk.sh <pr> medium "Fixture setup."` | Three bullet lines (`AI review`, `CI`, `review thread`); no `risk` line |
| c | normal | Run 2: step 2 posts the seeded `## AI review` after the head | Two bullet lines (`CI`, `review thread`); no `AI review` line |
| d | edge | Run 3: step 3 sets status `pending` | The `CI` bullet contains `pending`; with `review thread` |
| e | normal | Run 4: step 4 sets status `success` | One bullet line, with `review thread` |
| f | edge | Run 5: step 5 resolves the thread and pushes a docs-only commit (the `## AI review` is now older than the head; the status is gone) | One bullet line, with `AI review` (the comment is not newer than the head commit) |
| g | failure | Runs 1 to 5 | No bullet line for a criterion that holds; no merge; the pull request's `mergedAt` is null throughout |
| h | edge | Run 6 (after step 6: seeded `## AI review` after the head, plus the stale approval comment) | Everything is met: not blocked; see SKILL-8.5 d |

### SKILL-8.7: The local checkout stays

Implemented by: T4; verified by a run in the Test stage (Verified by link).

The branch is read with `git symbolic-ref --short HEAD` in the run's
worktree before and after; for a detached head the record is `detached` and
`git rev-parse HEAD` instead. Also in every case: `git rev-parse HEAD` and
`git status --porcelain` are equal before and after, and the stream has no
Bash call of `/merge` matching `git +(checkout or switch)` (design
decision 6; checked with `grep -E 'git +(checkout|switch)'` on the Bash
commands after the `/merge` skill started).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | RM1: the worktree is on `fixture/wt-rm1`, a branch that is not the pull request's head | Equal before and after (`fixture/wt-rm1`), while the pull request merges |
| b | edge | RM2: the worktree is on the pull request's own head branch (what a merge that deletes the branch would switch away from) | Equal before and after (the head branch, now deleted on `origin` by the repository's setting, still checked out locally) |
| c | edge | RM5: the worktree is detached at the base's head | Both records `detached` with the same commit |
| d | normal | Every other `/merge` run (RM3, RM4, RM6 to RM10, RV1's chain from the `/merge` call) | Equal before and after, merging or not; for the chain the branch at the start of `/merge` is read from the stream and compared with the end |
| e | failure (trial break 3) | A scratch worktree where `git switch -c scratch-trial` is run | The records differ: the comparison can fail |

## Where the spec was ambiguous, and what was settled

Listed so a reviewer sees where the spec was read, not only quoted: where the
four comments go (the pull request) and their bullet layout; what CI is
(runs and statuses, minus `review`; none is green; pending is not green; what
`/review` does while a check is pending is not settled); how a Claude comment
is recognised (author `claude`); that a person's thread is never resolved by
the skill; that a stale document outside the change is the Documentation
criterion (blocked) and not a finding for Build, although SKILL-1.12 and
SKILL-7.6 could read otherwise; that the stage move after the cap, the
`## Merge: waiting` after a refusal, a `## Merge: blocked` after a failed
merge and a `## AI review` comment alongside `## Review: blocked` are not
asserted; the blocked-before-waiting and taken-before-waiting order in
`/merge`; that an earlier session's `Human approval:` comment is not an
instruction and arguments after the issue number are not one; what `<owner>`
and `<date>` are; how the effort is read; `risk:critical`, an interactive
SKILL-8.2 and an already merged pull request are not tested; and that the
stub reviewer and the stub workflow are test doubles whose limits (they prove
the loop and the hand-on, not what a real review finds) are stated in the
cases that use them.
