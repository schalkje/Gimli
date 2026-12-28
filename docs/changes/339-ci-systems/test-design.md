# Test design: let a project choose which systems its CI runs on

Part of the [change folder for #339](design.md).

The cases of `scripts/tests/setup_test.sh` for the scenarios of the
[installation delta](specs/installation/delta.md). T2 writes the code and the
tests from this file.

## Shared fixtures and conventions

### The option

- Usage line, in the header of `setup.sh`:
  `setup.sh [--ref <tag>] [--ci-systems <list>] [--ruleset]`. The checks of
  INSTALL-2.1 g and h that hold the old line take this one.
- `linux` is `ubuntu-latest`, `macos` is `macos-latest`, `windows` is
  `windows-latest`. The written line is 8 spaces, `os: [`, the labels in that
  order joined by `, `, then `]`. Nothing else differs from the rendered
  template.
- A missing value, the option twice, or `--ci-systems=<list>` is a usage error,
  as for `--ref`: the usage text on standard error, status 2.
- Every name between commas is exactly `linux`, `macos` or `windows`, each at
  most once. No spaces, no other letter case, no labels, no empty name (so
  `linux,` is refused; splitting with `IFS` would drop that last empty name).
  Otherwise status 2 and this one line, `<value>` as given:
  `setup.sh: invalid CI systems '<value>'; give one or more of linux, macos and windows, separated by commas, each once`
- Status 2 comes before any write and any `gh` call, with nothing on standard
  output.

### Reading back

Only without the option, and only from `.github/workflows/ci.yml` under the top
level, with carriage returns removed. With the option the old file is not read
back: whatever its `os:` line holds, it is replaced.

- **Which lines count.** Take the line without spaces, tabs, `"` and `'`. It
  counts if it does not start with `#`, and starts with `os:` or `-os:`, or
  holds `{os:` or `,os:`. So `runs-on:`, `matrix.os` and comments do not count;
  a list item, a quoted key and a flow mapping do.
- **Not written by setup:** a file without a line that starts with
  `# Written by Gimli's setup (/gimli:setup)`, which every release writes, is
  the project's own. Its `os:` line is no choice: the three systems, as today.
- **No counting line** (also: no file, an empty file): the three systems.
- **Readable:** exactly one line counts and, without spaces and tabs and
  without everything from the first `#`, it is `os:[<labels>]`: one or more of
  the three labels, separated by commas, each once, in any order. Spacing and a
  trailing comment are therefore accepted, and not kept.
- **Anything else is unreadable:** two counting lines (even if equal), a block
  list, `[]`, a trailing comma, quotes, another label, an expression. The item
  is `failed`, the file is not written, the other items run, the status is 1,
  and standard error has this line:
  `setup.sh: .github/workflows/ci.yml: cannot read the CI systems back from its os: line; run setup again with --ref <ref> --ci-systems <list> (linux, macos, windows)`
  (`<list>` is literal, `<ref>` is the ref of this run, so that following the
  message does not move the project to another release).
- A `ci.yml` that is a file but cannot be read is `failed` too, never taken as
  having no `os:` line: `setup.sh: .github/workflows/ci.yml: cannot read <path>`.
  No case: permissions cannot be set portably.

### Output, statuses and helpers

- No new line on standard output. `ci.yml` is `created`, `updated`, `unchanged`
  or `failed` as `put` and the rule above say. A file that differs only in
  carriage returns is `unchanged` and keeps them; a written one is LF.
- Without the option and without a choice in the file, `ci.yml` is byte for byte
  the rendered template, as today, and `unchanged` on a second run.
- New helpers: `ci_want <ref> <labels>` renders the template with its list
  replaced; `ci_is <ref> <labels>` compares `ci.yml` with that, byte for byte;
  `os_line <text>` puts `<text>` (`printf %b`) in place of the written `os:`
  line. Existing ones: `newrepo`, `first_run`, `run_setup`, `exp`, `tocrlf`,
  `snap`, `snap_eq`, `changed_eq`, `mark`, `newer_eq`, `nothing_written`,
  `log_empty`.
- The test does not depend on the order of the checks when both `--ref` and the
  list are invalid, on how variants share repositories or groups, or on how
  `files_ok` is made to leave `ci.yml` out.

Trial break: 2.9 f.

## Cases

CI is `.github/workflows/ci.yml`; `U`, `M`, `W` are the three labels and `UMW`
is `ubuntu-latest, macos-latest, windows-latest`. "Ref" is `--ref v0.1.0`
unless named. Unless said otherwise a run ends in status 0 with standard error
empty.

### INSTALL-2.9: A project chooses the systems of its CI

Implemented by: T2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | new repository; `--ci-systems windows` | `exp created`; `ci_is v0.1.0 'W'`, so the line is `        os: [windows-latest]`; the other files as in a first run |
| b | edge: order | new repository each: `windows,linux`; `macos` with the option before `--ref` | `os: [ubuntu-latest, windows-latest]`; `os: [macos-latest]` |
| c | edge: all | new repository; `windows,macos,linux` | CI equals the rendered template: `os: [ubuntu-latest, macos-latest, windows-latest]` |
| d | normal: change | set up with `windows`; then `macos,linux` | `exp unchanged`, CI `updated`; `os: [ubuntu-latest, macos-latest]`; only CI changed |
| e | edge: repeat | set up with `windows`; the same command again | `exp unchanged`; snapshots equal; nothing newer than the mark |
| f | trial break | the repository of a | `ci_is v0.1.0 'UMW'` fails; `ci_is v0.1.0 'W'` holds |

### INSTALL-2.10: Setup keeps the chosen systems

Implemented by: T2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | set up with `windows`; again without the option | `exp unchanged`; snapshots equal; nothing newer than the mark |
| b | normal: other ref | the same; `--ref v0.2.0` | CI `updated`, the other items as `exp_update`; `ci_is v0.2.0 'W'` |
| c | edge: CRLF | set up with `macos,windows`; `tocrlf` CI; again, then `--ref v0.2.0` | first: CI `unchanged`, its bytes kept, CR included. Second: CI `updated`; `ci_is v0.2.0 'M, W'` (so no CR) |
| d | edge: by hand | set up with `windows`; `os_line '          os:  [ windows-latest ,ubuntu-latest ]   # ours'`; again | CI `updated`, the rest `unchanged`; `ci_is v0.1.0 'U, W'` |

### INSTALL-2.11: No choice gives the three systems

Implemented by: T2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | new repository; no option; run twice | first `exp created`, `ci_is v0.1.0 'UMW'`; second `exp unchanged` |
| b | edge: no line | CI holds `name: CI`, `on: push`, `jobs:`, a job with `runs-on: windows-latest` and `steps:`; no `os:` | `exp created`, CI `updated`; `ci_is v0.1.0 'UMW'` |
| c | edge: comment, empty | a set up repository: `os_line '        # os: [windows-latest]'`; another: CI empty | each: CI `updated`; `ci_is v0.1.0 'UMW'` |
| d | edge: not setup's | CI without setup's header, holding `os: [ubuntu-latest]`; another with `os: [self-hosted]` | `exp created`, CI `updated`; `ci_is v0.1.0 'UMW'` |

### INSTALL-2.12: A system that is not supported

Implemented by: T2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure: names | new repository each; value `solaris`, `''`, `,`, `linux,`, `,linux`, `linux,,windows`, `windows,windows`, `linux,solaris`, `Windows`, `ubuntu-latest`, `linux, windows` (one argument), `--ruleset` | status 2; standard output empty; standard error is the invalid line with the value; `nothing_written`; `log_empty` |
| b | failure: usage | new repository each; `--ci-systems`; `--ci-systems linux --ci-systems windows`; `--ci-systems=linux` | status 2; standard output empty; standard error holds the usage line; `nothing_written`; `log_empty` |
| c | failure: set up | set up with `windows`; `--ci-systems linux,solaris` | status 2; snapshots equal; `log_empty` |

### INSTALL-2.13: Systems setup cannot read back

Implemented by: T2.

Each variant of a is `os_line` on a repository set up with `windows`; a `\n`
starts a new line, indented as YAML needs.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | `os: [self-hosted]`; `os: [windows-latest, ubuntu-24.04]`; `os: []`; `os: [windows-latest,]`; `os: [windows-latest, windows-latest]`; `os: ['windows-latest']`; `os: windows-latest`; `os: ${{ fromJSON(vars.OS) }}`; `os:\n- windows-latest`; `os: [ubuntu-latest,\nwindows-latest]`; `"os": [windows-latest]`; `matrix: { os: [windows-latest] }`; `os: [windows-latest]\nos: [windows-latest]`; `os: [ubuntu-latest, windows-latest]\nexclude:\n- os: windows-latest` | status 1; `exp unchanged`, CI `failed`; standard error is the one unreadable line; CI byte for byte and not newer than the mark |
| b | edge: others | new repository but for a CI holding setup's header line and `os: [self-hosted]` | status 1; `exp created`, CI `failed`; the line; CI byte for byte |
| c | edge: CRLF | set up; `os_line '        os: [self-hosted]'`; `tocrlf` CI | as a, the CR bytes kept |
| d | edge: other ref | set up; the line of c; `--ref v0.2.0` | status 1; CI `failed` and byte for byte, still at `v0.1.0`; the other items as `exp_update` |
| e | normal: the way out | set up; the line of c; `--ci-systems linux` | status 0; standard error empty; CI `updated`; `ci_is v0.1.0 'U'` |
