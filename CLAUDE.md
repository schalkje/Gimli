# Gimli

Gimli is an agentic software development system. This repository is both the
product and its first user: all work on Gimli follows the Gimli development
lifecycle described in `docs/lifecycle.md`.

<!-- gimli:begin -->
## How work happens here

This repository follows the Gimli development lifecycle. Gimli is a Claude
Code plugin, `gimli@gimli`: its stage skills are `/gimli:<stage>`, its agents
`gimli:<kind>`, and its process documents and scripts ship in the plugin. A
path written `${CLAUDE_PLUGIN_ROOT}/...` below is in the installed plugin,
where the skills read and run it. Claude Code fills that variable in only in
a skill's text: outside a skill, run the stage's `/gimli:<stage>` skill, or
use the plugin's folder that `claude plugin list` shows. How to install the plugin, set a repository
up with `/gimli:setup` and update to a new release is in
[Gimli's installing guide](https://github.com/schalkje/Gimli/blob/main/docs/installing.md).

- Every change starts as a GitHub issue created from the work item template.
  Do not start implementation from an informal request; create or refine an
  issue first.
- Follow the stages in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md` in order:
  Refine, Plan, Build, Test, Evidence, Assess, Review, Merge. Each stage has
  entry and exit criteria. Do not skip a stage or declare one complete
  without meeting its exit criteria. A stage with a skill is run as
  `/gimli:<stage> <issue>`, which hands on to the next stage's skill; the
  table at the end of the lifecycle says which stages have one.
- Assess risk using `${CLAUDE_PLUGIN_ROOT}/docs/risk-assessment.md`. Every
  change gets an AI review; the risk tier decides what human review it needs
  on top of that.
- Mark a pull request ready for review only when the Evidence stage is
  complete: marking it ready starts the AI review on GitHub
  (`.github/workflows/claude-code-review.yml`). It reviews a pull request
  once; if that review skipped, did not finish, or predates later commits,
  run `/code-review <pr>` on the final diff.
  `@claude` in a comment asks Claude for an explanation or a fix. Both
  workflows need the Claude GitHub App and the `CLAUDE_CODE_OAUTH_TOKEN`
  secret.
- Use the `gh` CLI for all GitHub interaction: reading and updating issues,
  commenting, creating pull requests, applying labels.
- Move issues between stages with
  `sh "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <issue> <stage> [note]`, and
  set the risk tier with
  `sh "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <issue> <tier> [note]`, never
  by editing `stage:*` or `risk:*` labels directly. See
  `${CLAUDE_PLUGIN_ROOT}/scripts/README.md`.
- Changes reach `main` only through a squash-merged pull request. Where
  `/gimli:setup --ruleset` has applied the `protect-main` ruleset
  (`${CLAUDE_PLUGIN_ROOT}/scripts/protect-main.sh`), GitHub enforces it with
  no bypass for anyone; see
  `${CLAUDE_PLUGIN_ROOT}/docs/repository-settings.md`. Everything else in
  Review, including human approval, is a process rule GitHub does not check.
- Merge a `risk:high` or higher pull request, or one that adds
  an ADR, only on the owner's explicit instruction in that session, and record
  it in a pull request comment first:
  `Human approval: <owner> instructed the merge on <date>.` `/gimli:merge`
  follows this rule: it merges `risk:low` and `risk:medium` pull requests that
  meet the Review exit criteria with no human step, except one that adds an
  ADR, which stays with the owner. It waits while a person's objection is
  open, and for `risk:medium` records a `Standing approval:` comment first, as
  Review in `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md` says.
- Do not change, disable or delete the ruleset or the repository's merge
  settings unless the owner asks in that session. The admin credentials Claude
  runs with could; that is why this rule exists.
- Record decisions and evidence in GitHub, not only in the conversation. Plans
  go on the issue as a `## Plan` comment, which for a large change links to its
  change folder in `docs/changes/`; test evidence goes in the pull request body.
<!-- gimli:end -->

## Working on Gimli itself

Gimli's own repository is the plugin's source, so the `${CLAUDE_PLUGIN_ROOT}`
paths above are paths in this repository: `docs/`, `scripts/` and `skills/`.
A session here loads the plugin from this repository, not from a release:

- Recommended: start every session with `claude --plugin-dir .` in the root of
  the checkout. It loads the plugin in place from that folder, so an edit takes
  effect at the next session, and a session runs the scripts of the checkout it
  started in.
- Alternative, once per machine, from the main checkout:
  `claude plugin marketplace add <path of the main checkout> --scope local`,
  then `claude plugin install gimli@gimli --scope local`. No flag is needed
  then, but one account holds one marketplace named `gimli`, whatever the
  scope, so it collides with the `schalkje/Gimli` one of a repository that uses
  a release, unless one side has its own `CLAUDE_CONFIG_DIR`.

A merge does not update the main checkout. After one, run
`git -C <path of the main checkout> pull --ff-only`, then `/reload-plugins` or
start a new session; until then sessions follow the old skills. A stage skill
says so when it starts from an outdated checkout (`scripts/outdated.sh`).

A change to a file under `skills/` follows the principle "A skill asks for an
action in the step where it is taken" in `docs/architecture/README.md`, section
Principles. A review of such a change checks it against that principle, and
reports an action that only the shared preamble asks for.

See `docs/installing.md`. Never run `scripts/setup.sh` on this repository; it
refuses.

## Repository layout

- `README.md`: product vision, overview, and the documentation map. Where a
  new document goes and whether the map lists it is set in
  `docs/documentation-model.md`, section "Where a new document goes".
- `docs/documentation-model.md`: the documentation layers and how they link.
- `docs/specs/`: capability specs, requirements with scenarios whose IDs
  (`<CAP>-<req>.<n>`) are never reused; format in `docs/specs/README.md`. The
  installation spec is `docs/specs/installation/`.
- `docs/architecture/`: Gimli's parts and the principles changes are
  reviewed against.
- `docs/adr/`: architecture decision records; when to write one is in
  `docs/adr/README.md`.
- `docs/changes/`: one change folder per large change (design, tasks, spec
  deltas); format in `docs/changes/README.md`.
- `docs/lifecycle.md`: stage definitions, entry and exit criteria, artifacts.
- `docs/risk-assessment.md`: risk tiers and the criteria that assign them.
- `docs/ai-review.md`: how the AI review workflow, the local `/code-review`
  fallback and `claude.yml` behave.
- `docs/workflow-dependencies.md`: what the workflows pin and load, and how to
  update a pin or re-vendor the plugin.
- `docs/repository-settings.md`: the `protect-main`, `protect-tags` and `protect-tag-names` rulesets and
  merge settings.
- `docs/installing.md`: how to install the plugin, set up a repository and
  update to a release.
- `docs/releasing.md`: how a Gimli release is made.
- `scripts/`: the stage, risk, guard, gap record, comment reading, merge check, record, routing, tasks,
  CI systems, short path, traceability and setup helpers and the ruleset setup, documented in
  `scripts/README.md`; their tests in `scripts/tests/`. `scripts/setup.sh` is what `/gimli:setup` runs.
- `.github/workflows/`: the AI review (`claude-code-review.yml`), the
  mention workflow (`claude.yml`), and CI (`ci.yml`), which runs
  `scripts/trace.sh` on every pull request and push to `main`, for a pull
  request of documents only with just the tests that read documents.
- `.github/ISSUE_TEMPLATE/`: the work item template that starts the cycle.
- `.github/PULL_REQUEST_TEMPLATE.md`: the pull request template that carries
  evidence and the final risk assessment.
- `skills/`: one skill per automated lifecycle stage, invoked as
  `/gimli:<stage> <issue>`, each handing on to the next stage's skill (ADR
  0006), `setup` (`/gimli:setup`) and `retro` (`/gimli:retro`, a review after
  Merge that is not a stage, ADR 0011). `skills/_shared/` holds what the skills
  share, including the grilling method Refine and Plan ask by. The table at
  the end of `docs/lifecycle.md` says which stages have one.
- `agents/`: one agent per task kind (`gimli:<kind>`, file `agents/<kind>.md`),
  which `/gimli:build` hands the tasks of a change folder to; see
  `docs/architecture/agents.md`.
- `templates/`: what `scripts/setup.sh` copies into a target repository: the
  workflows, `CLAUDE.gimli.md` (the block above between the markers, which has
  this one source) and `settings.json`.
- `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json`: the
  `gimli` plugin (the repository root, ADR 0010) and the marketplace that lists
  it and the vendored `code-review` plugin.
- `vendor/claude-plugins/`: the `code-review` plugin the AI review workflow
  runs, vendored verbatim from upstream into
  `vendor/claude-plugins/code-review/`. Never edit that copy by hand;
  re-vendor it and update the provenance in `vendor/claude-plugins/README.md`
  as `docs/workflow-dependencies.md` describes.

## Testing

The project's test commands, run from the repository root. `/gimli:test` proves
each by CI or by a local run:

- `scripts/trace.sh`: runs every `scripts/tests/*_test.sh` and reports each
  spec scenario as tested, evidenced, not yet, failing or uncovered. For a pull
  request of documents only, CI runs just the tests that read documents, and that
  counts as this command (`scripts/README.md`, section `trace.sh`).

## Conventions

- Branch names: `<type>/<short-description>`, for example `feature/refine-skill`
  or `fix/issue-template-typo`. Reference the issue number in the pull request.
- Commit messages: imperative mood, one logical change per commit.
- Pull requests target `main` and use `.github/PULL_REQUEST_TEMPLATE.md`.
  Build, or Plan for a change with a change folder, opens the draft with only
  the Summary and linked issue filled; every
  section is filled by the Evidence and Assess stages, which the template
  implements.
- Documentation is the specification. When behaviour and `docs/` disagree,
  fix one of them in the same change, following the documentation rule in
  `docs/lifecycle.md`.

## Working style

- One change is one issue and one pull request. A large change gets a change
  folder at Plan instead of being split; work that is really several changes
  becomes children of a parent issue (`docs/lifecycle.md`, Parent issues).
- Each issue works in its own worktree under `.claude/worktrees/`; never
  `git checkout` or `git switch` in a shared checkout (`docs/lifecycle.md`,
  Parallel sessions and worktrees).
- When a stage cannot be completed as specified, say so explicitly in the issue
  or pull request rather than silently adapting the process.
