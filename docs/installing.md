# Installing Gimli in another repository

Part of the [Gimli documentation](../README.md#documentation).

Gimli is a Claude Code plugin named `gimli`, served by the marketplace `gimli`
in this repository ([ADR 0010](adr/0010-gimli-as-a-plugin.md)). The plugin
carries the stage skills (`/gimli:refine` to `/gimli:merge`), the task agents
and the scripts. A repository that uses Gimli pins a release of it, so
everyone on the team runs the same version.

You need [Claude Code](https://claude.com/claude-code), the
[GitHub CLI](https://cli.github.com/) (`gh`) signed in to the repository, and a
POSIX shell (Git Bash on Windows).

## Install

In the repository that should use Gimli, with `<tag>` a release such as
`v0.1.0` (see [releasing](releasing.md)):

```sh
claude plugin marketplace add schalkje/Gimli#<tag> --scope project
claude plugin install gimli@gimli --scope project
```

Then, in Claude Code, run `/gimli:setup`. It runs
[`scripts/setup.sh`](../scripts/README.md), which writes the issue and pull
request templates, the workflows, the labels, `.claude/settings.json` and the
Gimli block of `CLAUDE.md`. Commit the result. What it writes, and what it
refuses, is in [`skills/setup/SKILL.md`](../skills/setup/SKILL.md) and the
header of [`scripts/setup.sh`](../scripts/setup.sh).

- Running it twice changes nothing: each item prints `created`, `updated`,
  `unchanged`, `skipped` or `failed`.
- The `protect-main` ruleset is applied only with `--ruleset`. It needs admin
  rights and the owner's say; see
  [`docs/repository-settings.md`](repository-settings.md).
- It refuses Gimli's own repository.

## Everyone else on the team

`.claude/settings.json` names the marketplace and enables the plugin, but
enabling does not download it. Each person, once per clone, runs:

```sh
claude plugin install gimli@gimli --scope project
```

## Pin, update and see what changed

The pin is the `ref` in `.claude/settings.json` and in the CI workflow. To move
to a newer release:

```sh
scripts/setup.sh --ref <new-tag>
claude plugin marketplace update gimli
claude plugin update gimli@gimli
```

`setup.sh` is in the installed plugin; `/gimli:setup` runs it for you. To see
what changed between two releases, read the release notes of the tags on
[GitHub](https://github.com/schalkje/Gimli/releases), or run
`git log <old-tag>..<new-tag>` in a clone of Gimli.

## What the target workflows do

The CI workflow checks out Gimli at the pinned ref and runs its `trace.sh` on
your `docs/specs` and `scripts/tests`; it passes with a notice while you have
none. The review workflow installs `code-review@gimli` from Gimli's
marketplace, which is not pinned to the ref. What the workflows pin and load is
in [`docs/workflow-dependencies.md`](workflow-dependencies.md).

## Gimli itself

Gimli's repository uses its own plugin in place, from a local marketplace, so
that edits take effect at the next session:

```sh
claude plugin marketplace add <path of the main checkout> --scope local
claude plugin install gimli@gimli --scope local
```

For one session without installing, run `claude --plugin-dir .`. In Git Bash, a
headless run such as `claude -p "/gimli:plan <n>"` needs `MSYS_NO_PATHCONV=1`.
