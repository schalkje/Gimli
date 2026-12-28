# Test design: refuse a stage move that skips a stage

Part of the [change folder for #336](design.md).

The cases for STAGE-11, implemented in `scripts/tests/stage_test.sh`.

## Shared fixtures and conventions

- **Style:** as `scripts/tests/notes_test.sh`: a temporary directory removed on
  exit, `ok`/`bad` lines that start with the scenario ID, a
  `stage_test: N passed, N failed` summary and status 1 on any failure.
- **`gh` stub:** the one of `notes_test.sh`, first on `PATH` and probed before
  any case. It logs one line per call with `--body` and `--jq` values replaced
  by `<body>` and `<jq>`, writes the body to `$STUB_BODY`, and answers
  `issue view` with `$STUB_VIEW`: the state, a space, then the stage names
  without `stage:`, space separated (`OPEN evidence`; `OPEN ` for none). The
  log is emptied and the body file removed before each case.
- **Calls:** the whole log is compared, in order. `V` is
  `issue view 7 --json labels,state --jq <jq>`, `C` is
  `issue comment 7 --body <body>`, `E(r,a)` is
  `issue edit 7 --remove-label r --add-label a` (a flag with `-` is left out),
  `RO` is `issue reopen 7` and `CL` is `issue close 7`.
- **Output:** stdout, stderr and the comment body are compared whole, the body
  byte for byte (no trailing newline). `→` is built as in `notes_test.sh`.
- **Made (`old → new`):** status 0, stdout `#7: old → new`, stderr empty. The
  body is `Stage: old → new`, then each of `Skipped: ...` and the note that
  applies, each after one blank line.
- **Refused (`old → new`, stages S):** status 1, stdout empty, log `V` only, no
  body file, stderr exactly one line. `F` is the first stage of S; several
  stages are joined with `, ` and "skip it" becomes "skip them":
  `stage.sh: old → new skips S; nothing changed. Move to F first, or skip it on purpose with --skip before the issue number.`
- **Several labels:** the furthest in lifecycle order is the current stage,
  whatever order they come in. The refusal's `old` is that one stage. The
  comment and stdout keep all labels as today (`plan evidence`), and `r` is all
  of them, comma separated, in the order given.
- **Order:** argument errors, then the checks that end without a change (no
  target, already there, `parent` without a label, non-canonical label), then
  the skip check, then the comment. The issue's state plays no part in it.
- **Usage:** status 2, no `gh` call, stderr empty, stdout the header comment;
  the test looks only for `Move a GitHub issue` in it.
- **Trial break:** the refusal check for `evidence → review`, run after
  `7 assess` on `OPEN evidence` (a move that is made), must fail.

## Cases

Arguments follow `stage.sh`; the issue is 7.

### STAGE-11.1: A forward move past the next stage

Implemented by: T3.

| Case | Kind | Given (`$STUB_VIEW`; arguments) | Expected |
|---|---|---|---|
| a | normal | `OPEN evidence`; `7 review` | Refused `evidence → review`, S `assess` |
| b | edge | `OPEN plan`; `7 evidence` | Refused, S `build, test` |
| c | edge | `OPEN refine`; `7 merge` | Refused, S `plan, build, test, evidence, assess, review` |
| d | edge | `CLOSED build`; `7 merge` | Refused, S `test, evidence, assess, review`; no `RO` |
| e | edge | `OPEN plan evidence`; `7 review` | Refused `evidence → review`, S `assess` |
| f | edge | `OPEN evidence plan`; `7 review` | As e |
| g | edge | `OPEN evidence`; `7 review --skip` | As a: a flag after the stage is note text |
| h | edge | `OPEN evidence`; `7 review "done"` | As a: a note changes nothing |

### STAGE-11.2: Moves that skip nothing

Implemented by: T3.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | `OPEN evidence`; `7 assess` | Made `evidence → assess`; `V`, `C`, `E(stage:evidence,stage:assess)` |
| b | normal | `OPEN review`; `7 build` | Made `review → build`; `V`, `C`, `E(stage:review,stage:build)` |
| c | edge | `OPEN build`; `7 close` | Made `build → close`; `V`, `C`, `E(stage:build,-)`, `CL` |
| d | edge | `OPEN plan`; `7 parent` | Made `plan → parent`; `V`, `C`, `E(stage:plan,-)` |
| e | edge | `CLOSED merge`; `7 build` | Made `merge → build`; `V`, `C`, `RO`, `E(stage:merge,stage:build)` |
| f | edge | `OPEN plan evidence`; `7 assess` | Made `plan evidence → assess`; `V`, `C`, `E(stage:plan,stage:evidence,stage:assess)` |
| g | edge | `OPEN build evidence`; `7 evidence` | Made `build evidence → evidence`; `V`, `C`, `E(stage:build,stage:evidence,stage:evidence)` |
| h | edge | `OPEN review`; `7 review` | Status 0, stdout `#7: already at review`; `V` |
| i | edge | `OPEN evidence`; `7` | Status 0, stdout `evidence`; `V` |
| j | failure | `OPEN bogus`; `7 review` | Status 1, stderr `stage.sh: issue #7 carries a non-canonical stage label; fix it by hand first. Found: bogus`; `V`; no body |

In h and i stderr is empty and there is no body.

### STAGE-11.3: An issue without a stage

Implemented by: T3.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | `OPEN `; `7 build` | Made `none → build`; `V`, `C`, `E(-,stage:build)` |
| b | edge | `OPEN `; `7 merge` | Made `none → merge`; `V`, `C`, `E(-,stage:merge)` |
| c | edge | `CLOSED `; `7 review` | Made `none → review`; `V`, `C`, `RO`, `E(-,stage:review)` |
| d | edge | `OPEN `; `7 parent` | Status 0, stdout `#7: no stage label`; `V`; no body |

### STAGE-11.4: A skip that is asked for

Implemented by: T3.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | `OPEN evidence`; `--skip 7 review "hotfix only"` | Made `evidence → review`, body with `Skipped: assess.` and the note; `V`, `C`, `E(stage:evidence,stage:review)` |
| b | edge | `OPEN evidence`; `--skip 7 review` | As a, body ends at `Skipped: assess.` |
| c | edge | `OPEN refine`; `--skip 7 merge` | Made; `Skipped: plan, build, test, evidence, assess, review.` |
| d | edge | `CLOSED plan`; `--skip 7 test` | Made `plan → test`; `Skipped: build.`; `V`, `C`, `RO`, `E(stage:plan,stage:test)` |
| e | edge | `OPEN plan evidence`; `--skip 7 review` | Made `plan evidence → review`; `Skipped: assess.`; `E(stage:plan,stage:evidence,stage:review)` |
| f | edge | `OPEN evidence`; `--skip 7 assess` | Made, no `Skipped:` line |
| g | edge | `OPEN review`; `--skip 7 build` | Made, no `Skipped:` line |
| h | edge | `OPEN `; `--skip 7 merge` | Made, no `Skipped:` line |
| i | edge | `OPEN build`; `--skip 7 close` | As 11.2 c, no `Skipped:` line |
| j | edge | `OPEN plan`; `--skip 7 parent` | As 11.2 d, no `Skipped:` line |
| k | edge | `OPEN review`; `--skip 7 review` | As 11.2 h |
| l | failure | `--skip 7` | Usage |
| m | failure | `--skip` | Usage |
| n | failure | `7 --skip review` | Status 2, stdout empty, stderr `stage.sh: unknown stage '--skip'. Valid: refine plan build test evidence assess review merge close parent`; no `gh` call |
| o | failure | `OPEN bogus`; `--skip 7 review` | As 11.2 j: `--skip` does not override it |
