# Test design: Run macOS CI only when it is needed

Part of the [change folder for #268](design.md).

The cases for SKILL-3.13, SKILL-3.17, SKILL-7.15 and SKILL-8.17 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes `scripts/ci.sh` and
T6 the skills to what is below, T4 writes `scripts/tests/ci_test.sh`, T6 adds the
rows to `scripts/tests/skills_test.sh`, and the stages make the runs. The script
cases and the text rows do not prove a scenario: only the runs do.

## Shared fixtures and conventions

### Both commands

- `ci.sh since-ready <pr>` and `ci.sh rerun <pr>`. No argument, another command,
  or no or a second number: the header on standard error, exit 2. A number that is
  none: `require_number` of `lib.sh`. No `gh` call in either case.
- Exit 0 and 1 print their answer on standard output and nothing on standard
  error. Exit 3 has as the last line of standard error `ci.sh: could not read
  <what>` (one line), and nothing on standard output, except as `rerun` says.
- A read is whole only when `gh` exits 0 and every row has the form given below,
  with the closing row last. Anything else is exit 3 with that read's `<what>`,
  and nothing is asked after it. A failing `awk` is exit 3,
  `ci.sh: unexpected answer from gh`.
- `gh` makes tab-separated rows (`@tsv`) with `--jq`; the rules work on the rows
  in shell or `awk`, so that they are tested without `jq`. `REPO` below is
  `repos/{owner}/{repo}`, which `gh` fills in.

### `since-ready`: what it reads

| Read | Call | Rows | `<what>` |
|---|---|---|---|
| `ready 7` | `gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<pr>`, `query ready(...)`: `pullRequest(number:$n) { isDraft createdAt headRefOid baseRef { target { oid } } timelineItems(last:1 itemTypes:[READY_FOR_REVIEW_EVENT]) { nodes { ... on ReadyForReviewEvent { createdAt } } } }` | one: `<isDraft>` `<createdAt>` `<newest event's createdAt, or ->` `<head sha>` `<base sha>` | `pull request #7` |
| `workflows <sha>`, for the head and then the base | `gh api graphql`, `query workflows(...)`, with `-f sha=<sha>` and `-f dir=<sha>:.github/workflows`: `commit: object(expression:$sha) { __typename }` and `dir: object(expression:$dir) { ... on Tree { entries { name type object { ... on Blob { text isTruncated } } } } }` | `line` `<file name>` `<text>` per line of each blob named `*.yml` or `*.yaml`; `unread` `<file name>` for one with a null or truncated text; last `end`, only when `commit` is a `Commit` | `the workflow files at <sha>` |
| `runs <head>` | `gh api --paginate "REPO/actions/runs?head_sha=<head>&event=pull_request&per_page=100"` | `run` `<id>` `<path>` `<created_at>` `<head_sha>` `<event>` `<conclusion, or ->` per run; per page `page` `<total_count>` | `the runs on <head>` |
| `count <id>` | `gh api "REPO/actions/runs/<id>/jobs?per_page=1" --jq .total_count` | one number | `the jobs of run <id>` |

- In a file's text the filter first turns CR into LF and a tab into a space.
- An `unread` row, or fewer `run` rows than the last `total_count`, is a read that
  is not whole.
- A null `dir` with a `Commit` is a project without workflows, not a failure.

### `since-ready`: how it decides

1. **Draft:** a draft is "no", and nothing more is read.
2. **Since:** `<since>` is the newest event's time, or `createdAt` without one.
3. **Which workflows listen.** The head *and* the base branch are read, because
   GitHub runs the workflow files of the test merge of the two: a pull request
   that is behind its base runs the base's version. A file that listens in either
   listens. In each file:
   - a line that starts with `#` after spaces is dropped;
   - else it is cut at its first ` #`, unless a `"` or `'` stands before that:
     then the line stays whole;
   - the file listens when `ready_for_review` is left on some line, and on some
     line (the same or another) `pull_request` as a word: before it no letter,
     digit, `_` or `.`, and after it no letter, digit or `_`.

   There is no look at where in the file these stand. So everything unclear
   listens, and `pull_request_target`, `pull_request_review` and
   `github.event.pull_request` do not.
4. **The AI review is not CI.** `claude-code-review.yml` and `.yaml` never listen.
   It is the file `/gimli:setup` installs and `/gimli:review` waits for by name;
   its job is the check `review` that the stages ignore. By file name, because it
   must be known also when it has no run.
5. No file listens: not applicable. The runs are not read.
6. **Which runs count.** Only those with the head's `head_sha`, event
   `pull_request` and the path `.github/workflows/<file>` of a file that listens,
   without a `@` and what follows it. The **newest** of a workflow is the one with
   the greatest `created_at`, then the greatest ID; the order of the rows is free.
7. The answer is yes when at least one listening workflow has a run on the head,
   and for **each** that has one the newest was created at or after `<since>` and
   has at least one job. A listening workflow without any run on the head (a
   `paths` filter) is left out as long as another has one.
   - `created_at`, never `run_started_at`: a draft's run that is re-run after
     ready still has the draft's event.
   - Equal seconds count as after.
   - A run without a job has not started: GitHub holds it for approval, its file
     is invalid, or its jobs are not made yet. Its checks are not in the list, so
     green checks would be the draft's. What a job's result is, is for the checks.

Output, always one line; workflows in the order they are listed, the head's files
first, then those only the base has. The first "no" below that holds is printed:

| Exit | Line |
|---|---|
| 0 | `yes: <path> run <id> on <head> since <since>`, with `<path> run <id>` for each workflow, joined with `, ` |
| 0 | `not applicable: no CI workflow listens for ready_for_review` |
| 1 | `no: the pull request is a draft` |
| 1 | `no: no run of <path> on <head>`, the paths joined with `, ` |
| 1 | `no: run <id>, the newest of <path> on <head>, is from before <since>` (the first such workflow; no jobs are read) |
| 1 | `no: run <id> of <path> on <head> has no job` (the first such run; every run since ready is counted, but not an older one that was cancelled) |

### `rerun`: what it reads and decides

| Read | Call | Rows | `<what>` |
|---|---|---|---|
| `checks 7` | `gh pr checks <pr> --json name,bucket,link` | `check` `<bucket>` `<link>` `<name>` per check; last `end` | `the checks of #7` |
| `run <id>` | `gh api REPO/actions/runs/<id> --jq .run_attempt` | one number | `run <id>` |
| `jobs <id>` | `gh api --paginate "REPO/actions/runs/<id>/jobs?per_page=100"` | `job` `<id>` `<conclusion>` `<number of steps>` per job; per page `page` `<total_count>` | `the jobs of run <id>` |

- `gh pr checks` is what the stages read, so the script sees the same checks. Only
  here a whole answer counts whatever the exit status, and an exit status other
  than 0 with `no checks reported` on standard error means no check.
- A check named `review` is ignored. A bucket other than `pass`, `skipping`,
  `fail`, `cancel` and `pending` is a read that is not whole. A null `steps` is 0.
- Everything is judged before anything is re-run. The first that holds, for the
  first check in the order listed, gives exit 1 with `nothing re-run: ` and:
  1. `<name> failed`
  2. `<name> is pending`
  3. `no check is cancelled`
  4. `<name> is not an Actions job` (its link does not end in
     `/actions/runs/<digits>/job/<digits>`; no run is read when any is not)
  5. per run, in the order listed, its attempt and then its jobs:
     `run <id> was re-run before` (attempt 2 or higher), then per check of that
     run `<name> is no cancelled job of run <id>`, then `a step of <name> ran`.
- Otherwise `gh run rerun <id> --failed` once per run, in the order listed. After
  each that succeeds, one line per cancelled check of it:
  `re-run: run <id>, job <job id>, <name>`. Exit 0. When one fails: exit 3,
  `ci.sh: could not re-run run <id>`, no further run is tried, and the lines of the
  runs already re-run stay on standard output.
- **"Once per head commit" is once per run on that commit** (its `run_attempt` is
  1). One head can have the draft's run and the one that marking ready started.
  The second has jobs the first never had, so a re-run in Test does not use up the
  one in Review. Each run gets one.
- A draft's runs have a concurrency group of their own in `ci.yml`, so neither a late
  run of a draft nor its re-run cancels the run that has macOS. Two cases of
  `ci_test.sh` check the text of `ci.yml`.

### The script test (T4)

- As `comments_test.sh`: a stub `gh` first on `PATH` in a `mktemp -d` folder that
  logs one line per call, the names in the "Read" columns and `rerun <id>`, and
  prints the recorded rows of that name. Any other call exits 97. It also exits 97
  when `runs` or `jobs` comes without `--paginate`.
- A read without a recorded answer: `workflows` gives `end`, `runs` gives
  `page` `0`, `count` gives `3`, `run` gives `1`; the others exit 1.
- Compared: the whole standard output, the exit status, the last line of standard
  error, and, where a case gives them, the calls.
- Lines start `ok text <ID>:` or `FAIL text <ID>:` with the case, which `trace.sh`
  does not take as proof; then `ci_test: <p> passed, <f> failed`, exit 1 if any
  failed.
- With `jq` installed the filter cases run the script's own filters on JSON kept in
  the test file. Without it: `skip: jq is not installed, the filter cases did not
  run`.
- `H` is 40 times `a`, `B` (the base) 40 times `b`, `O` 40 times `c`. Times are
  `2026-12-28T10:<mm:ss>Z`, below only `mm:ss`; `S` is `30:00` in full. `CI` is
  `.github/workflows/ci.yml`, `LINT` `.github/workflows/lint.yml`, `REV`
  `.github/workflows/claude-code-review.yml`.
- **The base fixture** for `since-ready 7`: not a draft, created `00:00`, last
  ready `30:00`. `H` and `B` both have `ci.yml` and `claude-code-review.yml`, each
  with the lines `on:`, `  pull_request:` and
  `    types: [opened, synchronize, reopened, ready_for_review]`. `run <id> <path>
  <mm:ss>` is a run on `H` of event `pull_request`. A case names what differs.

**Trial break.** Case a of SKILL-7.15 without run 102 must no longer hold.

### Text rows (T6)

At the end of `stops_table`, in this order. The two SKILL-3.13 rows of today
(`gh run rerun <run-id> --failed` and `run_attempt` in `test/SKILL.md`) go: the
script and the preamble have them now.

```text
SKILL-3.13|_shared/preamble.md|says|## 11. A CI job that never started
SKILL-3.13|_shared/preamble.md|says|scripts/ci.sh" rerun <pr>
SKILL-3.13|_shared/preamble.md|says|once per run on a head commit
SKILL-3.13|_shared/preamble.md|says|also when it was cancelled again after a re-run
SKILL-3.13|_shared/preamble.md|says|Exit 1: nothing was re-run
SKILL-3.13|_shared/preamble.md|says|Any other status: a read or a re-run failed
SKILL-3.13|test/SKILL.md|says|Follow section 11, "A CI job that never started", of ../_shared/preamble.md
SKILL-3.13|test/SKILL.md|never|gh run rerun
SKILL-3.13|test/SKILL.md|never|run_attempt
SKILL-3.17|test/SKILL.md|says|A job that CI leaves out while the pull request is a draft is no check: do not wait for it
SKILL-3.17|test/SKILL.md|never|since-ready
SKILL-7.15|review/SKILL.md|says|scripts/ci.sh" since-ready <pr>
SKILL-7.15|review/SKILL.md|says|before you read the checks
SKILL-7.15|review/SKILL.md|says|- CI: no run on <sha> since the pull request was marked ready
SKILL-7.15|review/SKILL.md|says|Follow section 11, "A CI job that never started", of ../_shared/preamble.md
SKILL-7.15|review/SKILL.md|never|Review re-runs no job
SKILL-7.15|review/SKILL.md|never|A check fails for another reason, is cancelled, or is still pending
SKILL-8.17|merge/SKILL.md|says|scripts/ci.sh" since-ready <pr>
SKILL-8.17|merge/SKILL.md|says|before you read the checks
SKILL-8.17|merge/SKILL.md|says|- CI: no run on <sha> since the pull request was marked ready
SKILL-8.17|merge/SKILL.md|says|below the list, without a - , the line the script printed
SKILL-8.17|merge/SKILL.md|says|Exit 3 is a failed read
SKILL-8.17|merge/SKILL.md|never|gh run rerun
```

Code marks and bold are free, matching removes them; the words, their case and
punctuation are not. Case h of these checks in `skills_test.sh` counts the
SKILL-3.13 lines of a missing `test/SKILL.md`: 2 becomes 3.

What the skills do with the answers:

- **Preamble section 11,** cited by Test step 4 and Review step 9 (and by "After
  the push" of Review step 5), only when a check but `review` is `cancel` after the
  wait. Exit 0: wait in the background, up to 30 minutes, until each run named has
  `run_attempt` 2 and status `completed`, then wait for the checks again and read
  them; a check whose link still ends in a job ID the script named is the old
  result. Exit 1: blocked, with the printed line. Another status: blocked, with the
  last line of standard error. The stage's comment names each `re-run:` job.
- **Review** asks `since-ready` in the background every 30 seconds until exit 0,
  for up to 10 minutes, also after its own push. Still 1: blocked with the
  `- CI:` line of the rows. Still 3: blocked with `- <last line of standard
  error>`.
- **Merge** asks once. 1 and 3 as Review, together with its other lines.
- The blocked comment for exit 1 ends with the way out: make the pull request a
  draft and ready again, or push.
- The writes each skill lists get `ci.sh rerun <pr>` in Test and Review, in the
  place of `gh run rerun`.

### Runs on GitHub

Links and output go in the pull request body, in Evidence or as an update of it.

| Criterion | On this change's own pull request |
|---|---|
| AC1 | The newest `pull_request` run of `ci.yml` on a head pushed while it is a draft: `gh api REPO/actions/runs/<id>/jobs --jq '.jobs[].name'` prints exactly `trace (ubuntu-latest)` and `trace (windows-latest)`, in any order |
| AC2, marking ready | On the same head sha a second run, created at or after the ready event, whose jobs are those two and `trace (macos-latest)`; `ci.sh since-ready <pr>` prints `yes:` with its ID |
| AC2, a later push | A run on a later head pushed while ready, with the same three jobs. When Review pushes nothing, F0 below shows it |
| AC3 | Only after the merge: the `push` run on the merge commit has the three jobs. Its link goes in a comment on the pull request; the body says before the merge that it is still to come |

Fixtures, for the rest of AC2 and for AC4:

- **Base:** `fixture/base-268`, cut from the change branch, without
  `claude-code-review.yml`, and with a `ci.yml` whose `branches` is that base and
  whose job only echoes; events, matrix and names as in the change.
  `fixture/base-268-plain` is the same with a `ci.yml` whose text has no
  `ready_for_review` and a matrix of `ubuntu-latest` alone. No fixture targets
  `main`.
- **Pull requests:** made as `scripts/tests/merge_fixture.sh` does, at
  `stage:merge` and `risk:low`, with an `## AI review` comment that names the head,
  opened as a draft and marked ready when its run is green. Each run is
  `claude -p "/gimli:merge <n>"` with `--plugin-dir` a clone of the change branch.
- **F0:** opened as a draft, marked ready, one more push: three runs, with two,
  three and three jobs.
- **F1 to F3:** in the tables of SKILL-8.17.
- Afterwards the issues and pull requests are closed and the branches deleted.

## Cases

### SKILL-3.13: A CI job that never started

Implemented by: T4 (the cases) and T6 (rows). The scenario keeps the evidence it
has.

`rerun 7`. `<b> <run>/<job> <name>` is a check of bucket `<b>` with the link
`https://github.com/o/r/actions/runs/<run>/job/<job>`; `W` is
`trace (windows-latest)`, `M` `trace (macos-latest)`, `L` `trace (ubuntu-latest)`.
"Base" is `pass 201/11 L`, `cancel 201/12 W`, run 201 at attempt 1 with the jobs
11 `success` 5 steps and 12 `cancelled` 0 steps.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | Base | 0, `re-run: run 201, job 12, trace (windows-latest)`; calls `checks 7`, `run 201`, `jobs 201`, `rerun 201` |
| b | edge | Base and `cancel 201/13 M`, job 13 `cancelled` 0 steps | 0, the lines of jobs 12 and 13; one `rerun 201` |
| c | edge | Base and `cancel 202/21 lint`, run 202 at attempt 1, job 21 `cancelled` 0 steps | 0, the line of job 12, then `re-run: run 202, job 21, lint`; `rerun 201`, `rerun 202` last |
| d | edge | Base and `fail 300/1 review` and `pending 301/1 review` | as a |
| e | edge | Base with `pass 200/9 M`, run 200 (the draft's) at attempt 2 | as a: only the run of the cancelled job counts |
| f | edge | Base, but `gh pr checks` exits 8 after whole rows | as a |
| g | failure | Base, a step ran: job 12 `cancelled` 1 step | 1, `nothing re-run: a step of trace (windows-latest) ran`; no `rerun` |
| h | failure | Base and `fail 201/13 M` | 1, `nothing re-run: trace (macos-latest) failed`; only `checks 7` |
| i | failure | Base and `pending 201/13 M` | 1, `nothing re-run: trace (macos-latest) is pending`; only `checks 7` |
| j | failure | Base, run 201 at attempt 2 | 1, `nothing re-run: run 201 was re-run before`; no `jobs`, no `rerun` |
| k | failure | Case c, but run 202 at attempt 2 | 1, `nothing re-run: run 202 was re-run before`; no `rerun` |
| l | failure | Base and `cancel` with the link `https://ci.example/7`, named `ext` | 1, `nothing re-run: ext is not an Actions job`; only `checks 7` |
| m | failure | Base, job 12 `success` 5 steps; again without job 12 (`page` `1`) | 1, `nothing re-run: trace (windows-latest) is no cancelled job of run 201` |
| n | edge | Only `pass 201/11 L`; only `cancel 300/1 review`; only `end`; exit 1 with `no checks reported on the 'x' branch` on standard error | each 1, `nothing re-run: no check is cancelled` |
| o | failure | `checks 7` exits 1 with no output and another message; whole rows without `end`; a bucket `new` | each 3, `ci.sh: could not read the checks of #7` |
| p | failure | `run 201` exits 1; gives `x` | each 3, `ci.sh: could not read run 201` |
| q | failure | `jobs 201` exits 1 after whole rows; `page` `3` with two jobs; no `page` | each 3, `ci.sh: could not read the jobs of run 201`; no `rerun` |
| r | failure | Case c, `rerun 202` exits 1; then `rerun 201` exits 1 | 3, `ci.sh: could not re-run run 202`, standard output has the line of job 12; then 3, `ci.sh: could not re-run run 201`, no output, no `rerun 202` |
| s | failure | No argument; `rerun`; `rerun 7 8`; `restart 7`; `rerun x` | each 2, no call; the usage text, for the last `ci.sh: issue must be a number, got 'x'` |

Filter case (with `jq`): checks JSON with a link and one with an empty link, and a
jobs answer with `"steps": []`, `"steps": null` and `"conclusion": null`, give the
rows above, with an empty field for the empty link and for the null conclusion.

### SKILL-3.17: Test passes on a draft without every system

Implemented by: T6 (rows). No script case: Test asks no script whether a job is
missing, it reads the checks there are. The proof is this change's own Test stage:
`## Test` lists `trace (ubuntu-latest)` and `trace (windows-latest)` as `pass`, no
macOS check, and the issue moves to `stage:evidence`.

### SKILL-7.15: Review waits for the run that marking ready starts

Implemented by: T4 (the cases) and T6 (rows). Proof: this change's own Review
stage. The "no" it waits through is in SKILL-8.17, the re-run in SKILL-3.13.

`since-ready 7` on the base fixture. All exit 0.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | run 102 CI `30:04`, run 101 CI `05:00` (newest first, as GitHub gives them) | `yes: CI run 102 on H since S`; calls `ready 7`, `workflows H`, `workflows B`, `runs H`, `count 102` |
| b | edge | The rows of a in the other order | as a |
| c | edge | Run 102 at exactly `30:00` | as a |
| d | edge | Never a draft: no event, created `00:00`; run 101 CI `00:02` | `yes: CI run 101 on H since 2026-12-28T10:00:00Z` |
| e | edge | Pushed while ready: only run 103 CI `40:00` | `yes: CI run 103 on H since S` |
| f | edge | `lint.yml` listens too, after `ci.yml`; run 102 CI `30:04`, run 104 LINT `30:05` | `yes: CI run 102, LINT run 104 on H since S` |
| g | edge | `lint.yml` listens too and has no run; run 102 CI `30:04` | `yes: CI run 102 on H since S` |
| h | edge | Behind its base: `ci.yml` at `H` without `ready_for_review`; run 102 CI `30:04` | as a |
| i | edge | Path of run 102 is `CI@refs/heads/x`; two runs on two pages, each page `page` `2` | as a |

In the lines `CI`, `LINT`, `H` and `S` stand for their full text.

Filter cases (with `jq`): a pull request with no event gives `-`; with two events
the later time; a draft gives `true`. A workflows answer with a CRLF file, a tab
before `pull_request`, a `README.md`, a folder and a `b.yaml` gives lines for the
two workflow files only, without CR or tab, then `end`; with `dir` null only `end`;
with `commit` null no row; with a null or truncated text an `unread` row. A runs
page gives its `run` rows and one `page` row.

### SKILL-8.17: No CI run since the pull request became ready

Implemented by: T4 (the cases), T6 (rows) and the Test stage (F1 to F3).

`since-ready 7` on the base fixture. "No":

| Case | Kind | Given | Expected, exit 1 |
|---|---|---|---|
| a | normal | Only run 101 CI `05:00` | `no: run 101, the newest of CI on H, is from before S`; no `count` |
| b | normal | No run | `no: no run of CI on H` |
| c | edge | Ready twice: the row has the last, `30:00`; run 102 CI `20:04`, from the first | `no: run 102, the newest of CI on H, is from before S` |
| d | edge | Run 102 CI at `29:59` | as c |
| e | edge | Run 105 CI `30:04` on `O`; run 106 CI `30:04` on `H` with event `push` | `no: no run of CI on H` |
| f | edge | Only the AI review ran: run 107 REV `30:04`, run 101 CI `05:00` | as a |
| g | edge | Run 102 CI `30:04`, `count 102` gives `0` | `no: run 102 of CI on H has no job` |
| g | edge | Run 103 CI `30:06` with 2 jobs, run 102 CI `30:04` with 0, then 3; run 101 `05:00` | the no of run 102, then yes with run 103; run 101 is not counted |
| g | edge | Run 103 CI `30:06`, run 102 CI `30:04` `cancelled` | yes with run 103; run 102 is not counted |
| g | edge | Only run 102, `cancelled`, 0 jobs | the no of run 102 |
| h | edge | `lint.yml` listens too; run 104 LINT `30:05`, run 101 CI `05:00` | as a |
| i | edge | `lint.yml` listens too; no run | `no: no run of CI, LINT on H` |
| j | edge | A draft, with run 102 CI `30:04` | `no: the pull request is a draft`; only `ready 7` |
| k | edge | Unclear files listen. At `H` and `B` only `ci.yml`, with the lines, in turn: `on: {pull_request: {types: [ready_for_review]}}`; `{"on": {"pull_request": {"types": ["ready_for_review"]}}}`; `on: [pull_request]` and `    if: github.event.action == 'ready_for_review'`; `on:`, `  pull_request:` and `    types: ["opened"] # not ready_for_review`. No run | each `no: no run of CI on H` |

"Not applicable", exit 0 with that line, and no `runs` call:

| Case | Kind | Given |
|---|---|---|
| l | normal | `ci.yml` at `H` and `B` without `ready_for_review`; `claude-code-review.yml` listens, as in a project `/gimli:setup` set up. Again with that file named `claude-code-review.yaml` |
| m | edge | `ci.yml` at both with `# ready_for_review`, `  # ready_for_review`, `on:`, `  pull_request: # and ready_for_review` |
| n | edge | Only `label.yml` at both: `on:`, `  pull_request_target:`, `    types: [ready_for_review]`, `  pull_request_review:`, `    if: github.event.pull_request.draft == false` |
| o | edge | No workflow folder at either (`end` alone) |

Failed reads, exit 3, nothing on standard output, nothing asked after it:

| Case | Kind | Given | Expected |
|---|---|---|---|
| p | failure | `ready 7` exits 1; no output; a row of four fields; a head that is no sha; `isDraft` `null` | `ci.sh: could not read pull request #7` |
| q | failure | `workflows H` exits 1 after whole rows; no `end`; an `unread` `ci.yml`, with `end` | `ci.sh: could not read the workflow files at H` |
| r | failure | `workflows B` exits 1 | `ci.sh: could not read the workflow files at B` |
| s | failure | `runs H` exits 1 after the rows of a "yes"; no `page`; `page` `2` with one run | `ci.sh: could not read the runs on H` |
| t | failure | Run 102 CI `30:04`; `count 102` exits 1; gives nothing | `ci.sh: could not read the jobs of run 102` |
| u | failure | An `awk` first on `PATH` that exits 1 | exit 3, nothing on standard output |

Usage as case s of SKILL-3.13, with `since-ready`.

Runs of Merge:

| Case | Kind | Given | Expected |
|---|---|---|---|
| F1 | normal | On `fixture/base-268`; its head takes `ready_for_review` out of the `types` of `ci.yml`, so marking it ready starts nothing. `ci.sh since-ready <pr>` prints `no: run <id>, the newest of …` | One `## Merge: blocked` with the line `- CI: no run on <sha> since the pull request was marked ready` and no other line that starts with `- `. The pull request is open, the issue at `stage:merge` |
| F2 | failure | On `fixture/base-268`, with a run since ready; first on `PATH` a `gh` that exits 1 for an argument with `actions/runs?` and else runs the real one | One `## Merge: blocked` with `- ci.sh: could not read the runs on <sha>`. Not merged |
| F3 | edge | On `fixture/base-268-plain`, marked ready after its only run. `ci.sh since-ready <pr>` prints `not applicable: …` | Merged into that base without a comment, as before this change |
