---
name: setup
description: Set up the current git repository for the Gimli lifecycle, or move it to another Gimli release. Runs Gimli's setup.sh, which writes the issue and pull request templates, the CI and AI review workflows pinned to a Gimli ref, the stage, risk and lesson labels, the plugin settings in .claude/settings.json and the Gimli block of CLAUDE.md, and explains each line it prints. Applies the protect-main ruleset only when the owner asks for it. Not a stage skill.
argument-hint: "[--ref <tag>] [--ci-systems <list>] [--ruleset]"
---

# /gimli:setup $ARGUMENTS

You are setting up the repository of the working directory for Gimli, or
moving it to another Gimli release. This is not a lifecycle stage: there is
no issue, no stage label and no preamble. The work is done by
`${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh`; requirement INSTALL-2 and INSTALL-3
of `${CLAUDE_PLUGIN_ROOT}/docs/specs/installation/spec.md` say what it does.
Do not write any of its files yourself.

## 1. Choose the arguments

- **The ref.** Pass `--ref <tag>` when the user names a release (a tag such
  as `v0.2.0`, or a branch or commit to try one). Without it, setup pins the
  version of the installed plugin, `v<version>` from
  `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`. Moving to another
  release is a run with the new `--ref`.
- **The CI systems.** Pass `--ci-systems <list>`, a comma-separated list of
  `linux`, `macos` and `windows`, only when the user asked for it; do not ask
  about it. Without it, setup keeps the systems of a `ci.yml` that it
  wrote, and otherwise writes Linux and Windows. Note the systems in the `os:` line of the present
  `ci.yml`, if any: step 3 compares with them.
- **The ruleset.** `--ruleset` applies the `protect-main` ruleset and the
  squash-only merge settings to the repository on GitHub, through
  `${CLAUDE_PLUGIN_ROOT}/scripts/protect-main.sh`. That changes the
  repository's settings, so pass it only when the owner asks for it in this
  session. If `$ARGUMENTS` holds `--ruleset` or the user has not said, ask
  first: say what the ruleset does (changes to `main` only through a
  squash-merged pull request, no force push, no deletion, no bypass for
  anyone; see `${CLAUDE_PLUGIN_ROOT}/docs/repository-settings.md`) and that it
  needs admin rights on the repository. Without a yes, run without it.

## 2. Run it

1. **Choose whose script runs.** Each release writes its own files, so the
   script of the release in `--ref` has to run. Without `--ref`, or when `<tag>`
   is `v<version>` of `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`, that is
   the loaded plugin. For any other `<tag>`, get that release first: `<gimli>` is a
   new folder in the scratchpad, or in the system's temporary directory, never
   inside the repository.

   ```sh
   git init -q "<gimli>"
   git -C "<gimli>" fetch -q --depth 1 https://github.com/schalkje/Gimli.git "<tag>"
   git -C "<gimli>" reset -q --hard FETCH_HEAD
   ```

   If one fails, report its message and stop: never run the loaded script for
   another release, as that would need a second run.
2. **Run it** from the repository's working directory (any folder inside it).
   For a release you got in step 1, put `<gimli>` in the place of
   `${CLAUDE_PLUGIN_ROOT}`:

   ```sh
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" [--ref <tag>] [--ci-systems <list>] [--ruleset]
   ```

It refuses to run, with status 2 and nothing written, outside a git
repository, in Gimli's own repository, with an argument it does not know, with
a ref that is not a plain tag, branch or commit name, or with a
`--ci-systems` list that has an unknown, empty or repeated name. Report the
message and stop.

## 3. Explain the output

Setup prints one line per item, `<item>: <status>`, and nothing else on
standard output. Show the user the lines and explain them:

| Item | What it is |
|---|---|
| `.github/ISSUE_TEMPLATE/<name>` | The work item template every change starts from |
| `.github/PULL_REQUEST_TEMPLATE.md` | The pull request template that carries the evidence and the risk assessment |
| `.github/workflows/ci.yml` | CI: checks out Gimli at the pinned ref and runs its `trace.sh` on this repository's `docs/specs/` and `scripts/tests/`, on the chosen systems; it passes with a notice while either folder is missing |
| `.github/workflows/claude-code-review.yml` | The AI review, run when a pull request is marked ready, with the `code-review` plugin from Gimli's marketplace |
| `.github/workflows/claude.yml` | Answers a mention of Claude in an issue or pull request comment |
| `label <name>` | The `stage:*`, `risk:*` and `lesson` labels the lifecycle uses |
| `.claude/settings.json` | Pins the `gimli` marketplace to the ref and enables `gimli@gimli` |
| `CLAUDE.md` | The Gimli block between `<!-- gimli:begin -->` and `<!-- gimli:end -->`; the rest of the file is kept, and the block takes the file's line ending (CRLF or LF, from its first line); in a CRLF file every line is written in CRLF |
| `.gitignore` | The line `.claude/worktrees/`, so the worktrees Build creates do not show as untracked; the rest of the file is kept, and `/.claude/worktrees/`, `.claude/worktrees` or `/.claude/worktrees` already counts |
| `ruleset protect-main` | The ruleset, only with `--ruleset` |

The statuses:

- `created`: the item was missing and is now there.
- `updated`: it differed and was rewritten. For a workflow or template that
  means edits made to it in this repository are gone, except the choice of
  systems in `ci.yml`; for the settings and `ci.yml` after a new `--ref`, the
  pinned ref moved; for `ci.yml` after `--ci-systems`, the systems may have
  changed. When the new `ci.yml` lacks a system that you noted in step 1, by the
  list or by the default, tell the user now about required checks, as
  `${CLAUDE_PLUGIN_ROOT}/docs/installing.md` says under "Install".
- `unchanged`: it already matched; nothing was written.
- `skipped`: the ruleset, without `--ruleset`.
- `failed`: the item could not be brought into shape; the reason is on
  standard error, and setup exits 1 after handling every other item. Three
  cases need the user:
  - `.github/workflows/ci.yml: failed` with a message that names
    `--ci-systems`: setup cannot read the file's `os:` line, and left the file
    as it is. Show the user that line, ask which of `linux`, `macos` and
    `windows` CI should run on, and run setup again as the message says, with the
    same `--ref` and `--ci-systems`. That rewrites the file, so other edits to it
    are gone.
  - `.claude/settings.json: failed`: the file exists and lacks the Gimli
    entries. Setup never overwrites a settings file it did not write. Show
    the entries it printed and offer to merge them into the file; then run
    setup again.
  - `CLAUDE.md: failed`: its markers are broken (a begin without an end, an
    end first, or two blocks). Show the user and fix the markers with them,
    then run setup again.

  A failed label or ruleset is usually a `gh` login or permission problem:
  `gh auth status` shows which account is used.

## 4. What the user does next

- **Install the plugin in each clone.** The settings enable `gimli@gimli`
  but do not download it. Each person runs, once per clone:

  ```sh
  claude plugin install gimli@gimli --scope project
  ```

- **After a new `--ref`:** in each clone,
  `claude plugin marketplace add schalkje/Gimli#<ref> --scope project`, then
  `claude plugin update gimli@gimli --scope project`, so the installed copy
  follows the pin. `claude plugin marketplace update gimli` keeps the ref
  recorded when the marketplace was added, so it does not move the install.
- **Add the project's own sections to `CLAUDE.md`,** outside the Gimli
  markers: `## Testing` with the project's test commands (`/gimli:test` takes
  CI's result for those CI runs and runs the others), and `## Conventions` with
  the branch names and commit messages Plan and Build follow. Without
  `## Testing`, `/gimli:test` stops blocked.
- **Review the diff before committing.** Setup replaces a workflow, template
  or `ISSUE_TEMPLATE/config.yml` of the same name and reports it `updated`.
- **Commit the files.** Setup stages and commits nothing. The written files
  reach `main` through a pull request like any other change.
- **The workflows need** the Claude GitHub App installed on the repository and
  the repository secret `CLAUDE_CODE_OAUTH_TOKEN`; setup sets neither.
- **Start work** with an issue from the work item template and
  `/gimli:refine <issue>`.

How to install, set up and update is in
`${CLAUDE_PLUGIN_ROOT}/docs/installing.md`.
