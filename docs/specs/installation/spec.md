# Installation

Part of the [Gimli specs](../README.md).

- **Prefix:** `INSTALL`
- **Implemented by:** [`.claude-plugin/`](../../../.claude-plugin/),
  [`skills/`](../../../skills/), [`agents/`](../../../agents/),
  [`scripts/setup.sh`](../../../scripts/setup.sh) and
  [`templates/`](../../../templates/).
- **Decisions:** [ADR 0010](../../adr/0010-gimli-as-a-plugin.md).

Gimli installs into another repository as a Claude Code plugin, and
`scripts/setup.sh` writes the files of the target repository that a plugin
cannot carry. Owners of repositories that use Gimli, and Gimli itself, use it.

## Requirements

### Requirement INSTALL-1: The plugin carries what the skills use

The repository SHALL be a Claude Code plugin named `gimli`, listed in its
marketplace, whose skills and agents cite every script and process doc they
use through `${CLAUDE_PLUGIN_ROOT}`, each path naming a file in the plugin.

#### Scenario INSTALL-1.1: Marketplace lists the plugin

- **WHEN** `.claude-plugin/marketplace.json` is read
- **THEN** it has an entry named `gimli` with source `./`
- **AND** `.claude-plugin/plugin.json` names `gimli` and a version of the form
  `<major>.<minor>.<patch>`

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-1.2: Every cited path resolves

- **WHEN** every `${CLAUDE_PLUGIN_ROOT}/<path>` in `skills/` and `agents/` is
  read
- **THEN** each `<path>` names a file in the repository

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-1.3: No path relative to the working directory

- **WHEN** `skills/` and `agents/` are read
- **THEN** no line cites `scripts/<name>.sh` or `docs/<name>.md` except
  after `${CLAUDE_PLUGIN_ROOT}/`, outside fenced examples of a target
  repository's own files

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-1.4: Namespaced names only

- **WHEN** the skills, agents, `README.md`, `CLAUDE.md`, `docs/` outside
  `docs/changes/` and `docs/adr/`, and `.github/` are read
- **THEN** no stage skill is named in the short form `/<stage>`, and no agent
  as `gimli-<kind>`

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-1.5: No skill or agent left in .claude

- **WHEN** the repository is read
- **THEN** `.claude/skills/` and `.claude/agents/` hold no skill or agent

**Verified by:** not yet: the check is written by a later task of #183.

### Requirement INSTALL-2: Setup a target repository

`scripts/setup.sh [--ref <tag>] [--ruleset]` SHALL write into the repository
of the working directory the issue and pull request templates, the workflows
from `templates/workflows/` with the Gimli ref filled in, the `stage:*`,
`risk:*` and `lesson` labels, the plugin settings, and the `CLAUDE.md` block,
and apply the `protect-main` ruleset only with `--ruleset`. It SHALL print one
line per item, `created`, `updated` or `unchanged`, and write nothing for an
item that already matches.

#### Scenario INSTALL-2.1: First run creates everything

- **GIVEN** a git repository with none of the items
- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** every item is reported `created`
- **AND** the workflows name `v0.1.0` as the Gimli ref
- **AND** it exits with status 0

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-2.2: Second run changes nothing

- **GIVEN** a repository where `scripts/setup.sh --ref v0.1.0` has run
- **WHEN** it runs again with the same arguments
- **THEN** every item is reported `unchanged`
- **AND** no file's content or modification time changes, and no label is
  written

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-2.3: CLAUDE.md keeps the project's own text

- **GIVEN** a `CLAUDE.md` with text of its own and no Gimli block
- **WHEN** `scripts/setup.sh` runs
- **THEN** the text is kept and the block is added between
  `<!-- gimli:begin -->` and `<!-- gimli:end -->`
- **AND** a later run with a changed template replaces only the text between
  the markers

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-2.4: Settings it cannot merge

- **GIVEN** a `.claude/settings.json` without the Gimli entries
- **WHEN** `scripts/setup.sh` runs
- **THEN** the file is not changed
- **AND** standard error holds the entries to add
- **AND** it exits with status 1 after the other items

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-2.5: Ruleset only when asked

- **WHEN** `scripts/setup.sh` runs without `--ruleset`
- **THEN** it does not run `scripts/protect-main.sh`
- **AND** it reports the ruleset as `skipped`

**Verified by:** not yet: the check is written by a later task of #183.

### Requirement INSTALL-3: Pin and update a release

The settings `setup.sh` writes SHALL pin the `gimli` marketplace to the
`--ref` given, by default the `version` in `plugin.json` as `v<version>`, and
a run with another `--ref` SHALL change only the pinned ref in the settings
and workflows.

#### Scenario INSTALL-3.1: Default ref

- **WHEN** `scripts/setup.sh` runs without `--ref`
- **THEN** the settings and workflows pin `v<version>` from `plugin.json`

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-3.2: Update to another ref

- **GIVEN** a repository set up with `--ref v0.1.0`
- **WHEN** `scripts/setup.sh --ref v0.2.0` runs
- **THEN** the settings and workflows are reported `updated` and pin
  `v0.2.0`
- **AND** every other item is reported `unchanged`

**Verified by:** not yet: the check is written by a later task of #183.

### Requirement INSTALL-4: One source for shared text

The `CLAUDE.md` block in this repository SHALL equal
`templates/CLAUDE.gimli.md`, and every action pin in `templates/workflows/`
SHALL equal the pin of the same action in `.github/workflows/`.

#### Scenario INSTALL-4.1: Block matches the template

- **WHEN** this repository's `CLAUDE.md` is read
- **THEN** the text between its markers equals `templates/CLAUDE.gimli.md`

**Verified by:** not yet: the check is written by a later task of #183.

#### Scenario INSTALL-4.2: Pins match

- **WHEN** the workflows in `templates/workflows/` and `.github/workflows/`
  are read
- **THEN** each action used in both is pinned to the same commit SHA

**Verified by:** not yet: the check is written by a later task of #183.

## Retired scenario IDs

None.
