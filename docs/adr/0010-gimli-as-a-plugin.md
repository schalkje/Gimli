# 0010. Gimli as a Claude Code plugin

Part of the [architecture decision records](README.md).

- **Status:** Accepted; point 4 superseded by [0015](0015-gimli-loads-itself-with-plugin-dir.md) for how Gimli loads itself
- **Date:** 2026-12-19
- **Issue:** #183, from the roadmap in #46

## Context

Gimli's skills and agents live in `.claude/skills/` and `.claude/agents/` of
this repository, so only this repository can use them. Item 8 of the roadmap in
#46 is that another repository, such as Shifu, can use Gimli's lifecycle without
copying files that then drift.

A Claude Code plugin packages skills and agents, and a marketplace distributes
it. A plugin cannot read files outside its own folder, and Claude Code
substitutes `${CLAUDE_PLUGIN_ROOT}` in skill and agent text, not in Bash. The
mechanics were checked on 2026-12-19 with Claude Code 2.1.353; the result is in
[`mechanics.md`](../changes/183-gimli-plugin/mechanics.md). The root plugin
validates, skills and agents load as `gimli:<name>`, the variable is
substituted in skill and agent bodies, one plugin skill starts another through
the Skill tool, and a local-path marketplace loads in place.

The design is in the [change folder](../changes/183-gimli-plugin/design.md).

## Decision

1. **The repository root is the plugin.** `.claude-plugin/plugin.json` sits
   beside the existing `marketplace.json`, which gains a `gimli` entry with
   source `./`. Stage skills move from `.claude/skills/` to `skills/`, and
   agents from `.claude/agents/gimli-<kind>.md` to `agents/<kind>.md`.
   `scripts/` and `docs/` stay, so a path such as `scripts/stage.sh` or
   `docs/lifecycle.md` stays true from the plugin root. Skills and agents cite
   them as `${CLAUDE_PLUGIN_ROOT}/...`.
2. **Names are namespaced everywhere.** A stage is `/gimli:<stage>` and an agent
   is `gimli:<kind>`. This replaces `/<stage>` of [ADR 0006](0006-stage-skills-hand-on.md)
   and `gimli-<kind>` of [ADR 0004](0004-task-routing.md), which
   [ADR 0009](0009-parallel-streams-in-build.md) and
   [ADR 0008](0008-one-change-one-worktree.md) use as well, and the paths
   `.claude/skills/` and `.claude/agents/` they name. Refine on #183 decided
   this.
3. **Process docs ship in the plugin.** Skills read `lifecycle.md`, the risk
   assessment and the other process documents from
   `${CLAUDE_PLUGIN_ROOT}/docs/`. A target repository's `docs/` holds only its
   own product docs. Refine on #183 decided this.
4. **Gimli loads itself from a local-path marketplace.** The owner runs
   `claude plugin marketplace add <main checkout> --scope local`, then
   `claude plugin install gimli@gimli --scope local`. Claude Code loads the
   checkout in place, so an edit takes effect at the next session. The
   fallback is `claude --plugin-dir .`. A session runs the scripts of the
   checkout it started in, not of the change worktree; a change to a script is
   proven by `scripts/tests` in the worktree and by CI.
5. **Releases are git tags.** A tag is `v<major>.<minor>.<patch>` and matches
   `version` in `plugin.json`. A target repository pins one in the `ref` of its
   marketplace, and updates with `/gimli:setup --ref <tag>`, then
   `claude plugin marketplace add schalkje/Gimli#<tag> --scope project` and
   `claude plugin update gimli@gimli --scope project`.
   `claude plugin marketplace update gimli` does not move the ref: it keeps
   the one recorded when the marketplace was added. The owner cuts the first tag after this
   change merges, as [`releasing.md`](../releasing.md) describes.
6. **Workflows for target repositories are templates.** They live in
   `templates/workflows/`. The CI template checks out Gimli at the pinned ref to
   run `trace.sh`, and the review template installs `code-review` from Gimli's
   marketplace. A test keeps the action pins of both copies equal.
7. **The CLAUDE.md block has one source.** `templates/CLAUDE.gimli.md` holds the
   "How work happens" block that `scripts/setup.sh` writes between
   `<!-- gimli:begin -->` and `<!-- gimli:end -->`. Gimli's own `CLAUDE.md`
   carries the same block between the markers, and a test checks that the two
   are equal.

A target repository pins a release in `extraKnownMarketplaces` in
`.claude/settings.json`, and each person installs once with
`claude plugin install gimli@gimli --scope project`. `scripts/setup.sh`, run
through `/gimli:setup`, writes what a plugin cannot carry: the issue and pull
request templates, the workflows, the labels, the settings and the CLAUDE.md
block, and the `protect-main` ruleset only with `--ruleset`.

## Considered options

- **A `plugin/` folder that holds skills, agents, scripts and process docs.**
  Rejected: it would move `docs/lifecycle.md` and `scripts/`, and rewrite every
  path in the specs and tests, because a plugin cannot read outside its folder.
  With the root as plugin only `.claude/skills` and `.claude/agents` move. The
  cost is that the cached copy carries the whole repository, about 4 MB.
- **Short-name wrapper skills in each target repository.** Rejected: they are
  files that drift, which is what the plugin avoids.
- **Setup copies the process docs into the target repository.** Rejected: the
  copies drift from the pinned release.
- **Build the plugin from `.claude/` at release.** Rejected: Gimli would not run
  what it ships.

## Consequences

- ADRs 0004, 0006, 0008 and 0009 are not edited. Where they say `gimli-<kind>`,
  `/<stage>`, `.claude/skills/` or `.claude/agents/`, read `gimli:<kind>`,
  `/gimli:<stage>`, `skills/` and `agents/`. Their rules still hold.
- Every skill, agent, spec, test and document that names the old paths or names
  changes in this pull request.
- A target repository gets a pinned, updatable Gimli, and a release is a tag
  that the owner cuts.
- A script change is not live in a session until a new session starts in the
  checkout that holds it.
- A target repository's workflows are templates that must be kept current: a
  new action pin changes two copies, which the test checks.
- Affected: [Agents](../architecture/agents.md), [`lifecycle.md`](../lifecycle.md),
  the [task routing spec](../specs/task-routing/spec.md), the
  [stage skills spec](../specs/stage-skills/spec.md),
  [`workflow-dependencies.md`](../workflow-dependencies.md) and
  [`scripts/README.md`](../../scripts/README.md).
