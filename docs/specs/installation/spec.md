# Installation

Part of the [Gimli specs](../README.md).

- **Prefix:** `INSTALL`
- **Implemented by:** [`.claude-plugin/`](../../../.claude-plugin/),
  [`skills/`](../../../skills/), [`agents/`](../../../agents/),
  [`scripts/setup.sh`](../../../scripts/setup.sh) and
  [`templates/`](../../../templates/).
- **Decisions:** [Gimli's ADR 0010](../../adr/0010-gimli-as-a-plugin.md).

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

#### Scenario INSTALL-1.2: Every cited path resolves

- **WHEN** every `${CLAUDE_PLUGIN_ROOT}/<path>` in `skills/` and `agents/` is
  read
- **THEN** each `<path>` names a file in the repository

#### Scenario INSTALL-1.3: No path relative to the working directory

- **WHEN** `skills/` and `agents/` are read
- **THEN** no line cites `scripts/<name>.sh` or `docs/<name>.md` except
  after `${CLAUDE_PLUGIN_ROOT}/`, outside fenced examples of a target
  repository's own files

#### Scenario INSTALL-1.4: Namespaced names only

- **WHEN** the skills, agents, `README.md`, `CLAUDE.md`, `docs/` outside
  `docs/changes/` and `docs/adr/`, and `.github/` are read
- **THEN** no stage skill is named in the short form `/<stage>`, and no agent
  as `gimli-<kind>`

#### Scenario INSTALL-1.5: No skill or agent left in .claude

- **WHEN** the repository is read
- **THEN** `.claude/skills/` and `.claude/agents/` hold no skill or agent

### Requirement INSTALL-2: Setup a target repository

`scripts/setup.sh [--ref <tag>] [--ci-systems <list>] [--ruleset]` SHALL write
into the repository of the working directory the issue and pull request
templates, the workflows from `templates/workflows/` with the Gimli ref and
the project's CI systems filled in, the `stage:*`, `risk:*` and `lesson`
labels, the plugin settings, the `CLAUDE.md` block in the file's own line
ending, and the `.claude/worktrees/` entry of `.gitignore`, and apply the
`protect-main` ruleset only with `--ruleset`. It SHALL print one line per
item, `created`, `updated` or `unchanged`, and write nothing for an item that
already matches.

#### Scenario INSTALL-2.1: First run creates everything

- **GIVEN** a git repository with none of the items
- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** every item is reported `created`
- **AND** the workflows name `v0.1.0` as the Gimli ref
- **AND** it exits with status 0

#### Scenario INSTALL-2.2: Second run changes nothing

- **GIVEN** a repository where `scripts/setup.sh --ref v0.1.0` has run
- **WHEN** it runs again with the same arguments
- **THEN** every item is reported `unchanged`
- **AND** no file's content or modification time changes, and no label is
  written

#### Scenario INSTALL-2.3: CLAUDE.md keeps the project's own text

- **GIVEN** a `CLAUDE.md` with text of its own and no Gimli block
- **WHEN** `scripts/setup.sh` runs
- **THEN** the text is kept and the block is added between
  `<!-- gimli:begin -->` and `<!-- gimli:end -->`
- **AND** a later run with a changed template replaces only the text between
  the markers

#### Scenario INSTALL-2.4: Settings it cannot merge

- **GIVEN** a `.claude/settings.json` without the Gimli entries
- **WHEN** `scripts/setup.sh` runs
- **THEN** the file is not changed
- **AND** standard error holds the entries to add
- **AND** it exits with status 1 after the other items

#### Scenario INSTALL-2.5: Ruleset only when asked

- **WHEN** `scripts/setup.sh` runs without `--ruleset`
- **THEN** it does not run `scripts/protect-main.sh`
- **AND** it reports the ruleset as `skipped`

#### Scenario INSTALL-2.6: Build's worktrees are ignored

- **GIVEN** a repository with no `.gitignore`, one with its own lines but
  without the entry, and one that already holds `.claude/worktrees/`
- **WHEN** `scripts/setup.sh` runs in each
- **THEN** `.gitignore` is reported `created`, `updated` and `unchanged`
  respectively
- **AND** after the run each `.gitignore` holds the line `.claude/worktrees/`
  exactly once, with every line it had before kept byte for byte
- **AND** a second run reports `.gitignore: unchanged`
- **AND** a line that, with CR removed, is `/.claude/worktrees/`,
  `.claude/worktrees` or `/.claude/worktrees` also counts as the entry: such
  a `.gitignore` is reported `unchanged` and nothing is added

#### Scenario INSTALL-2.7: CLAUDE.md keeps its line ending

- **GIVEN** a `CLAUDE.md` whose lines end in CRLF, with or without a Gimli
  block, or with a block that v0.1.0 wrote with LF
- **WHEN** `scripts/setup.sh` runs
- **THEN** every line of `CLAUDE.md` ends in CRLF
- **AND** a second run reports `CLAUDE.md: unchanged`

#### Scenario INSTALL-2.8: Templates name only what the target has

- **GIVEN** a git repository without `docs/` and `scripts/`
- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** the issue and pull request templates it writes name no path under
  `docs/` or `scripts/` except in a link to Gimli's repository at `v0.1.0`

#### Scenario INSTALL-2.9: A project chooses the systems of its CI

- **WHEN** `scripts/setup.sh --ci-systems windows` runs
- **THEN** the `ci.yml` it writes runs its job on `windows-latest` only
- **AND** with several systems it lists them in the order linux, macos, windows,
  whatever the order given

#### Scenario INSTALL-2.10: Setup keeps the systems

- **GIVEN** a repository with a `ci.yml` that setup wrote, with `--ci-systems` or
  with the default of that time
- **WHEN** setup runs again without that option, with the same or another `--ref`
- **THEN** `ci.yml` keeps its systems

#### Scenario INSTALL-2.11: No choice gives Linux and Windows

- **GIVEN** a repository without a `ci.yml`, or with one that setup did not write or
  that has no `os:` line
- **WHEN** setup runs without `--ci-systems`
- **THEN** `ci.yml` runs on Linux and Windows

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

### Requirement INSTALL-3: Pin and update a release

The settings `setup.sh` writes SHALL pin the `gimli` marketplace to the
`--ref` given, by default the `version` in `plugin.json` as `v<version>`, and
a run with another `--ref` SHALL change only the pinned ref in the settings,
the workflows and the links to Gimli in the issue and pull request templates,
also in settings it did not write that hold the Gimli entries with one `"ref"` key. The review plugin
SHALL come from Gimli at the same ref.

#### Scenario INSTALL-3.1: Default ref

- **WHEN** `scripts/setup.sh` runs without `--ref`
- **THEN** the settings and workflows pin `v<version>` from `plugin.json`

#### Scenario INSTALL-3.2: Update to another ref

- **GIVEN** a repository set up with `--ref v0.1.0`
- **WHEN** `scripts/setup.sh --ref v0.2.0` runs
- **THEN** the settings, and the workflows and the issue and pull request
  templates that name the ref, are
  reported `updated` and pin `v0.2.0`
- **AND** every other item is reported `unchanged`

#### Scenario INSTALL-3.3: Move the ref in settings setup did not write

- **GIVEN** a `.claude/settings.json` that holds the Gimli entries at
  `v0.1.0`, with one `"ref"` key, written by its owner or by
  `claude plugin marketplace add`
- **WHEN** `scripts/setup.sh --ref v0.2.0` runs
- **THEN** the settings are reported `updated` and their `"ref"` is
  `v0.2.0`
- **AND** every other byte of the file is kept

#### Scenario INSTALL-3.4: The review plugin follows the ref

- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** the review workflow checks out `schalkje/Gimli` at `v0.1.0` into
  `.gimli`, after the checkout of the repository itself and a step that removes what
  that repository has at `.gimli`
- **AND** each workflow names a release `v<n>.<n>.<n>` as `refs/tags/v<n>.<n>.<n>`,
  so a branch of that name is not taken for it
- **AND** its `plugin_marketplaces` is that folder and nothing else

### Requirement INSTALL-4: One source for shared text

The `CLAUDE.md` block in this repository SHALL equal
`templates/CLAUDE.gimli.md`, and every action pin in `templates/workflows/`
SHALL equal the pin of the same action in `.github/workflows/`.

#### Scenario INSTALL-4.1: Block matches the template

- **WHEN** this repository's `CLAUDE.md` is read
- **THEN** the text between its markers equals `templates/CLAUDE.gimli.md`

#### Scenario INSTALL-4.2: Pins match

- **WHEN** the workflows in `templates/workflows/` and `.github/workflows/`
  are read
- **THEN** each action used in both is pinned to the same commit SHA

## Retired scenario IDs

None.
