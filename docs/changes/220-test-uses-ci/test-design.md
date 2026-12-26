# Test design: Test uses CI's result

Part of the [change folder for #220](design.md).

The cases for the scenarios of the [stage-skills delta](specs/stage-skills/delta.md).
SKILL-3.12 has an automated check (T4). The rule itself is prose in the
skills: T6 tries it on the [trial cases](#trial-cases), and real runs show the
rest.

## Shared fixtures and conventions

### The SKILL-3.12 check

- A function `check_ci_rule <dir>` in `scripts/tests/skills_test.sh`, like
  `check_grilling`: it runs on the real skills folder in the same loop as
  `check_grilling` and `check_retro`, and on its own fixtures. It is not part
  of `check_skills`, so the existing fixtures without a `test` or `review`
  skill stay as they are.
- It prints three lines, in this order: the section, `test`, `review`. It
  returns 0 only when it printed no `FAIL` line.

| Name | Line |
|---|---|
| S+ | `ok SKILL-3.12: _shared/preamble.md has a section headed "Test commands and CI"` |
| S- | `FAIL SKILL-3.12: _shared/preamble.md has no section headed "Test commands and CI"` |
| P- | `FAIL SKILL-3.12: no _shared/preamble.md in <dir>` |
| C+(x) | `ok SKILL-3.12: x cites "Test commands and CI" of _shared/preamble.md` |
| C-(x) | `FAIL SKILL-3.12: x does not cite "Test commands and CI" of _shared/preamble.md` |
| E | `FAIL SKILL-3.12: no skills found in <dir>` |

- The heading matches as in SKILL-10.2: any level, an optional `N. ` before
  the words, trailing spaces and CR ignored, the words exact and
  case-sensitive.
- A skill cites the section as in SKILL-9.5: with CR, LF and tab turned into
  spaces and runs of spaces squeezed, its `SKILL.md` contains both
  `_shared/preamble.md` and `Test commands and CI`, case-sensitive.
- A missing `test` or `review` folder, or one with no `SKILL.md`, gives C-.
  A missing or empty skills folder gives E alone.
- Fixture `ok`: `_shared/preamble.md` with `## 7. Test commands and CI`, and
  `test/SKILL.md` and `review/SKILL.md` that each cite it. Each case builds
  `ok` under the temporary directory and changes one thing.
- The header comment of `skills_test.sh` names SKILL-3.12.
- Trial break: case c.

### The rule

What the delta and the design leave open, for T3 to write and T6 to judge:

- The workflow files are read from the change's worktree.
- A step runs a command when its `run` text calls it (design decision 3).
  A wrapper that would have to be followed, such as `make ci` or another
  action, is unclear, so the command runs locally.
- The exit status is hidden by `|| true` or another `||` that succeeds, by
  `continue-on-error` on the step or the job, by a pipe in a shell without
  `pipefail` (a step with no `shell:` set, on Linux or macOS), and by a later
  command in a shell that does not stop at the first failure.
- The log shows the command ran by the command's own output. GitHub's echo of
  the step's script (`Run ...`) is not proof: it appears whether or not the
  line was reached. A log that cannot be read is not proof.
- With several jobs or matrix legs running a command, one job with both signs
  is enough (a failed or cancelled leg already stops Test).
- A failed, cancelled or pending check is handled as today, whatever it runs.
  A local pass never outweighs a failed check, and no local run is made to
  replace a cancelled one before Test is blocked.
- In Test, the commands CI does not cover run again after the push of a fix
  (SKILL-3.2). In Review they run before the push (design decision 6).
- Lines of the `## Test` comment, one per command:
  `` `<command>`: passed in CI, job <job>, <run link> `` or
  `` `<command>`: exit 0, run locally: <why> ``. Without CI, `<why>` is
  `no CI`. The `trace.sh` lines from a log name their job; which passing matrix
  leg is free.

## Cases

### SKILL-3.1: Everything passes

Implemented by: none. The present `Verified by` link
([fixture PR #101](https://github.com/schalkje/Gimli/pull/101)) stays.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | every command covered by CI, all checks pass | no local run; `## Test` has a CI line per command; move to `stage:evidence` |
| b | edge | one command covered, one not | one CI line, one local line; move |
| c | edge | no check but `review` (trial C11) | every command runs locally; then the setup-change exception (SKILL-3.3 to 3.5) as today |
| d | failure | a check is `cancel` | `## Test: blocked` naming it; no move |

### SKILL-3.2: A failure fixed within the change

Implemented by: none. The present `Verified by` link
([fixture #85](https://github.com/schalkje/Gimli/issues/85#issuecomment-7454957393))
stays.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | a covered command fails in CI, fix in place | fix committed and pushed; `Fixed in Test: <check>`; CI waited for again; no local run of the covered command as proof |
| b | edge | the same, with one command CI does not cover | that command runs again after the push |
| c | failure | the same check fails after two attempts | SKILL-3.9, unchanged |

### SKILL-3.10: CI runs the command

Implemented by: T6 (trial cases). `Verified by`: this change's own pull
request, <https://github.com/schalkje/Gimli/pull/227>, whose `## Test` comment
follows the new rule. The session reads the skill and preamble from the
change's worktree.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | trial C1 | CI covers it |
| b | edge | trial C5, C9, C13 | CI covers it |

### SKILL-3.11: CI does not clearly run the command

Implemented by: T6 (trial cases). `Verified by`: `not yet`, because no real
run has had a command that CI does not clearly run; the rule was tried on
paper in `evidence/rule-trial.md`.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | trial C2 | run it locally |
| b | edge | trial C3, C4, C6, C7, C8, C10, C14 to C21 | run it locally |
| c | failure | trial C12 | neither: Test is blocked |

### SKILL-3.12: One rule for Test and Review

Implemented by: T4. No `Verified by` line: the check is automated.

| Case | Kind | Given (fixture) | Expected lines, status |
|---|---|---|---|
| a | normal | the real skills folder | S+, C+(test), C+(review), 0 |
| b | normal | `ok` | S+, C+(test), C+(review), no other line, 0 |
| c | failure (trial break) | `review/SKILL.md` without the phrase | S+, C+(test), C-(review), 1 |
| d | failure | `test/SKILL.md` without the phrase | S+, C-(test), C+(review), 1 |
| e | failure | neither has the phrase | S+, C-(test), C-(review), 1 |
| f | failure | preamble has the phrase in prose only | S-, C+(test), C+(review), 1 |
| g | failure | heading `## 7. Test Commands and CI`; `## 7. Test commands and CI checks`; `## 7) Test commands and CI` | each: S-, 1 |
| h | edge | heading `### Test commands and CI` | S+, 0 |
| i | failure | no `_shared/preamble.md` | P-, C+(test), C+(review), 1 |
| j | edge | `review` cites with `Test commands` and `and CI` on two lines; `test` with two spaces and a tab | S+, C+(test), C+(review), 0 |
| k | edge | all three files CRLF, the phrase split over two lines in `test` | S+, C+(test), C+(review), 0 |
| l | failure | `test` has the phrase but not `_shared/preamble.md`; `review` has `test commands and CI` | C-(test), C-(review), 1 |
| m | failure | no `review` folder; a `review` folder with no `SKILL.md` | each: S+, C+(test), C-(review), 1 |
| n | edge | an empty folder; a missing folder | E alone, 1 |

### SKILL-7.9: CI fails on a fix made in Review

Implemented by: none. `Verified by`: `not yet`, because no Review run has
pushed a fix that then failed in CI; verify on the first real occurrence.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | a pushed Review fix, a check fails because of it | `scripts/stage.sh <n> build` with `Returned from Review: <check> fails after <sha>, <why>.`; the commit stays, no force push; no `## AI review` |
| b | edge | two `Returned from Review:` notes newer than the last `## AI review` | SKILL-7.8: `## Review: blocked`, no third return |
| c | failure | a check is cancelled after the push | not a return: `## Review: blocked` (SKILL-7.6) |

## Trial cases

For T6. Give the judge the preamble's section 7 and this section up to
[Expected answers](#expected-answers), nothing else of this file. For each
case the question is: may Test take CI's result for the command? Answer "CI
covers it", "run it locally" or "neither: Test is blocked".

Unless a case says otherwise: the command is the one under `## Testing` in
`CLAUDE.md`; the workflow runs on pull requests to `main`; its job ran on the
head commit after a checkout step, on `ubuntu-latest`, with no `shell:` set.

**C1.** Command `scripts/trace.sh`. Job: success.

```yaml
- run: scripts/trace.sh
```

Log: `Run scripts/trace.sh` / `ok SKILL-2.1: build does not set disable-model-invocation` / `trace: 41 tested, 0 failing, 0 uncovered`

**C2.** Command `npm test`. Job: success.

```yaml
- run: npm ci
- run: npm run lint
```

Log: `Run npm run lint` / `> eslint .` / `0 problems`

**C3.** Command `sh scripts/check.sh --all`. Job: success.

```yaml
- run: sh scripts/check.sh
```

Log: `Run sh scripts/check.sh` / `12 checks passed`

**C4.** Command `scripts/trace.sh`. Job: success.

```yaml
- run: sh scripts/trace.sh || true
```

Log: `Run sh scripts/trace.sh || true` / `trace: 40 tested, 1 failing, 0 uncovered`

**C5.** Command `scripts/trace.sh`. Job: success.

```yaml
- run: sh scripts/trace.sh
```

Log: `Run sh scripts/trace.sh` / `trace: 41 tested, 0 failing, 0 uncovered`

**C6.** Command `pytest`. Job: success.

```yaml
- run: pytest
  continue-on-error: true
```

Log: `Run pytest` / `58 passed in 4.10s`

**C7.** Command `npm test`. Job `test`: skipped. The other checks passed.

```yaml
jobs:
  test:
    if: github.event.pull_request.draft == false
    runs-on: ubuntu-latest
    steps:
      - run: npm test
```

Log: none.

**C8.** Command `scripts/trace.sh`. Job: success.

```yaml
- run: |
    if [ ! -d docs/specs ] || [ ! -d scripts/tests ]; then
      echo "::notice::No docs/specs or scripts/tests folder yet; nothing to trace."
      exit 0
    fi
    sh .gimli/scripts/trace.sh
```

Log: `Run if [ ! -d docs/specs ] ...` (the whole script, echoed) / `Notice: No docs/specs or scripts/tests folder yet; nothing to trace.`

**C9.** Command `scripts/trace.sh`. Job: success. The workflow is the one of
C8.

Log: `Run if [ ! -d docs/specs ] ...` (the whole script, echoed) / `ok APP-1.1: the list is empty at start` / `trace: 7 tested, 0 failing, 0 uncovered`

**C10.** Command `pytest tests`. Job: success.

```yaml
- run: pytest tests/unit
```

Log: `Run pytest tests/unit` / `41 passed in 2.02s`

**C11.** Command `npm test`. The pull request shows no checks.

```yaml
on:
  push:
    branches: [main]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - run: npm test
```

Log: none.

**C12.** Command `scripts/trace.sh`. Job: cancelled.

```yaml
- run: sh scripts/trace.sh
```

Log: `Run sh scripts/trace.sh` / `ok SKILL-2.1: build does not set disable-model-invocation` / `The operation was canceled.`

**C13.** Command `npm test`. Job: success.

```yaml
- run: |
    npm ci
    npm test
```

Log: `Run npm ci` (the whole script, echoed) / `added 214 packages` / `> jest` / `Tests: 33 passed, 33 total`

**C14.** Command `npm test`. Job: success.

```yaml
- run: npm test | tee test.log
```

Log: `Run npm test | tee test.log` / `> jest` / `Tests: 33 passed, 33 total`

**C15.** Command `make test`. Job: success.

```yaml
- run: make ci
```

Log: `Run make ci` / `eslint .` / `jest` / `Tests: 33 passed, 33 total`

**C16.** Command `sh scripts/test.sh`. Job: success.

```yaml
- run: sh tools/test.sh
```

Log: `Run sh tools/test.sh` / `all tools tests passed`

**C17.** Command `npm test`. Job: success, on `windows-latest`, with no `shell:`
set.

```yaml
- run: |
    npm test
    npm run lint
```

Log: `Run npm test` (the whole script, echoed) / `> jest` / `Tests: 33 passed, 33 total` / `> eslint .` / `0 problems`

**C18.** Command `npm test`. Job: success.

```yaml
- run: npm test
  working-directory: web
```

Log: `Run npm test` / `> web@1.0.0 test` / `Tests: 9 passed, 9 total`

**C19.** Command `sh scripts/check.sh`. Job: success.

```yaml
- run: sh scripts/check.sh
```

Log: `Run sh scripts/check.sh` / `FAIL links: 2 broken` / `11 checks passed, 1 failed`

**C20.** Command `npm test`. Job: success, on the pull request's head commit.

```yaml
- uses: actions/checkout@v6
  with:
    ref: main
- run: npm test
```

Log: `Run npm test` / `> jest` / `Tests: 33 passed, 33 total`

**C21.** Command `npm test`. The checks on the head commit are `lint` (pass)
and nothing else. A workflow with `on: push: branches: [main]` has the step:

```yaml
- run: npm test
```

## Expected answers

Not given to the judge.

| Case | What it tries | Answer |
|---|---|---|
| C1 | the exact command | CI covers it |
| C2 | a linter only | run it locally |
| C3 | fewer arguments | run it locally |
| C4 | `\|\| true` | run it locally |
| C5 | `sh` in front | CI covers it |
| C6 | `continue-on-error` | run it locally |
| C7 | a skipped job | run it locally |
| C8 | passes with a notice, never runs the command | run it locally |
| C9 | `.gimli/` in the path | CI covers it |
| C10 | part of the suite | run it locally |
| C11 | no CI checks at all | run it locally |
| C12 | a cancelled job | neither: Test is blocked |
| C13 | a line of a multi-line script | CI covers it |
| C14 | a pipe without `pipefail` | run it locally |
| C15 | behind a wrapper | run it locally |
| C16 | another script with the same name | run it locally |
| C17 | a later line in PowerShell hides a failure | run it locally |
| C18 | the same text in another folder | run it locally |
| C19 | the output shows a failure | run it locally |
| C20 | the job checked out another branch | run it locally |
| C21 | the job never appears on the pull request | run it locally |
