# Design: Package Gimli as a Claude Code plugin

Part of the [change folders](../README.md).

- **Issue:** #183, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #183, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [installation](specs/installation/delta.md),
  [traceability](specs/traceability/delta.md),
  [stage-skills](specs/stage-skills/delta.md),
  [task-routing](specs/task-routing/delta.md).

## Approach

The repository root becomes the `gimli` plugin. `.claude-plugin/plugin.json`
sits next to the existing `marketplace.json`, and the marketplace gains a
`gimli` entry whose source is `./`. The stage skills move from
`.claude/skills/` to `skills/` and the agents from `.claude/agents/` to
`agents/`, the folders a plugin scans by default. `scripts/` and `docs/` stay
where they are, so every spec, doc and test that names `scripts/stage.sh` or
`docs/lifecycle.md` stays true, measured from the plugin root. A plugin
cannot read outside its own folder, and with the root as the plugin nothing
the skills read is outside it.

Inside the skills and agents, every script and process doc is cited as
`${CLAUDE_PLUGIN_ROOT}/scripts/...` or `${CLAUDE_PLUGIN_ROOT}/docs/...`.
Claude Code substitutes that variable in skill and agent text when it loads
them. It is not set in Bash calls, so the substituted absolute path in the
text is what runs. The scripts already find `lib.sh` through
`$(dirname "$0")`, so they run from the plugin cache unchanged. One script
changes: `trace.sh` takes its default folders from the git repository of the
working directory, not from its own location, so in a target repository it
traces that repository's specs and tests (TRACE-5.7).

Skills are invoked as `/gimli:<stage>` and agents as `gimli:<kind>`. The
agent files are renamed `agents/<kind>.md`, so the namespaced name is
`gimli:implement`, not `gimli:gimli-implement`. `route.sh` prints that name.

Gimli uses its own plugin. The main checkout adds itself as a local-path
marketplace and installs `gimli@gimli` at local scope. Claude Code loads a
relative-path plugin from a local-path marketplace in place, not from a cache,
so an edit takes effect at the next session start. `claude --plugin-dir .` is
the fallback for a single session. Either way a session loads the plugin from
the checkout it started in. Today a skill runs `scripts/*.sh` relative to the
change worktree; afterwards it runs the session checkout's scripts. A change
to a script is tested by its tests in the worktree, as it already is.

A target repository gets Gimli in two parts. The plugin is pinned to a release
tag through `extraKnownMarketplaces` in the repository's
`.claude/settings.json`, and is enabled there. Each person installs it once
per clone with `claude plugin install gimli@gimli --scope project`. What a
plugin cannot carry is written by `scripts/setup.sh`, run through the
`/gimli:setup` skill:

- the issue and pull request templates, copied from this repository's
  `.github/`;
- the workflows, from `templates/workflows/`, with the Gimli ref filled in;
- the `stage:*`, `risk:*` and `lesson` labels;
- the `protect-main` ruleset, through `scripts/protect-main.sh`, only with
  `--ruleset`;
- the settings entries;
- the "How work happens" block of `CLAUDE.md`, between
  `<!-- gimli:begin -->` and `<!-- gimli:end -->` markers.

Each step compares what is there with what it would write and writes only a
difference, so a second run reports `unchanged` for every item.

## Decisions

1. **Repository root is the plugin.** The alternative was a `plugin/` folder
   holding the skills, agents, scripts and process docs. That would move
   `docs/lifecycle.md` and `scripts/` and rewrite every path in the specs and
   tests. With the root as the plugin, only `.claude/skills/` and
   `.claude/agents/` move, and the cached copy carries the whole repository
   (about 4 MB). Recorded in ADR 0010.
2. **Namespaced names everywhere** (decided at Refine): `/gimli:<stage>`,
   `gimli:<kind>`. Agent files lose their `gimli-` prefix. Recorded in ADR
   0010.
3. **Process docs ship in the plugin** (decided at Refine). The skills read
   them from `${CLAUDE_PLUGIN_ROOT}/docs/`. A target repository's `docs/`
   holds only its own product documentation.
4. **Gimli loads itself from a local-path marketplace** (decided at Refine).
   T1 verifies that this loads in place. If it does not, the fallback is
   `claude --plugin-dir .`, written into `CLAUDE.md` and recorded as a
   deviation.
5. **Releases are git tags** `v<major>.<minor>.<patch>` that match `version`
   in `plugin.json`. A target repository pins one in its marketplace `ref` and
   updates by changing the ref (`/gimli:setup --ref <tag>`) and running
   `claude plugin marketplace add schalkje/Gimli#<tag> --scope project` and
   `claude plugin update gimli@gimli --scope project` (fixture run 4 showed
   that `claude plugin marketplace update gimli` keeps the ref recorded at
   `marketplace add`). What changed between two tags is the
   tags' release notes and `git log <old>..<new>`. Creating the first tag,
   `v0.1.0`, is a step after merge, not part of this pull request: a tag is a
   publication, so it is the owner's call (`docs/releasing.md`).
6. **Workflows for target repositories are templates.** Gimli's own
   workflows run Gimli's in-tree scripts and its vendored `code-review`
   plugin. A target repository's CI checks out Gimli at the pinned ref to run
   `trace.sh`, and its review workflow installs `code-review` from Gimli's
   marketplace. So `templates/workflows/` holds a second copy. A test keeps
   the action pins of the two copies equal.
7. **The `CLAUDE.md` block has one source.** `templates/CLAUDE.gimli.md` is
   the block. Gimli's own `CLAUDE.md` carries the same block between the
   markers, and a test checks that they are equal.
8. **`settings.json` without `jq`.** `jq` is not a dependency of the scripts
   (they use `gh --jq`). `setup.sh` writes `.claude/settings.json` when it is
   absent. When it exists and lacks the Gimli entries, it prints the entries
   to add and exits 1 without changing the file. When it holds them, it reports
   `unchanged`.
9. **Renames in the specs are listed, not restated.** The stage-skills and
   task-routing deltas would restate about 70 scenarios in full only to change
   `/plan` into `/gimli:plan` and `gimli-implement` into `gimli:implement`.
   Instead each delta lists the IDs it renames and the exact substitution. The
   behaviour and the IDs are unchanged. Verified by lines from earlier fixture
   runs are kept: they record what was observed under the old names. This is a
   deliberate departure from "each in full as it will read" in
   `docs/changes/README.md`; the review in T15 checks the substitution
   against the list.
10. **Moving Shifu is its own issue** (decided at Refine). Before Evidence,
    the main session opens it in schalkje/shifu with a link back to #183 and
    lists it on #46 (AC7). It is not a task, because no agent opens issues.

## Where it lands

This section is the plan's Documentation entry.

- `.claude-plugin/plugin.json` (new): the manifest, with name, version
  `0.1.0` and description.
- `.claude-plugin/marketplace.json`: adds the `gimli` entry with source `./`;
  `code-review` is unchanged.
- `.claude/skills/*` moves to `skills/*` and `.claude/agents/gimli-<kind>.md`
  moves to `agents/<kind>.md`, with script and doc paths through
  `${CLAUDE_PLUGIN_ROOT}`, hand-on lines naming `gimli:<stage>`, and agent
  names `gimli:<kind>`.
- `skills/setup/SKILL.md` (new): `/gimli:setup`, which runs `setup.sh` and
  explains its output.
- `scripts/setup.sh` (new), `scripts/route.sh` (prints `gimli:<kind>`),
  `scripts/trace.sh` (default folders), `scripts/README.md` (`setup.sh`, the
  new `trace.sh` default).
- `templates/` (new): `workflows/ci.yml`, `workflows/claude.yml`,
  `workflows/claude-code-review.yml`, `CLAUDE.gimli.md`, `settings.json`.
- `docs/specs/installation/spec.md` (new), `docs/specs/README.md` (index
  row), and the traceability, stage-skills and task-routing specs, as their
  deltas say.
- `docs/adr/0010-gimli-as-a-plugin.md` (new) and its row in
  `docs/adr/README.md`.
- `docs/installing.md` (new): install, set up, pin, update, see what changed.
  `docs/releasing.md` (new): cutting a tag. Both are listed in the README
  documentation map, as `docs/documentation-model.md` "Where a new document
  goes" says.
- `README.md`: the documentation map, the layout and skill names, and the
  stage table's skill names.
- `CLAUDE.md`: the Repository layout (`skills/`, `agents/`, `templates/`,
  `.claude-plugin/`), the block markers, `/gimli:<stage>` names, and how a
  session loads the plugin.
- `docs/lifecycle.md`: the skill table and every `/<stage>` name.
- `docs/architecture/README.md` and `docs/architecture/agents.md`: the plugin
  as a part, agent names and paths.
- `docs/ai-review.md`, `docs/workflow-dependencies.md`: the templates' pins
  and how to update them with the in-tree workflows.
- `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/work-item.yml`:
  skill names, where they appear.
- Accepted ADRs (0004, 0006, 0008, 0009) are not edited. ADR 0010 says which
  of their names it supersedes.

## Risks

- **A repository-root plugin is not supported, or `${CLAUDE_PLUGIN_ROOT}` does
  not reach agent text, or the Skill or Agent tool does not take namespaced
  names.** T1 checks every one of these before anything moves; a failure
  returns the change to Plan with the finding, not a silent workaround.
- **Gimli sessions lose their skills** if the local marketplace is not
  installed. `CLAUDE.md` says how to load the plugin, and `/gimli:setup` on
  Gimli itself installs it.
- **Skills run the session checkout's scripts, not the worktree's.** A change
  to a script is proven by `scripts/tests/` in its worktree and in CI, which
  do not go through the plugin.
- **Two copies of the workflows drift.** The pin test in T10 and the
  `docs/workflow-dependencies.md` procedure cover both copies.
- **The cached plugin carries all of the repository.** That is about 4 MB and
  harmless. `docs/changes/` and `vendor/` ride along.
- **`claude plugin validate` may not be on CI runners.** `plugin_test.sh`
  checks the manifest's shape itself and runs `claude plugin validate` only
  when `claude` is on the path.
