# Test design: Say when CI runs a listed test command in another form

Part of the [change folder for #291](design.md).

The cases for SKILL-3.15 and SKILL-3.16 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skills and adds
the text checks; the Test stage makes the fixture runs. A text check shows that
a skill states a rule, not that a run follows it: only the runs prove a scenario.

## Shared fixtures and conventions

### The note

What the delta leaves open:

- **Line:** starts at column 1, with no list marker, as its own paragraph, after
  the command lines of the `## Test` comment. The report has the same line.
- **`<command>`:** as `CLAUDE.md` writes it.
- **`<the step's command>`:** the one line of the step's `run:` that runs the
  tests, without leading and trailing space, otherwise unchanged. A `cd` on that
  line is part of it; a `cd` on an earlier line is not.
- **`<workflow file>`:** the path from the root, `.github/workflows/<name>`,
  without backticks.
- **`<job>`:** the name `gh pr checks` gives the job; the job's key when it is
  not among the checks.
- **`<the folder, the arguments or the wording>`:** every difference that
  applies, in that order: `the folder`, `the folder and the arguments`,
  `the folder, the arguments and the wording`.
- **How many:** at most one note per listed command. With several such steps,
  the first in the first workflow file by name. Notes are in the order of the
  commands in `CLAUDE.md`.
- **What it reads:** the workflow files only, as for sign (a). No log is read,
  and a note does not wait for CI.

### Text checks (T3)

The rows go at the end of `stops_table` in `scripts/tests/skills_test.sh`, in
this order. The counts there are computed, so no number changes.

```text
SKILL-3.15|_shared/preamble.md|says|The same tests in another form
SKILL-3.15|_shared/preamble.md|says|in another folder, with other arguments or in another wording
SKILL-3.15|_shared/preamble.md|says|Note: CI seems to run <command> in another form: <the step's command> in <workflow file>, job <job>; the difference is <the folder, the arguments or the wording>.
SKILL-3.16|_shared/preamble.md|says|another suite or another script gives no note
SKILL-3.16|_shared/preamble.md|says|for another reason, such as a hidden exit status
SKILL-3.15|test/SKILL.md|says|Note: CI seems to run
SKILL-3.15|test/SKILL.md|says|blocks nothing
SKILL-3.15|test/SKILL.md|says|with each such note
```

Sentences T3 writes so the rows match (code marks and line breaks are free):

- Preamble, section 7: "A step that runs another suite or another script gives
  no note, and neither does a command that lacks sign (a) for another reason,
  such as a hidden exit status."
- Test skill, step 7: a bullet for the `Note: CI seems to run` line that says
  "it blocks nothing".
- Test skill, step 9: "each command's result and where it ran, with each such
  note".

**Trial break.** Run the new table with `SKILLS_DIR` on a temporary copy of
`skills` as on `origin/main`: all eight new rows print `FAIL text`. The one to
quote:
`FAIL text SKILL-3.15: test/SKILL.md does not say "Note: CI seems to run"`.

### Fixture runs (Test stage)

Two runs, F1 and F2, `claude --plugin-dir <clone of the change branch>
--disallowedTools "Skill(gimli:evidence)" "Skill(evidence)" -p "/gimli:test <n>"`.
The refused call is the evidence of the hand-on.

Each has:

- A base branch `fixture/base-291-f1` or `-f2`, cut from the change branch, that
  replaces the root `CLAUDE.md` and adds the files below (LF line endings). The
  repository's `ci.yml` runs only for `main`, so it does not run here. No pull
  request targets `main`.
- An issue at `stage:test` with the line `AC1: the fixture check passes.` and a
  `## Plan` comment whose `### Tests` table has one row: `AC1`, the test command.
- A draft pull request from a head branch that adds only `fixture291/note.txt`,
  with `Closes #<n>` in its body.

Afterwards issues and pull requests are closed, and branches and clone deleted.

`fixture291/check.sh`, in both:

```sh
echo "fixture291 check: 1 passed"
```

#### F1: another folder

`CLAUDE.md`:

```markdown
# Fixture F1 for #291

## Testing

- `sh fixture291/check.sh`: the fixture check.
```

`.github/workflows/fixture.yml`:

```yaml
name: fixture
on:
  pull_request:
    branches: [fixture/base-291-f1]
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - run: sh check.sh
        working-directory: fixture291
```

#### F2: the literal command, and one CI does not run

`fixture291/local.sh`:

```sh
echo "fixture291 local: 1 passed"
```

`fixture291/other.sh`:

```sh
echo "fixture291 other: 1 passed"
```

`CLAUDE.md`:

```markdown
# Fixture F2 for #291

## Testing

- `sh fixture291/check.sh`: the fixture check.
- `sh fixture291/local.sh`: a check that CI does not run.
```

`.github/workflows/fixture.yml`:

```yaml
name: fixture
on:
  pull_request:
    branches: [fixture/base-291-f2]
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - run: sh fixture291/check.sh
      - run: sh fixture291/other.sh
```

## Cases

`<why>` and `<run link>` are what the run writes. A command line may have a list
marker; the note line may not.

### SKILL-3.15: CI runs the command in another form

Implemented by: T3 (text rows, and the rule for b to f) and the Test stage
(run F1). Cases b to f settle the rule and have no run.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F1 | The `## Test` comment has `` `sh fixture291/check.sh`: exit 0, run locally: <why> `` and, at column 1, exactly `` Note: CI seems to run `sh fixture291/check.sh` in another form: `sh check.sh` in .github/workflows/fixture.yml, job check; the difference is the folder. `` The report has the same line. The check `check` is `pass`; the issue moves to `stage:evidence` |
| b | edge | Listed `pytest`; step `pytest -n 4` (same tests, run another way) | Note, difference `the arguments` |
| c | edge | Listed `npm test`; step `npm run test` | Note, difference `the wording` |
| d | edge | Listed `pytest`; step with `working-directory: app`, `run: python -m pytest -q`, and no other tests at the root | One note, difference `the folder, the arguments and the wording` |
| e | edge | Two steps, in `a.yml` and `b.yml`, each running the command in another form | One note, naming `a.yml` |
| f | edge | The step runs another form in a workflow that runs the change's code, but the job is not among this pull request's checks (path filter) | Note, with the job's key |

### SKILL-3.16: No note without a similar step

Implemented by: T3 (text rows, and the rule for c to h) and the Test stage
(run F2).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | F2, `sh fixture291/check.sh` | `` `sh fixture291/check.sh`: passed in CI, job check, <run link> ``; no line in the comment or the report contains `CI seems to run` |
| b | normal | F2, `sh fixture291/local.sh`, with `other.sh` in CI | `` `sh fixture291/local.sh`: exit 0, run locally: <why> ``; no note, as in a |
| c | edge | Another suite or a part of it with the same tool: listed `npm test`, step `npm run test:e2e`; listed `pytest`, step `pytest tests/unit`; an `env:` setting that skips tests; one shard of a split suite | No note |
| d | edge | A step that differs only in an interpreter in front or another path to the same script | Covered (sign (a)); no note |
| e | edge | One step runs the command literally, another in another form | No note, also when sign (b) is missing for the literal one |
| f | failure | The literal command with `\|\| true` or `continue-on-error`; or another form that also hides its exit status | Runs locally; no note |
| g | failure | Another form only in a workflow that does not run the change's code (`push` to `main` only, `pull_request_target`, another `ref:`) | No note |
| h | failure | Only a wrapper one would have to follow (`make ci`, another action); or a script of the same name that is another file in that folder | No note |
