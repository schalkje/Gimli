# Tasks: Package Gimli as a Claude Code plugin

Part of the [change folder for #183](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T4 | Plugin mechanics, the new and changed specs, the test design |
| B | T3 | The rename in the stage-skills and task-routing specs |
| C | T5 | The plugin: manifest, skills and agents moved, paths and names |
| D | T6 | `trace.sh` default folders |
| E | T7 | `setup.sh`, the setup skill and the templates |
| F | T8 | Plugin, skills and routing tests |
| G | T9 | `trace.sh` tests |
| H | T10 | `setup.sh` tests |
| I | T11 | Fixture runs for install, the whole lifecycle, and pin and update |
| J | T12 | ADR 0010 |
| K | T13 | Install and release docs, README |
| L | T14 | The existing docs and templates |
| M | T15 | Review of the whole change |

### T1: Verify the plugin mechanics

- **Stream:** A
- **Depends on:** none
- **Kind:** design
- **Complexity:** high
- **Owns:** `docs/changes/183-gimli-plugin/mechanics.md`
- **Covers:** none
- **Status:** done

Check, in a scratch copy and not in this repository, every mechanic the
design rests on, and write what was run and seen into `mechanics.md`. The
checks: a marketplace entry with source `./` and `plugin.json` beside
`marketplace.json` pass `claude plugin validate .`; a local-path marketplace
of the repository installs `gimli@gimli` in place, so an edit to a skill shows
at the next session; `${CLAUDE_PLUGIN_ROOT}` is substituted in a skill body
and in an agent body; the Skill tool starts `gimli:<stage>` from another
plugin skill; the Agent tool takes `gimli:<kind>` with a model and effort;
`_shared/` under `skills/` is not loaded as a skill; a `github` marketplace
source with `ref` pins the plugin to that ref; and `claude plugin update`
moves it to a new ref. If any check fails, stop Build and return #183 to
Plan with the finding.

### T2: Write the installation spec and change TRACE-5

- **Stream:** A
- **Depends on:** T1
- **Kind:** spec
- **Complexity:** medium
- **Owns:** `docs/specs/installation/spec.md`, `docs/specs/traceability/spec.md`, `docs/specs/README.md`
- **Covers:** INSTALL-1.1, INSTALL-1.2, INSTALL-1.3, INSTALL-1.4, INSTALL-1.5, INSTALL-2.1, INSTALL-2.2, INSTALL-2.3, INSTALL-2.4, INSTALL-2.5, INSTALL-3.1, INSTALL-3.2, INSTALL-4.1, INSTALL-4.2, TRACE-5.7, TRACE-5.8
- **Status:** done

Create `docs/specs/installation/spec.md` from the installation delta, from
the spec template, with each scenario's Verified by line saying `not yet`.
Apply the traceability delta: TRACE-5's new text and TRACE-5.7 and
TRACE-5.8 after TRACE-5.6. Add the installation spec to the index in
`docs/specs/README.md`. If T1's findings change a mechanic a scenario names,
follow `mechanics.md` and record the difference in the commit.

### T3: Rename skills and agents in the specs

- **Stream:** B
- **Depends on:** T1
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`, `docs/specs/task-routing/spec.md`
- **Covers:** none
- **Status:** done

Apply the stage-skills and task-routing deltas: the substitutions they list,
in the IDs they list, leaving every Verified by line and every ID as it is.
First rerun the search the deltas describe and add any ID it finds that the
list misses.

### T4: Design the cases

- **Stream:** A
- **Depends on:** T2, T3
- **Kind:** test-design
- **Complexity:** high
- **Owns:** `docs/changes/183-gimli-plugin/test-design.md`
- **Covers:** INSTALL-1.1, INSTALL-1.2, INSTALL-1.3, INSTALL-1.4, INSTALL-1.5, INSTALL-2.1, INSTALL-2.2, INSTALL-2.3, INSTALL-2.4, INSTALL-2.5, INSTALL-3.1, INSTALL-3.2, INSTALL-4.1, INSTALL-4.2, TRACE-5.7, TRACE-5.8
- **Status:** done

Write the cases for every added and modified scenario. Conventions to fix:
how `setup_test.sh` builds a throwaway git repository and stubs `gh` for
labels and the ruleset (reuse the stub in `scripts/tests/notes_test.sh`), how
"no file changed" is measured (content and modification time), where the
fixed list of short skill names and the allowed exceptions for INSTALL-1.4
live, and how `trace_test.sh` runs `trace.sh` from a second repository for
TRACE-5.7. Name the fixture runs for AC1, AC2 and AC5 that T11 writes up. Name
the trial break.

### T5: Make the repository the gimli plugin

- **Stream:** C
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `.claude/skills`, `.claude/agents`, `skills/_shared`, `skills/refine`, `skills/plan`, `skills/build`, `skills/test`, `skills/evidence`, `skills/assess`, `skills/review`, `skills/merge`, `agents`, `scripts/route.sh`
- **Covers:** INSTALL-1.1, INSTALL-1.2, INSTALL-1.3, INSTALL-1.4, INSTALL-1.5
- **Status:** done

Add `plugin.json` (name `gimli`, version `0.1.0`) and the marketplace's
`gimli` entry with source `./`. Move `.claude/skills/*` to `skills/` and
`.claude/agents/gimli-<kind>.md` to `agents/<kind>.md` with `git mv`. In every
skill and agent, cite scripts and process docs as
`${CLAUDE_PLUGIN_ROOT}/...`, name skills `/gimli:<stage>` and the Skill
tool's skill `gimli:<stage>`, and name agents `gimli:<kind>`. `route.sh`
prints `gimli:<kind>`. Follow `mechanics.md` where it differs from the design.

### T6: Take trace.sh's default folders from the working directory

- **Stream:** D
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/trace.sh`
- **Covers:** TRACE-5.7, TRACE-5.8
- **Status:** done

With no arguments, `trace.sh` reads `docs/specs` and `scripts/tests` under
`git rev-parse --show-toplevel` of the working directory, and exits 2 with a
message outside a git repository. Everything else about TRACE-5 is unchanged.

### T7: Write setup.sh, the setup skill and the templates

- **Stream:** E
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** high
- **Owns:** `scripts/setup.sh`, `skills/setup`, `templates`
- **Covers:** INSTALL-2.1, INSTALL-2.2, INSTALL-2.3, INSTALL-2.4, INSTALL-2.5, INSTALL-3.1, INSTALL-3.2, INSTALL-4.1, INSTALL-4.2
- **Status:** done

Write `templates/workflows/` (CI that checks out Gimli at the pinned ref and
runs its `trace.sh`, `claude.yml`, and a review workflow that installs
`code-review` from Gimli's marketplace), `templates/CLAUDE.gimli.md` (the
"How work happens" block, generic, with `/gimli:<stage>` names) and
`templates/settings.json`. Write `scripts/setup.sh` as INSTALL-2 and
INSTALL-3 say, POSIX sh like the other scripts, `gh --jq` and no `jq`, and
`skills/setup/SKILL.md`, which runs it through `${CLAUDE_PLUGIN_ROOT}` and
asks before passing `--ruleset`.

### T8: Test the plugin, the skills and the routing

- **Stream:** F
- **Depends on:** T4
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/plugin_test.sh`, `scripts/tests/skills_test.sh`, `scripts/tests/route_test.sh`
- **Covers:** INSTALL-1.1, INSTALL-1.2, INSTALL-1.3, INSTALL-1.4, INSTALL-1.5, INSTALL-4.1, INSTALL-4.2
- **Status:** done

Write `plugin_test.sh` for INSTALL-1 and INSTALL-4 from the test design. It
runs `claude plugin validate .` only when `claude` is on the path. Point
`skills_test.sh`'s default `SKILLS_DIR` at `skills/`, and change
`route_test.sh`'s expected agent names to `gimli:<kind>`.

### T9: Test trace.sh's default folders

- **Stream:** G
- **Depends on:** T4
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/trace_test.sh`
- **Covers:** TRACE-5.7, TRACE-5.8
- **Status:** done

Add the TRACE-5.7 and TRACE-5.8 cases from the test design to
`trace_test.sh`, keeping its existing cases.

### T10: Test setup.sh

- **Stream:** H
- **Depends on:** T4
- **Kind:** test-unit
- **Complexity:** high
- **Owns:** `scripts/tests/setup_test.sh`
- **Covers:** INSTALL-2.1, INSTALL-2.2, INSTALL-2.3, INSTALL-2.4, INSTALL-2.5, INSTALL-3.1, INSTALL-3.2
- **Status:** done

Write `setup_test.sh` from the test design: a throwaway git repository with a
`gh` stub that records label and ruleset calls. Cover the first and second
run, `CLAUDE.md` with and without a block, settings that cannot be merged,
`--ruleset`, the default ref and an update to another ref.

### T11: Write the fixture runs

- **Stream:** I
- **Depends on:** T4
- **Kind:** test-e2e
- **Complexity:** high
- **Owns:** `docs/changes/183-gimli-plugin/fixtures.md`
- **Covers:** none
- **Status:** done

Write the procedures the Test stage runs, with what each must show: install
the plugin into a fresh scratch repository from this branch's ref and list
`/gimli:refine` to `/gimli:merge` (AC1); run `/gimli:setup` there twice
(AC3); take one `risk:low` issue from `/gimli:refine` to `/gimli:merge`
(AC2); pin one ref and update to a later one (AC5). Say which repository the
scratch is, how it is cleaned up, and what is captured as evidence.

### T12: Write ADR 0010

- **Stream:** J
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0010-gimli-as-a-plugin.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** done

Record decisions 1 to 7 of the design, with status `Accepted`: the
repository root as the plugin, namespaced names, process docs in the plugin,
self-use through a local-path marketplace, releases as tags, templates for
target workflows, and one source for the `CLAUDE.md` block. Name the agent
and skill names of ADRs 0004, 0006, 0008 and 0009 that it supersedes, without
editing those ADRs. Add its row to the ADR index.

### T13: Write the install and release docs

- **Stream:** K
- **Depends on:** T7
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/installing.md`, `docs/releasing.md`, `README.md`
- **Covers:** none
- **Status:** done

`docs/installing.md`: add the marketplace, install at project scope, run
`/gimli:setup`, pin, update, and see what changed between two releases.
`docs/releasing.md`: bump `version` in `plugin.json`, tag
`v<version>` after merge, write release notes. In `README.md`: list both in
the documentation map, and update the layout and the stage table's skill
names.

### T14: Update the existing docs and templates

- **Stream:** L
- **Depends on:** T5, T7
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `CLAUDE.md`, `docs/lifecycle.md`, `docs/architecture/README.md`, `docs/architecture/agents.md`, `docs/ai-review.md`, `docs/workflow-dependencies.md`, `docs/repository-settings.md`, `docs/risk-assessment.md`, `scripts/README.md`, `scripts/guard.sh`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/work-item.yml`
- **Covers:** INSTALL-4.1
- **Status:** done

Rename skills and agents and move paths as the design's "Where it lands"
says. In `CLAUDE.md`, put `templates/CLAUDE.gimli.md` between the markers as
the "How work happens" section, update the Repository layout, and say how a
session loads the plugin. `scripts/README.md` gains `setup.sh` and the new
`trace.sh` default. `docs/workflow-dependencies.md` covers updating the pins
in both copies of the workflows.

### T15: Review the whole change

- **Stream:** M
- **Depends on:** T2, T3, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14
- **Kind:** review
- **Complexity:** high
- **Owns:** none
- **Covers:** none
- **Status:** done

Run `scripts/trace.sh` and report every scenario. Check the spec renames
against the deltas' lists; that no short skill name, `gimli-<kind>` agent
name or `.claude/skills` path is left outside `docs/changes/` and
`docs/adr/`; that every decision in the design reached the file "Where it
lands" names; and that `mechanics.md`'s findings are reflected in the code.

### T16: Correct the update command

- **Stream:** N
- **Depends on:** T15
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/installing.md`, `skills/setup/SKILL.md`, `docs/adr/0010-gimli-as-a-plugin.md`, `docs/changes/183-gimli-plugin/design.md`, `docs/changes/183-gimli-plugin/test-design.md`, `docs/changes/183-gimli-plugin/fixtures.md`
- **Covers:** none
- **Status:** done

Added at the return from Test: fixture run 4 showed that
`claude plugin marketplace update gimli` keeps the ref recorded at
`marketplace add`. The update is
`claude plugin marketplace add schalkje/Gimli#<ref> --scope project`, then
`claude plugin update gimli@gimli --scope project`.
