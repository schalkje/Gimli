# Test design: Leave out the systems that already passed

Part of the [change folder for #434](design.md).

The cases for `scripts/tests/ci_systems_test.sh` (new, T4), `scripts/tests/ci_test.sh`
and `scripts/tests/merge-check_test.sh` (T3), with the interface of
`scripts/ci-systems.sh` and what `ci.yml` does with it. T3 and T4 build from this
file without asking.

In this file `H` is 40 times `a`, `O` is 40 times `c`, `L` is `trace (ubuntu-latest)`,
`M` is `trace (macos-latest)`, `W` is `trace (windows-latest)`, `P` is the skipped
placeholder `trace (${{ matrix.os }})`, `ALL` is
`["ubuntu-latest", "macos-latest", "windows-latest"]` and `TWO` is
`["ubuntu-latest", "windows-latest"]`.

## Interface of ci-systems.sh

```sh
sh scripts/ci-systems.sh <event> <draft> <head>
```

| Input | Meaning |
|---|---|
| `<event>` | `github.event_name` |
| `<draft>` | `github.event.pull_request.draft`: `true`, `false`, or empty on a push |
| `<head>` | `github.event.pull_request.head.sha`, empty on a push. Never `GITHUB_SHA`, which is the merge commit |
| `GH_TOKEN` | For `gh` only; the script does not look at it |
| `GITHUB_RUN_ID`, `GITHUB_RUN_ATTEMPT` | Set by Actions; both may be unset |

- **Standard output:** exactly one line, a JSON list in the order ubuntu, macos,
  windows, written as `ALL` is, with `, ` between the names; `[]` when none is left.
- **Exit 0** whenever a list is printed, also after every failure to read. **Exit 2:**
  not exactly three arguments; the header comment goes to standard error, standard
  output stays empty, `gh` is not called. **Exit 3:** `lib.sh` is not next to the
  script, or the list cannot be written.
- **Standard error** is only the lines below, after whatever `gh` itself says there,
  which is passed through.

### Decisions, first match wins

| # | When | Prints | Standard error | Reads |
|---|---|---|---|---|
| 1 | `<event>` is not `pull_request` | `ALL` | nothing | none |
| 2 | `<draft>` is `true` | `TWO` | nothing | none |
| 3 | `<draft>` is not `false` | `ALL` | `ci-systems.sh: draft is neither true nor false: '<draft>'; all three systems run` | none |
| 4 | `<head>` is not 40 or 64 characters of `0-9a-f` | `ALL` | `ci-systems.sh: the head commit is no sha: '<head>'; all three systems run` | none |
| 5 | A read fails or is not whole | `ALL` | `ci-systems.sh: could not read the runs on <head>; all three systems run`, or `ci-systems.sh: could not read the jobs of run <id>; all three systems run` | no further one |
| 6 | A job that is not known | `ALL` | `ci-systems.sh: run <id> has a job that is not known: <name>; all three systems run` | no further one |
| 7 | The rules cannot run (`awk` fails) | `ALL` | `ci-systems.sh: unexpected answer from gh; all three systems run` | no further one |
| 8 | Otherwise | the systems without a pass | per system left out, in list order: `ci-systems.sh: <os> passed on <head>; left out` | all |

Checks 1 to 4 and the printing of `ALL` are shell, not `awk`.

### The reads

One list of runs, then the jobs of each run that counts, in the order listed:

```sh
gh api --paginate "repos/{owner}/{repo}/actions/workflows/ci.yml/runs?head_sha=$HEAD&event=pull_request&per_page=100" --jq "$FILTER_RUNS"
gh api --paginate "repos/{owner}/{repo}/actions/runs/$ID/jobs?filter=all&per_page=100" --jq "$FILTER_JOBS"
```

| Filter | Rows, TAB between the fields (`@tsv`) |
|---|---|
| `FILTER_RUNS` | `run`, `.id`, `.head_sha`, `.event`; per page last `page`, `.total_count` |
| `FILTER_JOBS` | `job`, `.name`, `.conclusion` (empty while unfinished); per page last `page`, `.total_count` |

- **Another workflow** (the AI review, `claude.yml`, another CI file) is never read:
  the address names `ci.yml`.
- **A run counts** when its row has `<head>` and `pull_request`, although the address
  asks for both. One exception: the run `GITHUB_RUN_ID` while `GITHUB_RUN_ATTEMPT` is
  `1` is not read, as it has no `trace` job yet. In a later attempt it is read like any
  other. With either variable unset, every run is read.
- **A read is whole** when `gh` exits 0, every row has the shape above (`.id` and
  `.total_count` digits, `.head_sha` a sha, `.event` and `.name` not empty), the last
  row is a `page` row and the other rows are at least as many as that total. A CR at
  the end of a line is dropped.

### The rules

| Job of a counted run | Effect |
|---|---|
| `L`, `M` or `W`, exactly, with `success` | A pass of that system |
| `L`, `M` or `W` with anything else, also empty | Keeps that system in |
| `systems`, any conclusion | None |
| `P` or `trace`, with `skipped` | None: the job of a run that had no system to run |
| Anything else, also `P` or `trace` with another conclusion | Not known (row 6) |

A system is left out only when it has at least one pass and nothing keeps it in.

- **All attempts count** (`filter=all`). A failure or a cancel that a re-run turned
  into a pass keeps the system in, and so does a pass that a re-run turned into a
  failure. It costs one run of that system too many, never one too few.
- **A run without a job of a system** neither gives a pass nor keeps one in, also while
  it is unfinished.
- **No run, or no job,** gives `ALL`, not `[]`. `[]` means that all three passed.
- **"Re-run all jobs"** of a ready run judges its earlier attempts, so what passed
  there is left out. "Re-run failed jobs" and `ci.sh rerun` do not run a passed
  `systems` again; GitHub reuses its output.

## What ci.yml does with it

The jobs, apart from comments. `trace` keeps its name, `runs-on`, timeout, shell and
steps; `on`, the workflow's `permissions` and `concurrency` stay.

```yaml
jobs:
  systems:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: read
      actions: read
    outputs:
      os: ${{ steps.choose.outputs.os }}
    steps:
      - uses: actions/checkout@<the same pin and version comment as trace>
        with:
          fetch-depth: 1
          persist-credentials: false

      - name: Choose the systems
        id: choose
        env:
          GH_TOKEN: ${{ github.token }}
          EVENT: ${{ github.event_name }}
          DRAFT: ${{ github.event.pull_request.draft }}
          HEAD_SHA: ${{ github.event.pull_request.head.sha }}
        run: |
          os=$(sh scripts/ci-systems.sh "$EVENT" "$DRAFT" "$HEAD_SHA")
          echo "os=$os" >> "$GITHUB_OUTPUT"

  trace:
    name: trace (${{ matrix.os }})
    needs: systems
    if: needs.systems.outputs.os != '[]'
    strategy:
      fail-fast: false
      matrix:
        os: ${{ fromJSON(needs.systems.outputs.os) }}
```

- The assignment stands on its own line: inside `echo "os=$(...)"` a failed script
  would not fail the step.
- `if` has no `always()`: when `systems` fails or is cancelled, `trace` is skipped and
  the red `systems` check holds the change.
- With `[]` the job `trace` is skipped before its matrix is read. GitHub then lists one
  skipped check under the name that is not filled in (`P`, as far as known). No script
  may need that exact name in `gh pr checks`. It is none of `L`, `M`, `W` and `review`,
  so it hides no check of a system; its bucket `skipping` is neither red nor a pass.

## Shared fixtures and conventions

- **Style** of `ci_test.sh`: POSIX sh, bash 3.2 and dash, no network. A stub `gh` first
  on `PATH`, proven by a probe call; one log line per call; a call or a flag it does
  not know is logged as `unknown call: ...` and exits 97. No `case` pattern without a
  leading `(` inside `$( )`. Lines start `ok text <ID>:`, and a last line sums up.
- **Comparing:** exit status, the whole of standard output, the whole of standard error
  (`ci.sh` with status 3: its last line, as now) and the calls.
- **The environment of the runner.** The tests also run in Actions, so
  `ci_systems_test.sh` unsets `GITHUB_RUN_ID` and `GITHUB_RUN_ATTEMPT` first and sets
  them per case.
- **Calls of `ci-systems.sh`** are logged as `runs <head>` and `jobs <id>`. The stub
  answers only the two addresses above, with `--paginate`, from `runs_<head>` and
  `jobs_<id>` (`.rc`, `.err`, `.json` as in `ci_test.sh`); a read without a file exits 1.
- **Rows:** `run 101` is `run 101 H pull_request`; `ok L` is `job L success`; `page n`
  is the last row.
- **The base fixture** of `ci-systems.sh pull_request false H`: `GITHUB_RUN_ID=102`,
  `GITHUB_RUN_ATTEMPT=1`; runs `run 102`, `run 101`, `page 2`; jobs of 101: `ok
  systems`, `ok L`, `ok W`, `page 3`. Result: `["macos-latest"]`, exit 0, the left-out
  lines of `ubuntu-latest` and `windows-latest`, calls `runs H`, `jobs 101`.
- **`since-ready` rows** of `ci.sh` get a seventh field, `.status`, after `.event`. In
  `ci_test.sh` `r` takes it as a sixth argument, `completed` when left out (`${6-completed}`,
  so that an empty one can be given). The real-`ci.sh` row in `merge-check_test.sh` and
  the JSON of "filter: a page of runs" get it too.
- **The code is free** in how the `awk` program and the shell variables are built, and
  in the wording of header comments. The usage text is read from the script, as now.
- **Trial break:** case a of `ci-systems.sh` with `W` of run 101 as `failure` must no
  longer give its expected result. `ci_test.sh` keeps its own.

## Cases

### SKILL-3.17: Test passes on a draft without every system

Not changed by the delta; the draft's list moves from `ci.yml` into the script.

Implemented by: T3, T4.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| d1 | normal | `pull_request true H` | `TWO`, exit 0, no standard error, no call |
| d2 | edge | `pull_request true ''` | `TWO`, no call: a draft needs no head |
| d3 | edge | `ci_test.sh` | T3 removes the case "a draft runs Linux and Windows only", which looks for the old matrix in `ci.yml`. "A draft's run cannot cancel a full one" stays. d1 and y1 replace it |

### SKILL-3.18: A CI job that never ran, also after its re-run

Not changed by the delta, but the job `systems` reaches it: it passes in every run, so
it would be the "one other job that passed" of a run in which no system ran at all.

**The rule** in `ci.sh`, part of `never-ran`: a passed job named `systems` is the "at
least one" passed job of its run only when `gh pr checks` also has a `pass` check whose
name starts `trace (`. It must still have passed like every other job. No line that is
printed changes.

Implemented by: T3 (`ci_test.sh`, on `never-ran 7`, run 201 at attempt 2).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| u | normal | A ready run with macOS alone: checks `pass` `L` 200/8, `pass` `W` 200/9, `pass` `systems` 201/11, `cancel` `M` 201/12; jobs of 201: `systems` success and `M` cancelled with 0 steps, in both attempts | Exit 0, `never ran: run 201, job 12, trace (macos-latest)`; calls `checks 7`, `run 201`, `jobs 201` |
| v | failure | No system ran: checks `pass` `systems` 201/11, `cancel` `L`, `M`, `W` of run 201; jobs: `systems` success and the three cancelled with 0 steps, in both attempts | Exit 1, `no: no job of run 201 passed` |
| w | failure | As v with a `pass` check `lint` of another run | The same |
| x | edge | Linux passed in the draft, the two others never ran: checks `pass` `L` 200/8, `pass` `systems` 201/11, `cancel` `M` 201/12, `cancel` `W` 201/13; jobs: `systems` success and `M` and `W` cancelled with 0 steps, in both attempts | Exit 0, the `never ran:` lines of jobs 12 and 13 |
| y | failure | `systems` never started: checks `pass` `lint` 200/1, `cancel` `systems` 201/12, `skipping` `P` 201/13; jobs: `systems` cancelled with 0 steps, `P` skipped, in both attempts | Exit 1, `no: trace (${{ matrix.os }}) of run 201 did not pass` |

### SKILL-7.15: Review waits for the run that marking ready starts

Implemented by: T4 (which systems the run has, `ci_systems_test.sh`), T3 (`ci_test.sh`,
`merge-check_test.sh`).

`ci-systems.sh`, the base fixture unless the case says otherwise:

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The base fixture | As the conventions say |
| b | normal | `push '' ''`; also `workflow_dispatch false H` | `ALL`, no standard error, no call |
| c | failure | `pull_request '' H`; also draft `x` | `ALL`, the line of row 3, no call |
| d | failure | `<head>` empty, `main`, 39 characters, 40 with a capital | `ALL`, the line of row 4, no call |
| e | edge | Runs `run 102`, `page 1` | `ALL`, no standard error, calls `runs H` |
| f | edge | Runs `page 0` | `ALL`, calls `runs H` |
| g | edge | Jobs of 101: `page 0` | `ALL`, no standard error |
| h | failure | Jobs of 101: `ok L`, `job W <c>`, `page 2`, for each `<c>` of `failure`, `cancelled`, `skipped`, `timed_out`, `neutral`, `action_required`, `stale`, `startup_failure` and empty | `["macos-latest", "windows-latest"]`, the ubuntu line only |
| i | failure | Runs `101`, `100`, `page 2`; `W` success in 101 and failure in 100; then the other way round | `W` is kept both times |
| j | failure | Jobs of 101: `job W failure`, `ok W` (a re-run made it pass); then `job W cancelled`, `ok W`; then `ok W`, `job W failure` | `W` is kept each time: `ALL`, no standard error |
| k | edge | Run 101 passes `L` only, run 100 passes `W` only | `["macos-latest"]`, two lines |
| l | edge | Run 101 passes `L` and `W`, run 100 passes `M` | `[]`, three lines in the order ubuntu, macos, windows |
| m | edge | Base jobs plus `job P skipped` and `job trace skipped`; `systems` with `failure` | As a |
| n | failure | Base jobs plus one of: `lint` success, `review` success, `trace (ubuntu-24.04)` success, `Trace (ubuntu-latest)` success, `P` success, `P` empty | `ALL`, the line of row 6 with that name, no left-out line |
| o | failure | Runs `101`, `100`; run 101 has a `lint` job | `ALL`; calls `runs H`, `jobs 101` |
| p | edge | `GITHUB_RUN_ATTEMPT=2`; jobs of 102: `job W failure`, `page 1` | `W` is kept: `["macos-latest", "windows-latest"]`; calls `runs H`, `jobs 102`, `jobs 101` |
| q | edge | `GITHUB_RUN_ATTEMPT=2`; jobs of 102: `ok M`, `page 1` | `[]`; "re-run all jobs" leaves out what passed |
| r | edge | `GITHUB_RUN_ID` unset; jobs of 102 as q | `[]`, the same calls as p |
| s | edge | Rows `run 90 O pull_request` and `run 91 H push` beside 101, `page 4`; both have jobs files with three passes | As a; neither is read |
| t | edge | Runs on two pages: `run 102`, `page 2`, `run 101`, `page 2`; jobs of 101 on two pages with a `W` failure on the second | `W` is kept |
| F1 | failure | The runs read exits 1 after its whole rows, with `.err` `HTTP 403` | `ALL`, exit 0, standard error `HTTP 403` and the line of row 5 for the runs; calls `runs H` |
| F2 | failure | Runs: empty output; rows without `page`; `run 101`, `page 2`; a `run` row after the last `page`; an id `x`; a sha `main`; a row of three fields | Each as F1 without `HTTP 403` |
| F3 | failure | Runs `101`, `100`, `page 2`; 101 passes all three; the jobs of 100 exit 1 | `ALL`, the line of row 5 for run 100; nothing is left out |
| F4 | failure | Jobs of 101: fewer than the total; no `page` row; a row of two fields; an empty name; empty output | `ALL`, the line of row 5 for run 101 |
| F5 | failure | `awk` on `PATH` exits 1 | `ALL`, exit 0, the line of row 7, calls `runs H` |
| U | failure | No argument, two, four | Exit 2, nothing on standard output, the usage text, no call |

With `jq`, the filters of the script on JSON (skipped with a line where `jq` is not
installed):

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| J1 | normal | A page of runs with 102 and 101; a page of jobs for 101 with `systems`, `L` and `W` success | The rows of the base fixture, and its result |
| J2 | edge | `W` with `"conclusion":null` | The row ends in an empty field; `W` is kept |

The text of `ci.yml`, in `ci_systems_test.sh` (fixed strings, so that CRLF does not
matter):

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| y1 | normal | `ci.yml` | Has `os=$(sh scripts/ci-systems.sh "$EVENT" "$DRAFT" "$HEAD_SHA")` and `echo "os=$os" >> "$GITHUB_OUTPUT"` |
| y2 | failure | `ci.yml` | Has the four `env` lines as above, so never `GITHUB_SHA` for the head |
| y3 | normal | `ci.yml` | Has `needs: systems`, `if: needs.systems.outputs.os != '[]'` and `os: ${{ fromJSON(needs.systems.outputs.os) }}` |
| y4 | failure | `ci.yml` | Exactly one line starts `      actions: read`, one has `GH_TOKEN:`, two have `persist-credentials: false` |
| y5 | failure | `ci.yml` | No `always()`, and no `github.event.pull_request.draft && '[` |

`ci.sh since-ready 7` in `ci_test.sh`. Every existing case keeps its result, with
`completed` rows.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| j | normal | Base fixture, runs 102 `30:04` `completed` and 101 `05:00` `completed` | `yes: ... run 102 ...`, calls with `count 102` |
| k | edge | 102 `30:04` `completed`, 101 `05:00` `in_progress`: from before the mark | The same |
| l | edge | 102 `completed`; unfinished rows of a push, of another commit and of `claude-code-review.yml` since the mark | The same |

`merge-check_test.sh`, with the fake `ci.sh` (`since-ready` says yes):

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| m | normal | Checks `pass` `L`, `M`, `W` and `systems`, `skipping` `P` | `met: CI`, exit 0 |
| n | failure | The same with `W` as `fail` `FAILURE` `https://ci/1` | `- CI: trace (windows-latest) FAILURE, https://ci/1`, exit 1 |

### SKILL-8.17: No CI run since the pull request became ready

**The rule** of `since-ready`: after the check that no newest run is from before the
mark, and before any count of jobs, every run of a listening workflow since the mark
must have the status `completed`, exactly. The first that has not, in the order of the
workflow files and then of the rows, gives exit 1 and
`no: run <id> of <path> on <head> has not finished`, with `<path>` without `@<ref>`.
Its conclusion does not count here: the checks say that.

Implemented by: T3.

`ci_test.sh`, base fixture; "no" is exit 1, the line, and no `count` call.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| v | normal | 102 `30:04` `in_progress`, 101 `05:00` | `no: run 102 of .github/workflows/ci.yml on H has not finished` |
| w | edge | 102 as `queued`, `waiting`, `requested`, `pending`, `Completed` and empty | The same line each time |
| x | edge | 103 `30:06` `completed`, 102 `30:04` `in_progress` | `no: run 102 of ... has not finished`: not only the newest |
| y | edge | 102 `queued` with `count_102` 0 | "has not finished", not "has no job" |
| z | edge | Two workflows listen: `ci.yml` 102 `30:04` `completed`, `lint.yml` 104 `30:05` `in_progress` | `no: run 104 of .github/workflows/lint.yml on H has not finished` |
| aa | edge | `ci.yml` 102 `in_progress`, `lint.yml` 101 `05:00` `completed` | The line "is from before" of `lint.yml`, as now |
| ab | edge | The row of 102 with a path `ci.yml@refs/heads/x`, `in_progress` | The line of v |
| ac | failure | A run row of six fields, without a status | Exit 3, `ci.sh: could not read the runs on H` |
| ad | edge | With `jq`: a run with `"status":null` | The row ends in an empty field; the line of v |
| ae | failure | Trial break: case j with 102 `in_progress` | The `yes` of case j no longer holds |

`merge-check_test.sh`, with the real `ci.sh`:

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| R4 | failure | R1 with run 102 `in_progress` (`ready_at` takes the status as a third argument, `completed` when left out) | `- CI: no run on H since the pull request was marked ready`, below it `  no: run 102 of .github/workflows/ci.yml on H has not finished`, the rest met, exit 1 |

`merge-check.sh` itself does not change.

## Added after the final review

The check of the job `systems` is named `Gimli systems`, and `Gimli systems (draft)` in a draft's run (`ci.yml`, y6), so that such a run
cannot hide the job of a ready one. Everything this file says of the job `systems` in
`ci-systems.sh` and `never-ran` holds for both names (`ci_systems_test.sh` m,
`ci_test.sh` v).

| Case | Kind | Given (`merge-check_test.sh`) | Expected |
|---|---|---|---|
| o | failure | `L`, `W` and `Gimli systems (draft)` pass, no `Gimli systems`, `since-ready` says yes | `- CI: no check trace (macos-latest) on H`, exit 1 |
| p | failure | As o, with `systems` failed | the line of o, then `- CI: Gimli systems FAILURE, https://ci/2`, exit 1 |
| q | failure | As o, with a skipped placeholder of the matrix | the line of o, exit 1 |
| r | edge | Checks `pass` `systems` and `test`, as another project has them | `met: CI`, exit 0 |

## Added in Review: the age of a pass

A run row has a fifth field, `recent` or `old`: old from 24 hours after `created_at`.
Cases in `ci_systems_test.sh`:

| Case | Kind | Given | Expected |
|---|---|---|---|
| o1 | edge | Run 101, with `L` and `W` passed, is old | all three |
| o2 | edge | Run 101 recent as in the base; run 100 old, `L` passed, `W` failed | macOS and Windows |
| F2 | failure | A run row with an empty age | all three, could not read the runs |
| J3 | happy | A run created in 2020, through the real filter | its row says `old` |

## Not covered by a script case

GitHub's own behaviour: that a skipped `trace` job is listed under a name that hides no
system, that a job with `[]` is skipped without an error, and that "Re-run failed jobs"
reuses the output of `systems`. Evidence shows the first two with a pull request that is
marked ready, a draft and ready again on one commit.
