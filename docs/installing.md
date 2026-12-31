# Installing Gimli in another repository

Part of the [Gimli documentation](../README.md#documentation).

Gimli is a Claude Code plugin named `gimli`, served by the marketplace `gimli`
in this repository ([Gimli's ADR 0010](adr/0010-gimli-as-a-plugin.md)). The plugin
carries the stage skills (`/gimli:refine` to `/gimli:merge`), the task agents
and the scripts. A repository that uses Gimli pins a release of it, so
everyone on the team runs the same version.

You need [Claude Code](https://claude.com/claude-code) 2.1.339 or later, the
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
request templates, the workflows, the labels, `.claude/settings.json`, the
Gimli block of `CLAUDE.md` and the `.claude/worktrees/` line of `.gitignore`.
Commit the result. What it writes, and what it
refuses, is in [`skills/setup/SKILL.md`](../skills/setup/SKILL.md) and the
header of [`scripts/setup.sh`](../scripts/setup.sh).

- Running it twice changes nothing: each item prints `created`, `updated`,
  `unchanged`, `skipped` or `failed`.
- The `protect-main` ruleset is applied only with `--ruleset`. It needs admin
  rights and the owner's say; see
  [`docs/repository-settings.md`](repository-settings.md).
- It refuses Gimli's own repository.
- It replaces an existing file of the same name, such as `.github/workflows/ci.yml`,
  `claude.yml`, `claude-code-review.yml`, the pull request template or
  `.github/ISSUE_TEMPLATE/config.yml`, and reports it `updated`. Read
  `git diff` before committing, and carry over what you want to keep. In
  `ci.yml` setup keeps your choice of systems, not your other edits. It does
  not replace a `ci.yml` of its own whose `os:` line it cannot read; it reports it
  `failed`, unless you give `--ci-systems`.
- CI runs on Linux and Windows unless you choose with
  `--ci-systems <list>`, a comma-separated list of `linux`, `macos` and
  `windows`, such as `/gimli:setup --ci-systems windows`. Gimli itself is not
  tested on macOS. Later runs, also for another release, keep the systems: setup
  reads them back from the `ci.yml` it wrote. So a project set up when macOS was
  in the default keeps it until you choose. A
  required check named after a system you drop, such as `trace (windows-latest)`,
  must also be removed from your ruleset, or pull requests wait for it for
  ever; setup does not do that (`protect-main` requires no check).

Then add the project's own sections to `CLAUDE.md`, outside the
`<!-- gimli:begin -->` and `<!-- gimli:end -->` markers, which setup owns:

- `## Testing`: the project's test commands. `/gimli:test` takes CI's result
  for those CI runs and runs the others
  ([Gimli's ADR 0013](adr/0013-ci-proves-what-ci-runs.md)). Give each
  command one text that runs from the repository root, and use it here and in its
  CI step, because `/gimli:test` skips a command only when CI runs the same one:
  for example `npm --prefix app run test:e2e` in both. A CI step
  `npm run test:e2e` with `working-directory: app` does not cover it, so the same
  tests would run twice. Without this section, `/gimli:test`
  stops blocked.
- `## Conventions`: branch names, commit messages and anything else Plan and
  Build should follow.

The AI review and `@claude` mentions run on GitHub and need access that setup
does not give: see [give Claude access on GitHub](#give-claude-access-on-github).
When the workflow's review does not count, and from
`risk:medium` up always, `/gimli:review` runs Claude Code's own `/code-review`
locally.

## Give Claude access on GitHub

The workflows `claude-code-review.yml` and `claude.yml` need two things, once per
repository: the Claude GitHub App, and a token in the repository secret
`CLAUDE_CODE_OAUTH_TOKEN`. You need:

- admin access to the repository;
- a Claude subscription: Pro, Max, Ultra, Team or Enterprise. The runs use the
  subscription of the person who creates the token.

Without the two, the rest of Gimli works and `/gimli:review` uses the local
review.

### 1. Install the Claude GitHub App

Open <https://github.com/apps/claude>, choose Install (Configure when your account
already has the app), pick the account that owns the repository, and give the app
access to all repositories or to the ones you select. For an app that is already
installed, check that this repository is in its list.

### 2. Create the token

In your own terminal, not in a Claude Code session, run:

```sh
claude setup-token
```

It opens your browser. Sign in with the subscription the runs should use and
approve. The terminal then prints the token. Claude Code does not save it
anywhere, so go on with step 3 before you close the terminal.

### 3. Store the token as a secret

In a terminal, with `<owner>/<repo>` your repository:

```sh
gh secret set CLAUDE_CODE_OAUTH_TOKEN --repo <owner>/<repo>
```

Paste the token when `gh` asks for it, as one line: a terminal can break a long
token over two lines. Do not pass it with `--body`, which leaves it in your shell
history.

Without `gh`: on GitHub, open the repository's Settings, Secrets and variables,
Actions, choose New repository secret, and give it the name
`CLAUDE_CODE_OAUTH_TOKEN` and the token as its value.

### 4. Check it

```sh
gh secret list --repo <owner>/<repo>
```

The list has `CLAUDE_CODE_OAUTH_TOKEN` with the time it was set; GitHub never
shows the value. That proves the secret exists, not that the token works. For
that, once the workflows are on `main`, write a comment on an issue that starts
with `@claude` and asks a question: Claude answers there.

The pull request that adds the workflows is not reviewed by them, because the
review workflow only runs when it is the same as the copy on `main`
([AI review](ai-review.md), Workflow changes). When a later run fails, see
[a failed run](ai-review.md#a-failed-run).

### Renew the token and keep it safe

- The token is valid for one year. Before it ends, or when you want another
  person's subscription to be used, do steps 2 and 3 again: setting the secret
  replaces the old value.
- Treat the token as a password: it gives use of your Claude subscription. Never
  commit it, and never paste it in an issue, a pull request or a Claude session.
- Deleting or replacing the secret does not make the old token invalid.
- For repositories of an organization, Claude Code's documentation advises
  against a personal token, which is tied to one person's subscription. Gimli's
  workflows read only `CLAUDE_CODE_OAUTH_TOKEN`, so with Gimli choose on purpose
  whose subscription that is.

Claude Code's `/install-github-app` also installs the app and can create the
secret, but it opens a pull request with workflow files of its own. Setup already
wrote Gimli's, so use the steps above.

The facts about the app and the token come from Claude Code's documentation:
[GitHub Actions](https://code.claude.com/docs/en/github-actions) and
[authentication](https://code.claude.com/docs/en/authentication).

## Everyone else on the team

`.claude/settings.json` names the marketplace and enables the plugin, but
enabling does not download it. Each person, once per clone, runs:

```sh
claude plugin install gimli@gimli --scope project
```

## Unattended merges in auto mode

`/gimli:merge` merges a `risk:low` or `risk:medium` pull request that adds no ADR without asking when the
[Review stage](lifecycle.md#8-review) allows it. Claude Code's
[auto mode](https://code.claude.com/docs/en/permission-modes.md) blocks by
default the merge of a pull request that no human approved. `/gimli:merge`
then posts `## Merge: waiting` on the pull request, and the owner merges it.
After a merge by hand, ask Claude to close the issue's stage, clean up the
worktree and run `/gimli:retro`; the comment says how.

To let auto mode allow these merges, add a rule to `autoMode.allow`, a list of
rules in natural language, in your own `~/.claude/settings.json`:

```json
{
  "autoMode": {
    "allow": [
      "$defaults",
      "In a repository that uses the Gimli plugin, /gimli:merge may merge a pull request labelled risk:low or risk:medium that adds no ADR and that no human approved, but only with a squash merge pinned to the head commit it reviewed: gh pr merge <pr> --squash --match-head-commit <sha>. This rule allows no other merge."
    ]
  }
}
```

- Keep `"$defaults"` in the list.
- Claude Code reads `autoMode.allow` from `~/.claude/settings.json`, managed
  settings or the `--settings` flag. It does not read it from a project's
  `.claude/settings.json` or `.claude/settings.local.json`
  ([auto mode configuration](https://code.claude.com/docs/en/auto-mode-config.md)).
- Adding the rule is your own choice. Gimli never writes it, and `/gimli:setup`
  does not either.

## Pin, update and see what changed

The pin is the `ref` in `.claude/settings.json`, in the CI and the review
workflow, and in the links to Gimli in the issue and pull request templates. An
update is one setup run and one commit. Everyone on the team also needs the Claude
Code version that the start of this guide names. The setup script of the new release has
to write the files, because each release writes its own workflows and its own Gimli
block in `CLAUDE.md`. Get that release in a folder outside your repository, and run
its script from your repository, with `<new-tag>` the release and `<folder>` a
new folder:

```sh
git clone -q --depth 1 --branch <new-tag> https://github.com/schalkje/Gimli.git <folder>
sh <folder>/scripts/setup.sh --ref <new-tag>
```

On Windows, run them in Git Bash. In the settings setup moves the ref and nothing
else, also in a `.claude/settings.json` that you or `claude plugin marketplace add`
wrote. Commit what it changed; `<folder>` can go. Another run changes nothing.

`/gimli:setup --ref <new-tag>` in Claude Code does the same in releases after
v0.4.1. In v0.4.1 and before, it runs the setup script of the release you
still have, so use the two commands.

The pull request that moves the ref changes the review workflow, so the action
skips its AI review ([AI review](ai-review.md), Workflow changes). That review
is a local `/code-review`, which `/gimli:review` runs.

Then, in each clone, after pulling the change:

```sh
claude plugin marketplace add schalkje/Gimli#<new-tag> --scope project
claude plugin update gimli@gimli --scope project
```

Adding the marketplace again moves it to the new ref; the update then
installs that commit, and takes effect at the next session.
Until then a stage skill says that this clone runs another release than the
settings name, and goes on ([`outdated.sh`](../scripts/README.md#outdatedsh)).
`claude plugin marketplace update gimli` is not enough: it refreshes the
marketplace at the ref recorded when it was added, not at the ref in
`.claude/settings.json`.

To see what changed between two releases, read the release notes of the tags on
[GitHub](https://github.com/schalkje/Gimli/releases), or run
`git log <old-tag>..<new-tag>` in a clone of Gimli.

## What the target workflows do

The CI workflow checks out Gimli at the pinned ref and runs its `trace.sh` on
your `docs/specs` and `scripts/tests`; it passes with a notice while you have
none. The review workflow installs the `code-review` plugin from Gimli at the
pinned ref. What the workflows pin and load is in
[`docs/workflow-dependencies.md`](workflow-dependencies.md).

## Gimli itself

Gimli's repository uses its own plugin in place, not a release. The recommended
way is to start every session on Gimli from the root of the checkout with:

```sh
claude --plugin-dir .
```

This installs nothing and leaves your marketplaces alone, so it works beside a
repository that uses a release of Gimli
([Gimli's ADR 0015](adr/0015-gimli-loads-itself-with-plugin-dir.md)). The flag counts
for one session: without it, the next session does not load the checkout.

The flag loads the plugin from the folder it names, and an edit there takes
effect at the next session. Started in the main checkout, a session runs the
skills and scripts of the main checkout, also while it works on a change in a
worktree. To try a change to the plugin, start a session in the root of that
change's worktree with the same command.

A merge on GitHub leaves the main checkout as it was. Update it after a merge
with `git pull --ff-only` there, then run `/reload-plugins` or start a new
session. When a checkout lacks changes to the skills, agents, scripts or
process documents of `origin/main`, a stage skill says so before it starts and
goes on ([`outdated.sh`](../scripts/README.md#outdatedsh)).

The alternative is a local marketplace, installed once per machine, which needs
no flag:

```sh
claude plugin marketplace add <path of the main checkout> --scope local
claude plugin install gimli@gimli --scope local
```

Use it only when you do not also work on a repository that uses a release of
Gimli. One Claude Code account holds one marketplace named `gimli`, whatever the
scope, so the local marketplace and that repository's `schalkje/Gimli` one
collide, unless you give one side its own `CLAUDE_CONFIG_DIR`.

In Git Bash, a
headless run such as `claude -p "/gimli:plan <n>"` needs `MSYS_NO_PATHCONV=1`.
