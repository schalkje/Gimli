# Design: let a project choose which systems its CI runs on

Part of the [change folders](../README.md).

- **Issue:** #339, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #339, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [installation](specs/installation/delta.md).

## Approach

`setup.sh` gets the option `--ci-systems <list>`: a comma-separated list of `linux`,
`macos` and `windows`. Setup writes the chosen systems into the `os:` line of the
`ci.yml` it makes. Without the option it reads the choice back from that line in the
repository's own `ci.yml`, so a later run, also for another release, keeps it.

## Decisions

1. **The choice lives in `ci.yml`,** not in a new settings file: one place, visible
   in the diff, and no way for two places to disagree.
2. **Reading back is strict.** Setup takes the line back only when it is
   `os: [<labels>]` with one or more of `ubuntu-latest`, `macos-latest` and
   `windows-latest`, each once. No file, a file without setup's
   own header (the project's own workflow, which setup replaces as before), or no `os:`
   line at all: the three systems.
   An `os:` line with anything else: `ci.yml` is reported `failed`, is not written,
   and the message names `--ci-systems`. Setup never widens a choice in silence.
3. **Fixed order.** The labels are written as linux, macos, windows, whatever the
   order given, so the same choice always gives the same file.
4. **A wrong option** (unknown, empty or repeated name) stops with status 2 before
   anything is written, and names the valid ones.
5. **Without a choice nothing changes:** the file is byte for byte what it is now.
6. **Required checks.** Setup does not touch a ruleset. The guide says that a
   required check named after a dropped system must be removed there too, or pull
   requests wait for it for ever. `protect-main` requires no check.

## Where it lands

- `scripts/setup.sh`: the option, the reading back and the `os:` line.
- `scripts/tests/setup_test.sh`: the cases.
- `templates/workflows/ci.yml`: its header comment, which says all three systems.
- `docs/specs/installation/spec.md`: INSTALL-2 and its new scenarios.
- `docs/installing.md`, `scripts/README.md`, `skills/setup/SKILL.md`: the option.

## Risks

- **A project loses a system it needs.** Only an explicit option narrows the list,
  and the diff shows it.
- **A hand-edited `ci.yml`.** Another edit to the file is overwritten as now; only the
  systems are kept.
