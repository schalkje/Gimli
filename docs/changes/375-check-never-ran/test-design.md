# Test design: Say what Merge does when GitHub has no machine for a CI job

Part of the [change folder for #375](design.md).

The cases for SKILL-3.13, SKILL-3.18, SKILL-7.16, SKILL-8.20 and SKILL-8.21 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the scripts to what is
below, T4 their tests, and T5 the skills and their rows in
`scripts/tests/skills_test.sh`. The script cases and the text rows do not prove a
scenario: only the runs do.

The rule behind every choice here: what is unclear is a no or a failed read, never a
yes.

## Shared fixtures and conventions

What is not said here is as in the test designs of
[#268](../268-macos-when-ready/test-design.md) (`ci.sh`) and #376 (`merge-check.sh`,
`docs/changes/376-merge-check/test-design.md`).

### `ci.sh never-ran <pr>`

It only reads. Its answer is kept until every run is judged.

| Exit | Standard output | Standard error |
|---|---|---|
| 0 | `never ran: run <id>, job <job id>, <name>`, one line per cancelled check but `review`; the runs in the order they are first listed, in a run the checks as listed | Nothing |
| 1 | `no: <reason>`, one line | Nothing |
| 2 | Nothing | As `rerun` |
| 3 | Nothing | Last line `ci.sh: could not read <what>`, with the `<what>` of `rerun`, or `ci.sh: unexpected answer from gh` |

The reasons, in this order. The first that holds, for the first check listed, is
printed, and nothing is read after it:

1. `<name> failed`
2. `<name> is pending`
3. `no check is cancelled`
4. `<name> is not an Actions job`
5. `no check passed`: none but `review` has bucket `pass`; `skipping` is no pass
6. per run with a cancelled check, first `run <id> was not re-run yet`: its
   `run_attempt` is below 2
7. then, per cancelled check of that run:
   1. `<name> is no cancelled job of run <id>`
   2. `a step of <name> ran`
   3. `<name> was not cancelled before any step ran in each attempt of run <id>`
   4. `<name> was not re-run in run <id>`
   5. `<name> is not of the latest attempt of run <id>`: its attempt is not the
      `run_attempt` of the run, which was just re-run once more. Case t
8. then, for the latest attempt of that run, `review` left out: `<job> of run <id> did
   not pass` for a job that is not judged, else `no job of run <id> passed`

**Each attempt (reason 7.3).** A job that failed, then was re-run by hand and
cancelled before it started, did run: it is no check that never ran. So the run must
have a job with the name of the cancelled job in its first attempt, and every one of them,
of whatever attempt, has the conclusion `cancelled` and no step. The name is the one the
jobs read gives for that job ID, not the name of the check.

**The job itself was re-run (reason 7.4).** Found by the final review of Build. A person
can re-run one job of a run. GitHub copies the others into the new attempt, with a new ID
and the old `started_at`, so a second job of the name proves nothing. The cancelled job must
have started later than every job of its name in the first attempt. A job without a start
is not re-run. Cases r: a copy, a job without a start, and two copied jobs of one name.

**The rest of the run (reason 8).** Found by Review. GitHub skips a job that needs the
cancelled one, and a pass of another workflow, or of a check that is no job, says nothing
about this run. The checks show one per name, so another run on the same head can hide a
failed job. So the jobs of the latest attempt decide, and only a pass is a pass. Cases s.

**Runs of both kinds.** Found by Review. `rerun` leaves out a run that was re-run before and
re-runs the others; before, one such run stopped it, and `never-ran` said no for the other.
Cases k of SKILL-3.13.

### What it shares with `rerun`

| Part of `ci.sh` | Change |
|---|---|
| `read_checks`, `FILTER_CHECKS`, `first_with` | None |
| The jobs read | One call for both commands: `gh api --paginate "REPO/actions/runs/<id>/jobs?filter=all&per_page=100"`. `filter=all` gives the jobs of every attempt; `rerun` goes on only at attempt 1, where nothing changes |
| `FILTER_JOBS` | Three more fields: `job` `<id>` `<conclusion>` `<steps>` `<name>` `<attempt>` `<started_at>`. An empty name, or a row with another number of fields, is a read that is not whole |
| `cancelled()`, `never_started()` | Used by both, with the prefix of the command (`nothing re-run: ` or `no: `). Reasons 5, 7.3 and 7.4 are only for `never-ran` |
| The verdict on `run` | `rerun` needs attempt 1, `never-ran` 2 or more |
| The loop that reads each run and its jobs | One function for both. Only `rerun` then re-runs |

How the rules learn the command is free. Every output of `rerun` stays as it is. The
header names the third command.

### The CI criterion of `merge-check.sh`

1. When at least one check but `review` has bucket `cancel`, it runs
   `sh <folder>/ci.sh never-ran <pr>`, right after the read `checks`, also when
   another check failed or `since-ready` said no. Without such a check it does not.
2. The cancelled checks **count as fine** only when all of this holds:
   - the status is 0;
   - in the checks it read itself, none but `review` is `fail` or `pending`, and at
     least one but `review` is `pass`;
   - the `never ran:` lines and its own cancelled checks but `review` are the same:
     as many of each, and for each check one line with its name and with the run and
     job IDs its link ends in, `/actions/runs/<run>/job/<job>`.
3. They count as fine: they get no `- CI:` line. Is the criterion met, then below
   `met: CI` stands each `never ran:` line as `ci.sh` printed it, in its order, after two
   spaces. Is it not met, because `since-ready` said no, those lines are left out.
4. Otherwise every cancelled check has its `- CI: <check> <state>, <link>` line, as
   without this change. The reason `ci.sh` gave is not printed.

| Answer of `never-ran` | Then |
|---|---|
| 0 | Only lines `never ran: run <digits>, job <digits>, <name>`, at least one |
| 1 | One line that starts `no: ` |
| 0 or 1 with other output | Exit 3, `merge-check.sh: unexpected answer from ci.sh never-ran` |
| 3 | Exit 3; its own last line stays the last |
| Another status | Exit 3, `merge-check.sh: ci.sh never-ran ended with status <status>` |

`since-ready` is judged by itself, as before. An at-sign before `claude` is replaced
when a line is printed, after the comparison.

### Changes in the tests that exist (T4)

- `ci_test.sh`: the stub knows the jobs call with `filter=all`, still logged as
  `jobs <id>`, and exits 97 for the old one. The helper `j` gets the name as a fourth
  argument, with a default. The filter case has a `name` per job and the fifth field. No
  expected output of `rerun` changes.
- `merge-check_test.sh`: the stub `ci.sh` knows `never-ran 7`, without an answer in the
  base folder. Every case of #376 with a cancelled check but `review`, such as u and ar
  of SKILL-8.18, gets the answer `no: a failed`, status 1, and `never-ran 7` after
  `checks 7` where it compares the calls. Their output does not change.

**Trial break.** Case a of SKILL-3.18 with run 201 at attempt 1 must not hold.

### The line in the comments

Every skill names a check that never ran by this line, one per check:

```text
Never ran: <name>: cancelled before any step ran, again after its re-run, <run link>.
```

`<run link>` ends after the run ID. The line has none of the words `fixed`,
`dismissed` and `moved`, which an `## AI review` without findings may not use, and does
not start with `- `.

## Cases

### SKILL-3.13: A CI job that never started

Implemented by: T4 and T5 (rows). The cases of #268 stay and must pass on the changed
read. That a second cancellation leads to `never-ran` is in the rows.

### SKILL-3.18: A CI job that never ran, also after its re-run

Implemented by: T4 (the cases), T5 (rows) and the runs.

`never-ran 7`, with `L`, `W`, `M` and the notation of #268. **Base:** `pass 201/11 L`,
`cancel 201/12 W`; run 201 at attempt 2; its jobs, `page` `4`: 1 `success` 5 steps `L`,
2 `cancelled` 0 steps `W`, 11 `success` 5 steps `L`, 12 `cancelled` 0 steps `W`.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | Base | 0, `never ran: run 201, job 12, W`; calls `checks 7`, `run 201`, `jobs 201`, no `rerun` |
| b | edge | Checks in the order `pass 201/11 L`, `cancel 201/12 W`, `cancel 202/21 lint`, `cancel 201/13 M`; run 202 at attempt 3; per cancelled check one job per attempt, all `cancelled` 0 steps | 0, the lines of job 12, job 13 and `run 202, job 21, lint` |
| c | edge | Base, `fail 300/1 review`, `pending 301/1 review`; `gh pr checks` exits 8 | as a |
| d | failure | Base and `fail 201/13 M` | 1, `no: M failed`; only `checks 7` |
| e | failure | Base and `pending 201/13 M` | 1, `no: M is pending`; only `checks 7` |
| f | failure | Only `pass 201/11 L`; only `cancel 300/1 review`; `gh` exits 1 with `no checks reported on the 'x' branch` | each 1, `no: no check is cancelled` |
| g | failure | Base and a cancelled `ext` with the link `https://ci.example/7` | 1, `no: ext is not an Actions job`; only `checks 7` |
| h | failure | Only `cancel 201/12 W`; the same with `pass 300/1 review`; with `skipping 201/14 lint` | each 1, `no: no check passed`; only `checks 7` |
| i | failure | Base, run 201 at attempt 1 | 1, `no: run 201 was not re-run yet`; no `jobs` |
| j | failure | Base and `cancel 202/21 lint`, run 202 at attempt 1 | 1, only `no: run 202 was not re-run yet`: no line for run 201 |
| k | failure | Base, job 12 `cancelled` 1 step | 1, `no: a step of W ran` |
| l | failure | Base, job 12 `success` 5 steps; without job 12 (`page` `3`) | each 1, `no: W is no cancelled job of run 201` |
| m | failure | Base, job 2: `failure` 5 steps; `cancelled` 1 step; `skipped` 0 steps; not there (`page` `3`) | each 1, `no: W was not cancelled before any step ran in each attempt of run 201` |
| n | failure | Base at attempt 3: job 2 `failure` 5 steps, jobs 3 and 12 `cancelled` 0 steps, all `W` | as m |
| o | failure | Base: the checks without `end`; `run 201` gives `x`; `jobs 201` with `page` `5` | each 3, no standard output: `ci.sh: could not read the checks of #7`; `… run 201`; `… the jobs of run 201` |
| p | failure | b, and `jobs 202` exits 1 | 3, `ci.sh: could not read the jobs of run 202`; no standard output |
| q | failure | Usage, as case s of SKILL-3.13 with `never-ran` | 2, no call |

`L`, `W` and `M` stand for their full text.

### SKILL-7.16: Review with a check that never ran

Implemented by: T5 (rows) and a run. The script cases are those of SKILL-3.18.

### SKILL-8.20: Merge with a check that never ran

Implemented by: T4 (the cases), T5 (rows) and the runs.

`merge-check.sh 5 7` on the base fixture of #376, which has the output **OK**. **NR** is
that fixture with the checks `pass` `SUCCESS` `L` of run 201, job 11, and `cancel`
`CANCELLED` `M` of run 201, job 12, and with `never-ran` 0 and
`never ran: run 201, job 12, M`. `BLOCK` is `- CI: M CANCELLED, <link>` in the place of
`met: CI`, exit 1.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | NR | OK with `  never ran: run 201, job 12, M` below `met: CI`, exit 0; calls `merge 5 7`, `newest 7`, `since-ready 7`, `checks 7`, `never-ran 7`, `objections 5 7`, `files 7`, `head 7` |
| b | edge | NR and `cancel` `lint` of run 202, job 21; `never-ran` prints `lint` first, then `M` | exit 0, two detail lines, `lint` first |
| c | edge | The base fixture and a `cancel` named `review` | OK; no `never-ran` call |
| d | failure | NR, `never-ran` 1 with `no: run 201 was not re-run yet` | BLOCK, no detail line |
| e | failure | NR and a check `a` `fail`, though `never-ran` says yes; the same with `pending` | BLOCK and the `- CI:` line of `a`, in the order of the checks |
| f | failure | NR with `skipping` in the place of `pass`; with only `review` `pass` | each BLOCK |
| g | failure | NR, and the line of `never-ran` has job 13; run 202; the name `L`; there is a second line for `lint` | each BLOCK |
| h | failure | b, with only the line of `M` | BLOCK and the `- CI:` line of `lint` |
| i | failure | NR, `since-ready` 1 with `no: no run of x on H` | RUN and its detail, as in #376; no line for `M`; exit 1 |
| j | failure | NR, `never-ran` 3 with `ci.sh: could not read run 201` | exit 3, that line, no standard output; no call after `never-ran 7` |
| k | failure | NR, `never-ran` 2, silent | exit 3, `merge-check.sh: ci.sh never-ran ended with status 2` |
| l | failure | NR, `never-ran` 0 with no output, with `never ran: M`, with `no: x`; 1 with no output, with the line of a yes | each exit 3, `merge-check.sh: unexpected answer from ci.sh never-ran` |
| m | edge | NR, the name in the check and the line an at-sign and `Claude x` | exit 0, `  never ran: run 201, job 12, ?Claude x` |
| R4 | normal | With the real `ci.sh` and `comments.sh`: R1 of #376 with the checks of NR; run 201 at attempt 2; both attempts of `M` `cancelled` 0 steps | as a, without the calls. The stub tells the two `gh pr checks` calls apart by their `--json` fields |

### SKILL-8.21: The missing result after the merge

Implemented by: T5 (rows) and the runs. No script does this, so there is no script
case.

## The skills (T5)

The words in the rows below are fixed, the text around them is free.

- **Preamble, section 11.** After every exit 1 of `rerun` the skill asks
  `"${CLAUDE_PLUGIN_ROOT}/scripts/ci.sh" never-ran <pr>`.
  - Exit 0: these checks never ran. They do not block the skill: it goes on as if
    CI did not have them, and its comment has the `Never ran:` line for each.
  - Exit 1: blocked, and the comment gives the line of `rerun` and the `no:` line.
  - Any other status: blocked, with the last line of the error output.
- **Preamble, section 7.** "Run it locally" also names a job that never ran (section
  11). That a local pass never replaces a check stays.
- **Test.** Step 4, a check `cancel`: where section 11 says that it never ran, go on. A
  command for which no other job has both signs runs locally, and its line in `## Test`
  gives as the reason that the CI job never ran. When it fails: step 6. Step 7: CI is green also with
  only such checks beside it, and `## Test` has the `Never ran:` line in the place of
  the `pass` or `skipped` line of that check.
- **Evidence.** Known limitations takes over each `Never ran:` line of the `## Test`
  comment.
- **Review.** Step 9: a check that never ran does not make CI unmet. Step 5, "After the
  push": the same. Step 11: the CI line has the `Never ran:` lines. The file has 499
  lines and must stay under 500, also with the `Head:` line of #376: rewrite
  sentences, add no line.
- **Merge.**
  - Step 2: a `  never ran:` line below `met: CI` is a check that never ran; the
    criterion is met. Merge does not ask `ci.sh` itself.
  - Step 5: nothing changes. No question and no other words in the standing approval.
  - Step 6: the owner's question names each such check, and that it has no result.
  - Step 7, before the merge: a `never ran:` line that the old output does not have
    counts as another line, as with `head:`, `tier:` and `adr:`, so back to step 3. One
    that is gone does not stop the merge.
  - Step 7, after the merge: the close note, below.
  - Step 0 lists the close note among the writes, and step 10 reports the checks and the
    links.

### The close note

Without a check that never ran it stays `Merged in #<pr>`. With one:

```text
Merged in #<pr>. Never ran: <check>; its run on <base>: <link>
Merged in #<pr>. Never ran: <check>; no run on <base> was found
```

Each further check gets a line of its own below, from `Never ran:` on. `<check>` is the
name in the `never ran:` line, with a `?` for every `"`, `$`, backquote and `\`: a
pull request chooses its job names, and the note is an argument in a shell.

`<link>` is the run of the same workflow on the merge commit. `<run>` is the run ID in
the `never ran:` line, `<merge>` the `mergeCommit.oid` that step 7 already reads. Once
per `<run>`, in the background:

```sh
w=$(gh api "repos/<owner>/<repo>/actions/runs/<run>" --jq .workflow_id)
start=$(date +%s)
url=""
while [ -n "$w" ] && [ $(( $(date +%s) - start )) -lt 120 ]; do
  url=$(gh api "repos/<owner>/<repo>/actions/workflows/$w/runs?head_sha=<merge>&event=push&per_page=1" --jq '.workflow_runs[0].html_url // empty' 2>/dev/null) || url=""
  [ -n "$url" ] && break
  sleep 15
done
echo "$url"
```

- It waits at most two minutes for the run to exist, never for its result.
- No link, also after a failed read: `no run on <base> was found`. The stage is closed
  either way: a merge that was made is never blocked by this.

### Rows of `stops_table`

Remove and change none. Add at the end, after those of #376, in this order:

```text
SKILL-3.13|_shared/preamble.md|says|After every exit 1 ask whether the cancelled checks never ran
SKILL-3.18|_shared/preamble.md|says|scripts/ci.sh" never-ran <pr>
SKILL-3.18|_shared/preamble.md|says|They do not block the skill
SKILL-3.18|_shared/preamble.md|says|Never ran: <name>: cancelled before any step ran, again after its re-run, <run link>.
SKILL-3.18|_shared/preamble.md|says|gives both lines, that of rerun and the no: line
SKILL-3.18|_shared/preamble.md|says|or the job never ran (section 11)
SKILL-3.18|test/SKILL.md|says|Where it says that the check never ran, go on
SKILL-3.18|test/SKILL.md|says|A command that only such a job runs is run locally now
SKILL-3.18|test/SKILL.md|says|its Never ran: line
SKILL-3.18|evidence/SKILL.md|says|each Never ran: line of the ## Test comment
SKILL-7.16|review/SKILL.md|says|A check that never ran, as section 11 says, does not make CI unmet
SKILL-7.16|review/SKILL.md|says|its Never ran: line
SKILL-8.20|merge/SKILL.md|says|A never ran: line below met: CI is a check without a result: the criterion is met
SKILL-8.20|merge/SKILL.md|says|Name too each check that never ran
SKILL-8.20|merge/SKILL.md|says|a never ran: line that the old output does not have
SKILL-8.20|merge/SKILL.md|never|scripts/ci.sh" never-ran
SKILL-8.21|merge/SKILL.md|says|Merged in #<pr>. Never ran: <check>; its run on <base>: <link>
SKILL-8.21|merge/SKILL.md|says|; no run on <base> was found
SKILL-8.21|merge/SKILL.md|says|head_sha=<merge>&event=push
SKILL-8.21|merge/SKILL.md|says|never for its result
```

Code marks and bold are free, the words are not. The rows of `test/SKILL.md` have
SKILL-3.18, so the count of three SKILL-3.13 lines in case h of these checks stays.

## Runs on GitHub

For the scenarios, as the fixtures of #268: a base branch of its own, never `main`, and
`claude -p` with `--plugin-dir` a clone of the change branch.

The fixture CI has a job `fast` on `ubuntu-latest` and a job `none` on a label that no
machine has, so it stays queued. `gh run cancel` cancels it before a step ran; after
`ci.sh rerun`, cancel it again. `none` alone runs the listed test command. First check
that `ci.sh never-ran <pr>` prints its `never ran:` line for this pull request.

| Run | Scenario | Given | Expected |
|---|---|---|---|
| F1 | SKILL-3.13, SKILL-3.18 | `/gimli:test`, `none` cancelled once before the run and once after its re-run | The command run locally, `## Test` with the re-run and the `Never ran:` line, `stage:evidence` |
| F2 | SKILL-3.18 | `/gimli:test`, a CI with only `none`, cancelled twice | `## Test: blocked` with `no: no check passed`, `stage:test` |
| F3 | SKILL-7.16 | `/gimli:review` on a ready pull request, `none` cancelled twice | `## AI review` with the `Never ran:` line, `stage:merge` |
| F4 | SKILL-8.20, SKILL-8.21 | `/gimli:merge` at `risk:low`; the CI also listens for a push to the base | Merged without a question; the close note with the link of the run on the merge commit |
| F5 | SKILL-8.21 | As F4, but the CI does not listen for a push | Merged; the close note with `no run on <base> was found` |
| F6 | SKILL-8.20 | As F4, `none` cancelled once and not re-run | `## Merge: blocked` with `- CI: none CANCELLED, <link>`; not merged |

The question to the owner cannot be shown by a `claude -p` run. The rows check its text;
the first real merge at `risk:high` with such a check proves it.
