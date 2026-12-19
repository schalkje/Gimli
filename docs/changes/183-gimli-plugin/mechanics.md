# Plugin mechanics: what T1 checked

Part of the [change folder for #183](design.md).

T1 checked the mechanics the design rests on, on 2026-12-19, with Claude Code
2.1.353 on Windows (Git Bash). It used a scratch clone of the change branch,
with the layout the design gives: `.claude/skills/` moved to `skills/`,
`.claude/agents/gimli-<kind>.md` moved to `agents/<kind>.md` with
`name: <kind>`, a `plugin.json`, and a `gimli` marketplace entry with source
`./`. Nothing was changed in this repository. The scratch installs were
removed afterwards, and the plugin registry under `~/.claude/plugins/` holds
no `gimli` entry.

## Results

| # | Check | Result |
|---|---|---|
| C1 | `plugin.json` beside `marketplace.json`, marketplace entry with source `./`: `claude plugin validate .` | Pass, with warnings: no `author` (add one), no icon (advice only). The validator checks the marketplace manifest and the plugin in the same folder. |
| C2 | What loads: `claude --plugin-dir . plugin details gimli@inline` | Pass: 8 skills (`assess` to `test`) and 8 agents (`design` to `test-unit`). `skills/_shared/` is not a skill. Agents are named by their `name:` field, so `name: implement` gives `gimli:implement`. Always-on cost about 1,900 tokens. |
| C3 | `${CLAUDE_PLUGIN_ROOT}` and `${CLAUDE_SKILL_DIR}` in a skill body | Pass: both are substituted with absolute paths (`C:/...` form on Windows) before the skill runs. |
| C4 | One plugin skill starts another through the Skill tool as `gimli:<name>` | Pass: `/gimli:probe-a` invoked `gimli:probe-b`, which ran. |
| C5 | A plugin agent through the Agent tool as `gimli:<kind>`, with model and effort; `${CLAUDE_PLUGIN_ROOT}` in an agent body | Pass: `subagent_type gimli:probe` with `haiku` and `low` ran, and its body's `${CLAUDE_PLUGIN_ROOT}` was the plugin root. |
| C6 | A script through the substituted path, from another repository | Pass: a probe skill ran `sh "<plugin root>/scripts/route.sh" docs low` with the working directory in a separate git repository, and it printed its route. `lib.sh` was found through `$(dirname "$0")`. |
| C7 | Local-path marketplace: `claude plugin marketplace add <path> --scope local`, then `claude plugin install gimli@gimli --scope local -y`, run in the plugin's own folder as Gimli's main checkout would | Pass: `claude plugin list` shows `Read from: <the folder>`. A skill added after the install showed in `plugin details` and ran in a new `claude -p` session, with `${CLAUDE_PLUGIN_ROOT}` set to the folder, not a cache. The install still writes a copy to `~/.claude/plugins/cache/gimli/gimli/<version>/` (3.8 MB), which is not what runs. The settings it writes are `extraKnownMarketplaces.gimli.source = {"source": "directory", "path": "<absolute path>"}` and `enabledPlugins."gimli@gimli": true` in `.claude/settings.local.json`. |
| C8 | Pin to a tag and update: a git marketplace source with `ref`, then `claude plugin update` | Not run locally. `claude plugin marketplace add` refuses a `file://` git URL ("Invalid marketplace source format"), and a `git` source with a `file://` url declared only in `.claude/settings.local.json` is not found by `claude plugin marketplace update` or `install`. The repository is public, so this check runs against GitHub in fixture run 4 of the Test stage (`fixtures.md`), pinning `schalkje/Gimli#<commit>` to one commit of this branch and updating to a later one. |

## What the other tasks take from this

- **T5:** add `author` to `plugin.json`. Set each agent's `name:` to its kind.
  The design's paths and names hold as written.
- **T7 and T13:** the settings for a target repository are
  `extraKnownMarketplaces.gimli.source = {"source": "github", "repo": "schalkje/Gimli", "ref": "<tag>"}`
  and `enabledPlugins."gimli@gimli": true`. For Gimli itself, the local-path
  form above, written by `claude plugin marketplace add <main checkout> --scope local`.
  That form holds an absolute path, which is why it belongs in
  `settings.local.json`, which is not committed, and not in `settings.json`.
- **T11 and the fixture runs:** in Git Bash, `claude -p "/gimli:<skill>"` needs
  `MSYS_NO_PATHCONV=1`, or the argument is rewritten as a path. The prompt
  goes before `--allowedTools`, which takes the rest of the arguments. Add
  `< /dev/null` so the command does not wait for standard input.
  `claude plugin details` takes `--plugin-dir` before the subcommand:
  `claude --plugin-dir . plugin details gimli@inline`.
- **Risk for T13 (`docs/installing.md`):** an install from the main checkout
  copies that folder to the cache. If `.claude/worktrees/` holds change
  worktrees, the copy may be large. Loading is in place regardless, so this
  costs disk space, not correctness. Check its size in fixture run 1.
