---
name: test
description: Run the Test stage of the Gimli lifecycle on a GitHub issue. Started by the user, or by /gimli:build handing on after it moves the issue to Test. Waits for CI on the draft pull request, takes CI's result for the test commands in the project's CLAUDE.md that CI runs and runs the others locally, fixes a failure within the change or returns it to Build, records the result on the pull request, then moves the issue to Evidence and hands on to /gimli:evidence. For a small documentation-only change at risk:low it takes the short path: one record for Test, Evidence and Assess, after which it hands on to /gimli:review.
argument-hint: <issue-number>
---

# /gimli:test $ARGUMENTS

You are running the **Test** stage of `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`. Test proves the
change on the draft pull request: the project's test commands pass, in CI or
locally, CI is green, and every acceptance criterion has a check. It does not
fill the pull request body or mark it ready: that is Evidence, but for the short
path (step 6a).

Read the Test stage and "Returning to an earlier stage" in
`${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`, and requirements SKILL-3 and SKILL-15 of
`${CLAUDE_PLUGIN_ROOT}/docs/specs/stage-skills/spec.md`, before you start; do not work from memory
of them.

## 0. Preamble

Read `../_shared/preamble.md`, relative to this skill's base directory, and
follow it with:

- expected stage: `stage:test`; `stage:evidence` and `stage:assess` only for a short
  path that stopped between its stage moves, which step 1 checks;
- writes a non-interactive run may make, the same as an interactive run
  except creating a CI issue:
  - commits on the pull request's head branch that fix a failure in place
    (step 6), and a plain `git push` of that branch;
  - one issue comment headed `## Build: deviation` per fix in place;
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/ci.sh" rerun <pr>`, for a CI job that never
    started (step 4);
  - one pull request comment headed `## Test`;
  - one pull request comment headed `## Test: blocked`, only after the
    duplicate guard allows it: `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "## Test: blocked"`,
    with the pull request's number;
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> evidence` and `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build`;
  - on the short path (step 6a), for Evidence and Assess: one pull request comment
    headed `## Short path`, the sections of the pull request body but `## Linked issue`,
    `"${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr> low`, `gh pr ready <pr>`, and
    `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> assess` and `review`;
  - `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> test`, for a short path that stopped
    between its stage moves (step 1).

  Only an interactive run may also create the CI issue and add its
  `CI issue: #<ci>` line to the pull request body (step 5). Nothing else is
  written in either mode: no issue body edit, no other label, no other comment heading.

The guard applies to `## Test: blocked` in a non-interactive run. The other
headings report what this run did, as `/gimli:build`'s do, and are not guarded.

Every comment body is saved to a file in the scratchpad and passed with
`--body-file`. "Stop" below means: write nothing more, start no other skill,
and go to the report (SKILL-1.8).

## 1. Entry checks

- Find the pull request as `/gimli:build` does:

  ```sh
  gh pr list --state open --search "Closes #<n> in:body" --json number,headRefName,headRefOid,baseRefName,isDraft,body,url
  ```

  Keep only a pull request whose body has `Closes #<n>` followed by a
  non-digit or the end of the line. None: say the Test entry criterion is
  not met and stop. Below, `<pr>` is its number and `<base>` its base branch.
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
- Read the acceptance criteria, the `AC<n>:` lines of the issue body. Read the
  records with `comments.sh`
  (`${CLAUDE_PLUGIN_ROOT}/scripts/README.md`, section `comments.sh`), each a
  command of its own; they can run side by side:

  ```sh
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <n> "## Plan"
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "## Build: deviation"
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <pr> "## Test"
  "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" newest <pr> "## Short path"
  ```

  `newest` exits 1 when there is none. Any other exit status but 0 is a failed
  read: say so and stop, never treat it as none. The plan gives the
  `### Tests` table; step 6 counts attempts from the other four. A `## Short path`
  record **stands** when no `## Test` was `created` later.
- **A repeated unattended run:** in a non-interactive run, when the newest
  `## Test: blocked` of the pull request (`comments.sh newest`, as above) has the line
  `Short path stopped on <sha>.` with the head commit, run
  `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "## Test: blocked"` before any write.
  Exit 0: go on. Exit 1: write nothing, no stage move either, quote its `skip:` line in the
  report and stop. Any other status: write nothing, report the error and stop.
- **The issue is at `stage:evidence` or `stage:assess`:** when a `## Short path` record
  stands, an earlier run stopped between its stage moves. Take the issue back, and go on
  as at `stage:test`. When none stands or the move fails, say so and stop.

  ```sh
  "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> test "The short path stopped between its stage moves; Test goes on."
  ```
- Every `AC<n>` needs a row in the Tests table. One without: post
  `## Test: blocked` naming each such `AC<n>` (step 8) and stop.
- Follow section 9, "A pull request that conflicts", of `../_shared/preamble.md`
  with `<base>`; the stage is `test`.

## 2. The test commands

The commands are in the project's `CLAUDE.md`, at the root of the change's
worktree, under the level-2 heading `## Testing`, up to the next
level-1 or level-2 heading: the first backticked text of each bullet is one
command, named in comments exactly as written there.

If there is no `## Testing` heading (`### Testing` is not it), or the section
has no backticked command, post `## Test: blocked` saying `CLAUDE.md` has no
`## Testing` section with test commands, and stop. Run no command.

## 3. Run the commands

Which commands run locally is set by section 7, "Test commands and CI", of
`../_shared/preamble.md`. Run now, while CI runs, only those without its sign
(a). Those with it wait for step 4.

Run each of them from the root of the change's worktree with the Bash tool,
saving its full output and exit status to the scratchpad. A command that runs
for minutes, such as `trace.sh` on Windows, gets the tool's longest timeout or
runs in the background, with a `timeout` above the time it needs.

A command that fails because a process this run did not start holds a file
or a port (`address already in use`, `EADDRINUSE`, `being used by another
process`, `resource busy`) is not a failure of the change and counts as no
attempt. Never stop that process. Find it (`netstat -ano`, `tasklist`,
`lsof -i :<port>`) and name it by name and PID. Interactive: ask the owner to
stop it, then run the command again. Non-interactive: post
`## Test: blocked` naming the process and the command, and stop.

A process this run starts itself, such as a server a test command leaves
up, is stopped before you report: by its PID or process tree
(`taskkill /T /F /PID <pid>` on Windows; elsewhere `kill -- -<pid>` when
`ps -o pgid= -p <pid>` prints that PID, otherwise `kill <pid>`), never by
name. The rule is the section "Processes" of `${CLAUDE_PLUGIN_ROOT}/docs/architecture/agents.md`.

Every other non-zero exit is a failing check: go to step 6 once CI has been
read (step 4), so all failures are handled together.

## 4. CI

CI is every check on the pull request's head commit except the AI review job
`review`. A skipped check is neither green nor red, and neither is one that never
ran, as section 11 of the preamble says. A job that CI leaves out while the pull
request is a draft is no check: do not wait for it. A pull
request with no check but `review`, or none at all, has no CI: run locally every
command not yet run (step 3), then go to step 5.

First make sure GitHub has the head you have:
`gh pr view <pr> --json headRefOid` equals `git rev-parse HEAD`. If not, the
branch and the pull request differ: say so and stop. Then wait,
never with a foreground `sleep`: run this loop with the Bash tool's
`run_in_background` and `timeout` 2400000, as the tool stops a command after 10
minutes otherwise (or a Monitor until-loop where that tool exists), and
continue when it exits. It waits up to 30 minutes for every check but
`review` to finish, and up to 3 minutes for checks to appear at all:

```sh
start=$(date +%s)
while [ $(( $(date +%s) - start )) -lt 1800 ]; do
  s=$(gh pr checks <pr> --json name,bucket --jq '[.[] | select(.name != "review")] | "\(length) \(map(select(.bucket == "pending")) | length)"' 2>/dev/null)
  case ${s:-0 0} in
    "0 0") [ $(( $(date +%s) - start )) -ge 180 ] && break ;;
    *" 0") [ "$s" = "${last:-}" ] && break ;; # twice: a job can still follow another
  esac
  last=$s
  sleep 30
done
gh pr checks <pr> --json name,bucket,state,link,workflow
```

Then, ignoring `review`:

- **No check:** no CI, as above. On a pull request without checks
  `gh pr checks` exits 1 with `no checks reported on the '<branch>' branch`;
  that message also means no CI.
- **A check still `pending`:** the wait timed out. Post `## Test: blocked`
  naming the pending checks, and stop.
- **A check `cancel`:** not green and not the change's failure. Follow section
  11, "A CI job that never started", of `../_shared/preamble.md`. Where it says
  that the check never ran, go on. A command that only such a job runs is run
  locally now, as in step 3. Where it says blocked, post `## Test: blocked` naming
  each cancelled check, for a person to re-run, and each failed one, and stop.
- **A check `fail`:** a failing check. Read its failing lines with
  `gh run view <run-id> --log-failed`.
- **Otherwise** every check is `pass` or `skipping`, or never ran.

For each command with sign (a) whose job did not fail, now look for sign (b)
(section 7 of the preamble). One that CI turns out not to cover runs locally
now, as in step 3.

Then, if a command or a check failed, step 6; otherwise step 6a.

A check's run link is its `link` cut after the run ID:
`https://github.com/<owner>/<repo>/actions/runs/<id>`.

## 5. No CI: the setup-change exception

Only when every command exited 0; a failing command goes to step 6 first,
and the exception is not spent. The exception is once per repository
(SKILL-3.3 to SKILL-3.5).

1. **Is it used?** Search merged pull requests with `gh search prs`, then
   confirm each hit, because search matches loosely. `<owner>/<repo>` is
   `gh repo view --json nameWithOwner --jq .nameWithOwner`.

   ```sh
   gh search prs "Setup-change exception" --repo <owner>/<repo> --merged --match comments --json number,url
   ```

   Confirm each hit with a command of its own:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <hit> "## Test"
   ```

   Any exit status but 0 is a failed read: say so and stop. A record whose
   `body` has a line starting `Setup-change exception:` means the exception is
   used. Post `## Test: blocked` saying
   the project has no CI and the exception is used, linking that pull request
   as `https://github.com/<owner>/<repo>/pull/<number>`, and stop.
2. **Is a CI issue linked?** The pull request body's Linked issue section has
   a line `CI issue: #<ci>` under `Closes #<n>`, and `gh issue view <ci> --json state,title` says it is
   open and about adding CI. A closed issue is not linked.
3. **None linked.** Interactive: offer to create it. On agreement create it
   from `.github/ISSUE_TEMPLATE/work-item.yml` as `/gimli:refine` creates an issue
   (`gh issue create --title "[Work item]: Add CI to the project" --label stage:refine --body-file <path>`,
   with every template heading), then add the line `CI issue: #<new>` under
   `Closes #<n>` in the pull request body (`gh pr view <pr> --json body`, then
   `gh pr edit <pr> --body-file <path>`), and continue. Declined, or
   non-interactive: post `## Test: blocked` saying the pull request links no
   open `CI issue` and the project has no CI, and stop. Never create the
   issue in a non-interactive run.
4. **Linked and unused:** step 7, with the full local output of every
   command in the `## Test` comment and the line, at column 1:

   ```text
   Setup-change exception: no CI yet; adding it is #<ci>.
   ```

## 6. Failures

A failing check is a command run locally, named as `CLAUDE.md` writes it, or a
CI check, named as `gh pr checks` does. A command that fails in CI is that
failing CI check. For each, count its **attempts**: the lines
`Fixed in Test: <check>` in `## Build: deviation` comments on the issue, plus
the `Returned from Test: <check> fails, <why>.` notes in `Stage:` comments,
that name it and are newer than the newest `## Test` or `## Short path` comment on
the pull request (all of them when there is none). Build's own deviation comments do
not count, and a passing Test starts the count again.

- **Two or more attempts:** post `## Test: blocked` naming the check, quoting
  its failing lines, with one line per attempt starting `Attempt 1:`,
  `Attempt 2:`, each saying what was tried. Name any other failing check
  too. Stop: no fix, no deviation, no stage move.
- **Fewer than two:** find the cause and the fix. Never weaken a test to
  pass: no skipping, deleting or loosening a check. The fix is **in place**
  when it touches only files the change already touches
  (`git diff --name-only origin/<base>...HEAD`) and changes no spec, spec
  delta, plan, acceptance criterion, or test expectation. An edit to the
  `## Testing` section of `CLAUDE.md`, to `.github/workflows/`, or to a test
  file (`scripts/tests/`, `*_test.*`, `*.test.*`, `*.spec.*`) is never in
  place. When unsure, it is not in place.

**In place:** you may first run one affected test file locally as a quick
check; that is not the proof. Commit the fix (imperative message, `Refs #<n>`,
the session's attribution lines) and `git push`. Post on the issue a comment
headed `## Build: deviation` with a line `Fixed in Test: <check>`, the check
named as above, then its failing line and the fix with its commit. Then go
through steps 3 and 4 again on the new head: wait for CI, and run again the
commands it does not cover. CI links come from the new head. If the same check
fails again it has one more attempt; apply this step again. If the push fails,
post `## Test: blocked` with the error and stop.

**Not in place:** fix every in-place failure first as above. Then return the
issue to Build with one note line per check that needs Build:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build "Returned from Test: <check> fails, <why>."
```

`<why>` is the cause and what the fix must touch. With two checks, the note
has two lines, one per check, inside the one quoted argument. If it posted
the `Stage: test → build` comment, hand on: tell the user in a sentence what was finished and what comes next, then invoke the Skill tool with skill
`gimli:build` and arguments `<n>`, the number alone. If `stage.sh` fails, post
`## Test: blocked` with the error (step 8) and stop.

## 6a. The short path

One `## Short path` record can prove Test, Evidence and Assess together. Every run decides
that anew, before it writes anything here, and never uses a record of an earlier run: the
criteria, the tier or the diff can have changed since. It can only when all of this holds,
judged in this order; in doubt it does not:

1. **CI proves everything:** it covers every command, none had to run locally, and
   every check but `review` is `pass` or `skipping`.
2. **The tier is Low** on the issue and on the pull request, as a raise on either
   counts. The first prints exactly `low`, the second `low` or `none`:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <n>
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr>
   ```

3. **The files qualify:** this exits 0, with `<from>` what
   `git merge-base origin/<base> HEAD` prints. Every other status means no:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/short-path.sh" diff <from> HEAD
   ```

4. **The diff scores Low.** Read all of `${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md`
   and of `git diff <from> HEAD`, and score the diff as step 3 of `../assess/SKILL.md`
   does. Impact, Reversibility, Uncertainty and Size are each Low, and Test coverage
   raises nothing.
5. **Every `AC<n>` has evidence,** gathered as step 3 of `../evidence/SKILL.md` says, and
   none of it is an image, which would need a commit. Run a manual check now. For one
   that needs a person, ask the owner in an interactive run and keep the answer with
   their login; without an answer that it holds, the criterion has no evidence.

**One does not hold:** take the full path, step 7. Nothing of the short path has been
written by this run, and the `## Test` comment replaces the `## Short path` record of an
earlier one.

**All hold:** do this, in this order.

1. **The Summary.** When this prints no text, write one or two sentences on what changed
   and why to a file, and run it again with that file as a third argument. Any exit
   status but 0: the full path, step 7.

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/pr-section.sh" <pr> "## Summary"
   ```

2. **The record.** Post a new one, also when an earlier run posted one: it is then the
   newest, and the one the body links. Make a folder in the scratchpad with:

   - `commands`, `criteria.md`, `notes.md` and `scenarios` as step 7 says, each `AC<n>`
     with its evidence and links from 5 above;
   - `limitations.md` and `deviations.md`, the text that step 5 of
     `../evidence/SKILL.md` asks for in those two sections, or `None`;
   - `risk.md`: one line that says why the diff scores Low.

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/record.sh" short <n> <pr> <folder>
   ```

   - **Exit 0:** it posted the record, printed its URL, `<url>`, and linked it in the body.
   - **Exit 1:** it wrote nothing and says why. With `does not qualify`: the full path,
     step 7. When CI is not green or the head moved: step 4. When the folder lacks
     something: put it right and run it again. For anything else: the full path.
   - **Exit 3 after it printed a URL:** the record is posted and that is `<url>`, but the
     body is not finished. Do not run it again in this run: 3 finishes the body.
   - **Any other result:** post `## Test: blocked` with what it printed and stop.
3. **The body,** unless `record.sh` just exited 0. Read each of these sections with
   `pr-section.sh`, and where `<url>` is not in it, replace its content with
   `See the [Short path record](<url>).`: `## Acceptance criteria and evidence`,
   `## Documentation`, `## Test output`, `## Known limitations`,
   `## Deviations from plan` and `## Risk assessment`. The last gets the line
   `**Tier:** risk:low` and an empty line in front of it.
4. **The label.** Read both tiers again, as one can have been raised since:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <n>
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr>
   ```

   Both exactly `low`: nothing to do. The first `low` and the second `none`: run the
   command below. Any other answer: do not label, mark ready or move. Take the full
   path, step 7: its `## Test` comment replaces the record, and Assess keeps the
   raised tier.

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <pr> low "Short path: the diff scores Low, unchanged from Plan."
   ```

5. **Ready:** `gh pr ready <pr>`, unless it is already ready. This starts the AI review.
6. **The three stage moves,** each after the one before succeeded:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> evidence "Test passed on PR #<pr>; short path record: <url>"
   "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> assess "Evidence complete on PR #<pr>, marked ready for review; short path record: <url>"
   "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> review "Assessed PR #<pr>: risk:low, unchanged from Plan; short path record: <url>"
   ```

7. **Hand on,** once `"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n>` prints `review`: tell
   the user in a sentence what was finished and what comes next, then invoke the Skill
   tool with skill `gimli:review` and arguments `<n>`, the number alone. Never start
   `/gimli:evidence` or `/gimli:assess`: the record did their work.

**When 3, 4, 5 or 6 fails,** run what failed once more. When it fails again, post
`## Test: blocked` (step 8) with the error, the line `Short path stopped on <sha>.` with the
whole sha of the head commit, on a line of its own, and that `/gimli:test <n>` goes on from
here, whichever of Test, Evidence and Assess the issue is at: an interactive run at once, an
unattended one after a new comment on the pull request or a new commit. Stop. That run
judges the change anew and, when it still qualifies, writes a new record and does all of the
above.

## 7. Pass

**When CI covers every command** (sign (a) and (b)) and every check but `review`
is `pass` or `skipping`, a script writes the comment. Make a folder in the
scratchpad with:

- `commands`: a line `<command> | <check> | <text>` per command, the check as
  `gh pr checks` names it, and a text of the command's own output, as sign (b)
  asks;
- `criteria.md`: a line `- AC<n>: <check and result>` per criterion, as the last
  item below says;
- `notes.md`, only when there is more to say: a manual check's result, a job this
  run re-ran, a `Note: CI seems to run` line;
- `scenarios`, only when the Tests table names a scenario that neither the diff
  changes nor `criteria.md` names: their IDs.

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/record.sh" test <n> <pr> <folder>
```

Exit 0: it posted the comment and printed its URL; go on with the stage move. Exit
1: it wrote nothing and says why. Put right what the folder lacks, and run it
again; when it says that CI is not green or the head moved, go back to step 4. When
nothing in the folder can put it right, write the comment yourself, as below.
Any other status: post `## Test: blocked` with what it printed and stop.

**Otherwise,** when every command passed, in CI or locally, and CI is green, also
with a check beside it that never ran, or the exception applies (step 5), post on
the pull request yourself a comment whose first line is `## Test`:

- the head commit it tested;
- one line per command: `` `<command>`: passed in CI, job <job>, <run link> ``
  or `` `<command>`: exit 0, run locally: <why> ``, where `<why>` is `no CI`
  on a project without it, and `the CI job never ran` for a command that only such
  a job runs;
- after those lines, for each command that section 7 of the preamble, "The
  same tests in another form", gives a note: its `Note: CI seems to run` line,
  at column 1, as its own paragraph; it blocks nothing;
- one line per CI check but `review`: its name, `pass` or `skipped`, and its
  run link, or, when it never ran, its `Never ran:` line in place of these; or, for
  the exception, each command's full output in a fenced
  block and the `Setup-change exception:` line;
- each job this run re-ran, as section 11 of the preamble says;
- if one of the commands runs `trace.sh`, its lines, verbatim, for the
  scenarios the change touches: those in spec files and spec deltas the diff
  (`git diff origin/<base>...HEAD`) changes, and those the Tests table
  names. When CI ran it, take them from the CI job's log, name the job, and
  remove what the log puts in front of each line (job, step and timestamp);
- one line per `AC<n>` with the check from its Tests row. A manual or
  exploratory check the plan calls for is run now if you can, and its
  result given; one that needs a person is listed as left for Evidence.

Either way, then move the stage:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> evidence "Test passed on PR #<pr>: <commands and CI, or the exception>."
```

If it posted the `Stage: test → evidence` comment, hand on: tell the user in a sentence what was finished and what comes next, then invoke the Skill
tool with skill `gimli:evidence` and arguments `<n>`, the number alone. Hand on
only after a stage move this run made.

## 8. Blocked

A `## Test: blocked` comment goes on the pull request. Its first line is the
heading alone; the rest says what blocks Test and what would unblock it.
After a re-run it also names each job, as section 11 of the preamble says.
In a non-interactive run run `"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <pr> "## Test: blocked"`
first: exit 0, post; exit 1, post nothing and quote its `skip:` line in the
report; any other status, post nothing and report the error. Skip the guard
and post when this run pushed a commit, posted a deviation comment, re-ran a
job or wrote something in step 6a: the guard reads only the pull request's comments and
would miss that. Either way the issue stays at its stage and no skill is started.

## 9. Report

Before you finish, stop any background command this run started, such as
the CI wait. Then tell the user: the pull request link, each command's result
and where it ran, with each such note (step 7), whether it took the short path and, when
only the tier, the score or the evidence kept it off that, why, each check's result, any fix
commits and deviation comments, the comment posted (or the guard's `skip:`
line), and the stage the issue is now at. If the run was blocked, say what
would unblock it.
