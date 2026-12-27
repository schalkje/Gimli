# 0015. Gimli loads itself with --plugin-dir

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-27
- **Issue:** #292

## Context

Point 4 of [ADR 0010](0010-gimli-as-a-plugin.md) has a session on Gimli itself
load the plugin from a local-path marketplace, with `claude --plugin-dir .` as
the fallback. One Claude Code account holds one marketplace named `gimli`,
whatever the scope. Since Gimli has releases, whoever works on Gimli often also
works on a repository that uses one, and that repository needs the name for
`schalkje/Gimli`. Following the recommendation then breaks its plugin.

## Decision

A session on Gimli itself starts with `claude --plugin-dir .` in the root of
the checkout. The local-path marketplace is the alternative, for a machine
where no repository uses a release of Gimli.

This supersedes the part of point 4 of ADR 0010 that chooses between the two.
The rest of the point holds: which checkout's scripts a session runs, and how a
change to a script is proven.

## Considered options

- **Keep the local marketplace as the way.** Rejected: it needs no flag, but it
  takes the marketplace name that a repository on a release needs.
- **A separate `CLAUDE_CONFIG_DIR` for Gimli.** Rejected as the default: it
  keeps the two apart, but also splits the settings, memory and login.
- **Give the local marketplace another name.** Rejected: the name is in
  `.claude-plugin/marketplace.json`, which releases share, so every target
  repository would have to change.
- **`claude --plugin-dir .`.** Chosen: it installs nothing, leaves the
  marketplaces alone, and loads the checkout it names.

## Consequences

- Gimli and a repository on a release can be worked on side by side with one
  account.
- The flag is needed for every session. Without it, and without an installed
  plugin, a session has no `/gimli:<stage>` skills.
- A session can load the plugin of a change's worktree by starting there.
- Affected: [`installing.md`](../installing.md) and `CLAUDE.md`.
