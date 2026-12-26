# Shared skill preamble

This file is read, not loaded as a skill, so `${CLAUDE_PLUGIN_ROOT}` in it
is not filled in. Read it as the plugin root: the folder two levels above this
file, which the citing skill names in its own `${CLAUDE_PLUGIN_ROOT}` paths.
Write that path out in every command you run from here.

Every lifecycle stage skill starts by following this file. The skill that
cites it supplies three things: the **expected stage** label, the **writes**
a non-interactive run may make (for most skills, a list of comment headings),
and the rest of its own procedure.
Everything here is about the lifecycle contract (`${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`, the
`stage:*` labels, `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh`, `${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh`); nothing here is
specific to one repository.

Sections 1 to 4 and 6 apply to every skill. Section 5, "The change's worktree",
applies when the skill cites it, with the branch it needs.

## 1. Arguments

- The issue number is the **first word** of the skill's arguments with any
  leading `#` removed. Ignore everything after it.
- If that is not a plain number, say so and stop.
- Never pass the raw arguments to a command; pass only the parsed number.

## 2. Session mode

Decide now, before reading anything, whether this session is:

- **interactive**: you can use `AskUserQuestion`, or the user can reply; or
- **non-interactive**: a `claude -p` run, a hook, a scheduled run, or any
  session with no way to ask and wait for an answer.

In a non-interactive session a run makes only the writes its skill declares
for that mode, and nothing else. Anything the skill does not declare,
including editing the issue body, posting a confirmed artifact, changing a
label, moving the stage, or pushing, is forbidden in that mode. When unsure
which mode applies, treat the session as non-interactive.

Temporary files, such as a comment body to pass with `--body-file`, go in the
session's scratchpad directory when one is given, otherwise in the system
temporary directory. Never write them inside the repository.

## 3. Stage check

Read the issue:

```sh
gh issue view <n> --json title,body,state,labels,comments
```

- The stage is the `stage:*` label in the output. If it is not the expected
  stage, or the issue is closed, say which condition failed and stop. Only
  continue if the user explicitly tells you to.
- Read every comment before acting. `Stage:` transition comments from
  `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` and `Risk:` comments from `${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh` carry the
  notes that explain how the issue got here. Comments headed by one of the
  skill's own headings are earlier runs of the skill; the skill says what to
  do with each kind.

## 4. Duplicate guard

A non-interactive run is often repeated, by a schedule or a retry, against an
issue nobody has touched. Before posting a comment under heading `H`:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/guard.sh" <n> "<H>"
```

- **Exit 0:** post.
- **Exit 1:** nothing has changed since the skill last spoke. Post nothing,
  and quote the script's `skip:` line in your report; it names the existing
  comment and the timestamps compared.
- **Any other status:** post nothing and report the error.

The guard is by heading and timestamp, not by content: a regenerated comment
rarely matches the previous one word for word, so comparing text would not
stop the duplicate. Any newer comment, a body edit, or an edit to the guarded
comment re-arms the skill. A title or label change alone does not. The exact
rule is in `${CLAUDE_PLUGIN_ROOT}/scripts/README.md`, section `guard.sh`.

## 5. The change's worktree

A skill that works on a change branch locally does so in the one worktree
that holds that branch, never in the checkout the session started in. Each
change has its own worktree, so parallel sessions on different changes do
not get in each other's way. The skill gives the branch, `<branch>`; this
section finds or adds its worktree, `<path>`, and moves the run there.

1. Fetch, then list the worktrees:

   ```sh
   git fetch origin
   git worktree list --porcelain
   ```

2. **A worktree holds the branch:** the entry whose `branch` line is
   `refs/heads/<branch>`. Its `worktree` line is `<path>`, wherever it is.
   Use it and add no other. This may be the checkout the session started
   in, when that checkout has the branch: use it as it is. An entry that
   also has a `prunable` line has lost its folder: run `git worktree prune`
   and list again.
3. **No worktree holds it:** `<path>` is `.claude/worktrees/<name>` under the
   main worktree's root, where `<name>` is `<branch>` with every `/`
   replaced by `-` (`feature/x` gives `feature-x`). The root is the parent
   of the directory this prints, the same from any worktree:

   ```sh
   git rev-parse --path-format=absolute --git-common-dir
   ```

   If `<branch>` exists locally or on `origin`
   (`git show-ref --verify refs/heads/<branch>` or
   `refs/remotes/origin/<branch>`), add a worktree for it. With no local
   branch, git makes one that tracks `origin/<branch>`; that is not a new
   branch.

   ```sh
   git worktree add <path> <branch>
   ```

   Otherwise create the branch from `origin/main`, never from local `main`
   or the current `HEAD`. `--no-track` keeps git from making `origin/main`
   the new branch's upstream; the branch gets its own upstream at its first
   `git push -u origin <branch>`:

   ```sh
   git worktree add --no-track -b <branch> <path> origin/main
   ```

4. In `<path>`, if the branch has an upstream
   (`git rev-parse --abbrev-ref @{u}` succeeds), bring it up to date:

   ```sh
   git pull --ff-only
   ```

   If that fails, the branch has diverged from the remote: stop and say so.
   Do not merge, rebase or reset. A branch without an upstream is not
   pulled.

From here on every command of the skill runs in the worktree: `cd <path>` in
the shell (when the shell does not keep its working directory between
commands, start each with `cd <path> &&`), and absolute paths under `<path>`
for the file tools. A session already in `<path>` stays there; the steps
above find its worktree and add nothing. Use plain `git worktree`, not
Claude Code's `EnterWorktree` tool, so the same steps work in a
non-interactive run.

The skill's own checks run after this section, in `<path>`: the refusal of a
dirty working tree (`git status --porcelain`) and any comparison of
`git rev-parse HEAD` with the pull request's `headRefOid`. The state of the
checkout the session started in does not matter, and it is never changed:
no skill checks out or switches a branch in it, or in any other checkout.

Local `main` is not updated here. Skills branch from and compare with
`origin/main` after `git fetch origin`. `/gimli:merge` removes a worktree after
a merge it made when nothing can be lost; otherwise it is removed by hand, as
`${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md`, section "Parallel sessions and worktrees",
describes.

## 6. No accidental trigger

Nothing a skill writes to GitHub (a comment, a stage or risk note, a commit
message, an issue or pull request body) contains the at-sign followed by the
word claude, in any case, even inside backticks or a longer word. Any comment
containing that text, from the owner, a member or a collaborator, starts the
`claude.yml` workflow, which answers Claude's mention. The exception is a
deliberate invocation the user asked for in this session. Write "Claude" or
"the AI review" instead.

Before every write, check the body file, note or commit message with
`grep -inE '@+claude' <file>`; the `+` keeps the pattern itself from being the
trigger text. A hit means rewrite it. `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` and `${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh`
refuse such a note with exit 2 (STAGE-10) as a backstop: rewrite the note and
run again.
