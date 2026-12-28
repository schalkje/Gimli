# Delta: installation

Part of the [change folder for #339](../../design.md). Changes the
[installation spec](../../../../specs/installation/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario INSTALL-2.9: A project chooses the systems of its CI

- **WHEN** `scripts/setup.sh --ci-systems windows` runs
- **THEN** the `ci.yml` it writes runs its job on `windows-latest` only
- **AND** with several systems it lists them in the order linux, macos, windows,
  whatever the order given

#### Scenario INSTALL-2.10: Setup keeps the chosen systems

- **GIVEN** a repository where setup ran with `--ci-systems`
- **WHEN** setup runs again without that option, with the same or another `--ref`
- **THEN** `ci.yml` keeps the chosen systems

#### Scenario INSTALL-2.11: No choice gives the three systems

- **GIVEN** a repository without a `ci.yml`, or with one that setup did not write or
  that has no `os:` line
- **WHEN** setup runs without `--ci-systems`
- **THEN** `ci.yml` runs on Linux, macOS and Windows

#### Scenario INSTALL-2.12: A system that is not supported

- **WHEN** `--ci-systems` has an unknown, empty or repeated name
- **THEN** setup exits with status 2, writes nothing and names the valid systems

#### Scenario INSTALL-2.13: Systems setup cannot read back

- **GIVEN** a `ci.yml` that setup wrote, whose `os:` line is not a list of supported
  systems, or that has more than one
- **WHEN** setup runs without `--ci-systems`
- **THEN** it reports `ci.yml` as `failed`, leaves the file as it is and names the
  option
- **AND** it handles every other item

## MODIFIED

### Requirement INSTALL-2: Setup a target repository

The signature becomes
`scripts/setup.sh [--ref <tag>] [--ci-systems <list>] [--ruleset]`, and the workflows
are written with the Gimli ref and the project's CI systems filled in.

## REMOVED

None.

## Retired by this change

None.
