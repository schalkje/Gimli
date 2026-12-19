# Delta: installation

Part of the [change folder for #185](../../design.md). Changes the
[installation spec](../../../../specs/installation/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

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

## MODIFIED

### Requirement INSTALL-2: Setup a target repository

`scripts/setup.sh [--ref <tag>] [--ruleset]` SHALL write into the repository
of the working directory the issue and pull request templates, the workflows
from `templates/workflows/` with the Gimli ref filled in, the `stage:*`,
`risk:*` and `lesson` labels, the plugin settings, the `CLAUDE.md` block in
the file's own line ending, and the `.claude/worktrees/` entry of
`.gitignore`, and apply the `protect-main` ruleset only with `--ruleset`. It
SHALL print one line per item, `created`, `updated` or `unchanged`, and write
nothing for an item that already matches.

## REMOVED

None.

## Retired by this change

None.
