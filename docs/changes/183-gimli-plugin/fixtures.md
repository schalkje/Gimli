# Fixture runs: Package Gimli as a Claude Code plugin

Part of the [change folder for #183](design.md).

The four runs the Test stage does by hand, or through a session it drives,
against GitHub and the installed plugin. They are the runs named in
[test-design.md](test-design.md), section "Fixture runs (T11)", and they give
the evidence for AC1, AC2, AC3 and AC5 that no test in `scripts/tests/` can
give. The CLI facts they rest on are in [mechanics.md](mechanics.md). They are
not unit tests and print no `ok` lines; their evidence is the commands, their
output, and links, recorded in the pull request body (see "Evidence").

| Run | AC | What it shows |
|---|---|---|
| 1 | AC1 | The plugin installs into a fresh repository from a commit of this branch and brings `/gimli:refine` to `/gimli:merge`, `/gimli:setup` and the eight agents; its scripts run from the installed copy; the size of that copy |
| 2 | AC3 | `/gimli:setup` writes every item, and a second run changes nothing |
| 3 | AC2 | One `risk:low` issue goes from `/gimli:refine` to `/gimli:merge` in that repository, with no file copied by hand |
| 4 | AC5 | A pin to commit A holds; moving it to a later commit B with `/gimli:setup --ref` and `claude plugin update` moves the installed copy; whether it moves when `version` is unchanged |

The runs build on each other and are done in order, in one scratch
repository. Each run's "Cleanup" says what it leaves for the next; the
section "Cleanup" at the end removes everything, and is done whenever the
sequence stops, after run 4 or after a run that fails.

## What the runs share

- **The scratch repository** is `schalkje/gimli-fixture-183`, a private
  GitHub repository created in run 1 and used by all four runs. Runs 2 and 3
  need a GitHub repository of their own: labels, issues, pull requests and
  Actions. If the name is taken, add a suffix (`-2`) and use it everywhere.
  Its local clone is `$W`, in a fresh temporary folder `$S` outside every
  Gimli checkout: `setup.sh` refuses Gimli's own repository, and a session
  started inside a Gimli checkout would load Gimli's own copy of the plugin.
- **Commit A** is the head of `feature/gimli-plugin` on `origin` when the
  Test stage starts, after Build has pushed every task. It must hold the
  whole change: `skills/`, `agents/`, `setup.sh`, `templates/` and the
  `trace.sh` default folders. Always the full 40-character SHA: a short one
  is not a ref the marketplace source or `actions/checkout` takes.
- **Commits B1 and B2** are made in run 4 on a fixture branch
  `test/fixture-183-update` of `schalkje/Gimli`, started at A. B2 only if
  B1 shows that an update needs a new `version`.
- **The plugin registry** is `$CFG/plugins/` (`installed_plugins.json`,
  `known_marketplaces.json`, `cache/`, `marketplaces/`), where `$CFG` is
  `~/.claude`, or `$CLAUDE_CONFIG_DIR` when prerequisite P3 sets it. Every
  run uses project scope; nothing is installed at user scope, and no other
  plugin is touched.
- **Shell.** Every command is for Git Bash. Shell state does not carry from
  one command to the next in a Claude Code session, so the values live in
  `$S/fixture.env`, and every block below starts with
  `. "$S/fixture.env"` (give `$S` as its literal path).
- **`claude -p` in Git Bash** is run as
  `MSYS_NO_PATHCONV=1 claude -p "<prompt>" <options> --allowedTools ... < /dev/null`:
  without `MSYS_NO_PATHCONV=1` the `/gimli:...` argument is rewritten as a
  path; `--allowedTools` takes every argument after it, so the prompt and the
  other options come first; `< /dev/null` keeps it from waiting for input
  (mechanics.md). `--output-format stream-json --verbose` keeps each tool
  call and its literal result, which is what the evidence quotes, not the
  session's summary of it.
- **Lines of `setup.sh` out of a stream.** The tool result of the
  `setup.sh` call holds its standard output. This prints its item lines in
  order:

  ```sh
  setup_lines() {
    grep '"tool_result"' "$1" | grep 'ruleset protect-main' |
      sed 's/\\n/\n/g' |
      grep -oE '(\.github/[A-Za-z0-9_./-]+|\.claude/settings\.json|CLAUDE\.md|label [a-z:]+|ruleset protect-main): (created|updated|unchanged|skipped|failed)'
  }
  ```

  Put it in `$S/fixture.env` with the values. Read the stream file by eye
  too: the tool result's `is_error` is `false` when `setup.sh` exited 0.

## Prerequisites

Before run 1, and recorded in the pull request as the first lines of the
fixture evidence:

- **P1. Tools.** `claude --version` (2.1.353 or later; record it),
  `git --version`, `gh --version` and `gh auth status`. The `gh` login needs
  the scopes `repo` and `workflow`: run 3 pushes files under
  `.github/workflows/`, which GitHub refuses without `workflow`. Add a
  missing scope with `gh auth refresh -s workflow`. `delete_repo` is needed
  only if the owner chooses to delete the scratch repository (Cleanup C4).
- **P2. Commit A.**

  ```sh
  S=$(mktemp -d); echo "$S"     # note this path; it is $S below
  mkdir -p "$S/evidence"
  A=$(git ls-remote https://github.com/schalkje/Gimli refs/heads/feature/gimli-plugin | cut -f1)
  cat > "$S/fixture.env" <<EOF
  S=$S
  EV=$S/evidence
  W=$S/fixture
  FIX=schalkje/gimli-fixture-183
  A=$A
  CFG=\${CLAUDE_CONFIG_DIR:-\$HOME/.claude}
  EOF
  cat >> "$S/fixture.env" <<'EOF'
  # setup_lines() from "What the runs share", pasted here as it is
  EOF
  ```

  A is 40 hexadecimal characters, and `git log -1 <A>` in the issue's
  worktree shows the last commit Build pushed.
- **P3. The registry has no `gimli`.**

  ```sh
  . "$S/fixture.env"
  claude plugin list > "$EV/p3-plugins-before.txt"
  claude plugin marketplace list > "$EV/p3-marketplaces-before.txt"
  grep -c '"gimli' "$CFG/plugins/known_marketplaces.json" "$CFG/plugins/installed_plugins.json"
  ```

  Both counts must be 0. A marketplace's name is one key in the user's
  `known_marketplaces.json`, whatever scope declared it, so a `gimli`
  already there, such as the local-path marketplace Gimli's own checkout
  adds (design decision 4), cannot sit beside the `schalkje/Gimli` one and
  must not be removed by the cleanup. If either count is not 0: do not touch
  that entry; append the two lines `export CLAUDE_CONFIG_DIR=<S>/claude-config`
  and `CFG=<S>/claude-config` to `$S/fixture.env`, start `claude` once with
  it and log in (`/login`), and repeat P3 in that folder. Record it, and record the clash as a finding
  for `docs/installing.md`: a person who works on Gimli and on a target
  repository has two marketplaces named `gimli`.
- **P4. The scratch name is free.** `gh repo view schalkje/gimli-fixture-183`
  must fail with "Could not resolve".
- **P5. The owner's calls**, asked once and recorded before run 1:
  - the ruleset: not applied (the default; run 2 says what changes if the
    owner wants it);
  - the AI review workflow: no secret and no Claude GitHub App on the
    scratch repository (the default; run 3 says what that means), or both
    set up by the owner;
  - the fixture branch: run 4 pushes `test/fixture-183-update` to
    `schalkje/Gimli`, a public repository, and deletes it at the end;
  - the end of the scratch repository: keep, archive (proposed) or delete
    (Cleanup C4).
- **P6. Record before acting.** Before run 1 creates anything, the Test
  stage says on the pull request which repository and branch it creates,
  and how each is removed (`gh pr comment <pr> --body-file <file>`).

## Run 1: Install into a fresh repository (AC1)

### Steps

1. Create the scratch repository and clone it.

   ```sh
   . "$S/fixture.env"
   gh repo create "$FIX" --private --add-readme \
     --description "Scratch repository for the fixture runs of the Gimli plugin change; see docs/changes/183-gimli-plugin/fixtures.md in schalkje/Gimli"
   gh repo clone "$FIX" "$W"
   cd "$W" && ls -A && git log --oneline | tee "$EV/run1-fresh.txt"
   ```

   It holds `.git` and `README.md` and one commit: none of Gimli's files.

2. Add the marketplace pinned at A and install the plugin, at project scope.
   If `docs/installing.md` at A gives another first-install sequence for a
   new repository, follow it instead and record the difference; the pass
   criteria stay.

   ```sh
   . "$S/fixture.env"; cd "$W"
   claude plugin marketplace add "schalkje/Gimli#$A" --scope project 2>&1 | tee "$EV/run1-marketplace-add.txt"
   claude plugin install gimli@gimli --scope project -y 2>&1 | tee "$EV/run1-install.txt"
   ```

3. Read what the install wrote.

   ```sh
   . "$S/fixture.env"; cd "$W"
   claude plugin list | tee "$EV/run1-list.txt"
   claude plugin list --json > "$EV/run1-list.json"
   grep -A14 '"gimli@gimli"' "$CFG/plugins/installed_plugins.json" | tee "$EV/run1-installed.txt"
   grep -A10 '"gimli"' "$CFG/plugins/known_marketplaces.json" | tee "$EV/run1-known.txt"
   cat .claude/settings.json | tee "$EV/run1-settings.json"
   git status --porcelain | tee "$EV/run1-status.txt"
   ```

   Note the `installPath` of the `gimli@gimli` entry as `IP` and the
   `installLocation` of the `gimli` marketplace as `ML`, and append both to
   `$S/fixture.env`. On Windows the JSON holds them with doubled
   backslashes; write them with forward slashes (`C:/Users/...`).

4. Compare the settings the CLI wrote with the ones `setup.sh` would write.
   This predicts the `.claude/settings.json` line of runs 2 and 4.

   ```sh
   . "$S/fixture.env"; cd "$W"
   sed "s|__GIMLI_REF__|$A|g" "$IP/templates/settings.json" | tr -d '\r' > "$S/setup-settings.json"
   tr -d '\r' < .claude/settings.json | diff "$S/setup-settings.json" - | tee "$EV/run1-settings-diff.txt"
   ```

   - No difference: `setup.sh` takes the file as its own; run 2 reports it
     `unchanged` and run 4 `updated`.
   - A difference, the file holding `extraKnownMarketplaces` with source
     `github`, repo `schalkje/Gimli`, ref A and `"gimli@gimli": true`: run 2
     reports it `unchanged` (only checked), and run 4's `--ref` reports it
     `failed`. That is a finding against AC5: a repository set up the way
     the docs say cannot move its pin with `/gimli:setup --ref`.
   - Any of those entries missing (for example no `ref`): run 2 reports it
     `failed`. That is a finding against AC3.

5. List what the plugin brings.

   ```sh
   . "$S/fixture.env"; cd "$W"
   claude plugin details gimli@gimli | tee "$EV/run1-details.txt"
   ```

6. Run a skill that executes a `${CLAUDE_PLUGIN_ROOT}` script, without
   writing anything: `/gimli:setup` with a ref `setup.sh` refuses before any
   write and before calling `gh`.

   ```sh
   . "$S/fixture.env"; cd "$W"
   MSYS_NO_PATHCONV=1 claude -p "/gimli:setup --ref bad:ref" --output-format stream-json --verbose \
     --allowedTools "Bash(sh *setup.sh*)" < /dev/null > "$EV/run1-skill-run.jsonl"
   grep -o '"command":"[^"]*setup.sh[^"]*"' "$EV/run1-skill-run.jsonl"
   grep -o "invalid ref[^\"]*" "$EV/run1-skill-run.jsonl"
   git status --porcelain | diff "$EV/run1-status.txt" -
   gh label list --repo "$FIX" --limit 100
   ```

   If the session declines to run `setup.sh` with that ref, run it again
   with the prompt `/gimli:setup --ref bad:ref (pass the ref to setup.sh as
   given)` and record both.

7. Measure the installed copy.

   ```sh
   . "$S/fixture.env"
   du -sk "$IP" "$CFG/plugins/cache/gimli" "$ML" | tee "$EV/run1-size.txt"
   ls -A "$IP" | tee -a "$EV/run1-size.txt"
   find "$IP" -path '*/.claude/worktrees' -print | tee -a "$EV/run1-size.txt"
   ```

### What it must show

- Step 1: the repository has none of the skills, agents, scripts or process
  docs.
- Step 3: `claude plugin list` shows `gimli@gimli`, scope `project`, enabled,
  version `0.1.0`. The installed entry, or the marketplace clone
  (`git -C "$ML" rev-parse HEAD`), is at commit A; record which field shows
  it. `.claude/settings.json` pins `schalkje/Gimli` at A and enables
  `gimli@gimli`. `git status --porcelain` shows `.claude/` and nothing else.
- Step 5: the skills `refine`, `plan`, `build`, `test`, `evidence`, `assess`,
  `review`, `merge` and `setup`, which a session invokes as `/gimli:refine`
  to `/gimli:merge` and `/gimli:setup`; no skill `_shared`; the agents
  `gimli:design`, `gimli:docs`, `gimli:implement`, `gimli:review`,
  `gimli:spec`, `gimli:test-design`, `gimli:test-e2e` and `gimli:test-unit`.
- Step 6: the Bash call is `sh "<IP>/scripts/setup.sh" --ref bad:ref` (or
  with `--ref` quoted), an absolute path into the installed copy, not
  `scripts/setup.sh` relative to `$W`. Its result holds
  `setup.sh: invalid ref 'bad:ref'` and exit status 2. Nothing in `$W`
  changed, and the scratch repository has only GitHub's default labels.
- Step 7: the size is recorded (the design expects about 4 MB for the copy);
  there is no `.claude/worktrees/` in it. A size far above that is recorded
  as a finding for `docs/installing.md`, not a failure.

### Capture

`$EV/run1-*`: the fresh listing, the marketplace and install output, the
list, the installed and marketplace entries, the settings and their diff,
the details, the Bash command and result of step 6, and the sizes. Replace
the home folder in pasted paths with `~`.

### Cleanup

None yet: runs 2 to 4 use this install. If the sequence stops here, do the
section "Cleanup".

### Results

| Run | Date | Result | Evidence |
|---|---|---|---|
| 1 | | | |

## Run 2: Setup twice (AC3)

In `$W` as run 1 left it. Without `--ruleset`, as P5 decided. If the owner
asks for the ruleset, it needs admin rights on the scratch repository; the
first run then reports `ruleset protect-main: created` and the second
`updated`, since `protect-main.sh` always writes (test-design.md,
"Where the spec is ambiguous", item 3), and the second run is not "no
change" for that one item.

### Steps

1. Take the state before.

   ```sh
   . "$S/fixture.env"; cd "$W"
   git status --porcelain > "$EV/run2-status-0.txt"
   gh label list --repo "$FIX" --limit 100 --json name --jq '.[].name' | sort > "$EV/run2-labels-0.txt"
   ```

2. Run setup the first time. The ref is A: the default, `v0.1.0`, is not
   tagged until after the merge (design decision 5).

   ```sh
   . "$S/fixture.env"; cd "$W"
   MSYS_NO_PATHCONV=1 claude -p "/gimli:setup --ref $A" --output-format stream-json --verbose \
     --allowedTools "Bash(sh *setup.sh*)" "Read" < /dev/null > "$EV/run2-setup-1.jsonl"
   setup_lines "$EV/run2-setup-1.jsonl" | tee "$EV/run2-setup-1.txt"
   ```

3. Take the state after the first run.

   ```sh
   . "$S/fixture.env"; cd "$W"
   git status --porcelain > "$EV/run2-status-1.txt"
   find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while read -r f; do cksum "$f"; done > "$EV/run2-cksum-1.txt"
   gh label list --repo "$FIX" --limit 100 --json name --jq '.[].name' | sort > "$EV/run2-labels-1.txt"
   grep -n "$A" .github/workflows/ci.yml .claude/settings.json
   ```

4. Run setup the second time and take the state again.

   ```sh
   . "$S/fixture.env"; cd "$W"
   MSYS_NO_PATHCONV=1 claude -p "/gimli:setup --ref $A" --output-format stream-json --verbose \
     --allowedTools "Bash(sh *setup.sh*)" "Read" < /dev/null > "$EV/run2-setup-2.jsonl"
   setup_lines "$EV/run2-setup-2.jsonl" | tee "$EV/run2-setup-2.txt"
   git status --porcelain > "$EV/run2-status-2.txt"
   find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while read -r f; do cksum "$f"; done > "$EV/run2-cksum-2.txt"
   gh label list --repo "$FIX" --limit 100 --json name --jq '.[].name' | sort > "$EV/run2-labels-2.txt"
   diff "$EV/run2-status-1.txt" "$EV/run2-status-2.txt" && diff "$EV/run2-cksum-1.txt" "$EV/run2-cksum-2.txt" && diff "$EV/run2-labels-1.txt" "$EV/run2-labels-2.txt" && echo "no change"
   ```

### What it must show

- First run, 22 lines, status 0 (`is_error` false), in this order:
  `.github/ISSUE_TEMPLATE/config.yml`, `.github/ISSUE_TEMPLATE/work-item.yml`,
  `.github/PULL_REQUEST_TEMPLATE.md`, `.github/workflows/ci.yml`,
  `.github/workflows/claude-code-review.yml`, `.github/workflows/claude.yml`
  and the 13 labels `stage:refine` to `stage:merge`, `risk:low` to
  `risk:critical` and `lesson`, each `created`; `.claude/settings.json`
  `unchanged` (run 1 wrote it; `created` if run 1's install wrote its
  settings elsewhere, `failed` is a finding, see run 1 step 4);
  `CLAUDE.md` `created`; `ruleset protect-main: skipped`. That is 20 or 21
  `created`; test-design.md counted 21 for a repository with no settings,
  which a repository that installed the plugin first does not have.
- After the first run: `run2-labels-1.txt` holds the 13 labels and GitHub's
  defaults; `ci.yml` checks out Gimli at `ref: "<A>"` and the settings pin
  A; `CLAUDE.md` holds the block between `<!-- gimli:begin -->` and
  `<!-- gimli:end -->`.
- Second run: 22 lines, every item `unchanged` and the ruleset `skipped`,
  status 0. The `git status --porcelain` output, the `cksum` listing of the
  working tree and the label list are the same after both runs: the step 4
  diffs print `no change`.

### Capture

`$EV/run2-*`: both streams, both sets of item lines, the label lists, the
three diffs' result, and the `grep` of the pinned ref.

### Cleanup

None yet: run 3 commits these files. If the sequence stops here, do the
section "Cleanup".

### Results

| Run | Date | Result | Evidence |
|---|---|---|---|
| 2 | | | |

## Run 3: One issue through every stage (AC2)

In `$W` as run 2 left it. The issue's own change adds a spec and a test, so
the CI that `setup.sh` wrote runs `trace.sh` on something: with no
`docs/specs/` or `scripts/tests/`, the template's job prints a notice and
passes without running `trace.sh` (it never reaches the exit 2 of
TRACE-5.3). The push of step 1 shows that notice path, and the pull request
of step 4 shows the traced path.

### Steps

1. Commit the setup output to `main`. No ruleset protects the scratch's
   `main` (P5), so it is pushed directly; this commit holds only what the
   install and `/gimli:setup` wrote.

   ```sh
   . "$S/fixture.env"; cd "$W"
   git status --porcelain       # only .claude/, .github/ and CLAUDE.md
   printf '\n## Testing\n\n- `for t in scripts/tests/*_test.sh; do sh "$t" || exit 1; done`\n\n## Conventions\n\n- Branch names: `<type>/<short-description>`.\n' >> CLAUDE.md
   git add -A && git commit -m "Set up Gimli with /gimli:setup" && git push origin main
   gh run list --repo "$FIX" --workflow ci.yml --branch main --limit 1 --json databaseId,url
   gh run watch <run-id> --repo "$FIX" --exit-status
   gh run view <run-id> --repo "$FIX" --log | grep -m3 "nothing to trace"
   ```

   The run is green on all three systems, each with the notice
   `No docs/specs or scripts/tests folder yet; nothing to trace.`

2. Make sure the local review can run. `/gimli:review` falls back to
   Claude Code's own `/code-review` when the workflow's review does not
   count. Check first that it resolves in a session in `$W`; install
   `code-review@gimli` only if it does not, and then expect it to skip a pull
   request Claude has already commented on (its `commands/code-review.md`).

   ```sh
   . "$S/fixture.env"; cd "$W"
   claude plugin list | grep -n "code-review"
   ```

   If no `code-review` plugin is enabled here, install the one Gimli's
   marketplace serves, at local scope so that `.claude/settings.json` stays
   as setup wrote it, and record it as a step outside setup (a finding for
   `docs/installing.md`):

   ```sh
   claude plugin install code-review@gimli --scope local -y
   ```

3. Open the issue with the work item template's sections and the
   `stage:refine` label the template gives. Write the body to
   `$S/issue.md`:

   ```markdown
   ### Goal

   A greeting script, so the repository has one behaviour with a spec and a test.

   ### Scope

   In: `scripts/greet.sh`, its spec and its test. Out: anything else.

   ### Requirements

   - `scripts/greet.sh <name>` prints `Hello, <name>!` and exits 0.
   - Without a name it prints a usage line on standard error and exits 2.

   ### Acceptance criteria

   - [ ] AC1: `docs/specs/greeting/spec.md` has requirement GREET-1 with scenarios GREET-1.1 (a name) and GREET-1.2 (no name).
   - [ ] AC2: `scripts/tests/greet_test.sh` checks both and prints `ok GREET-1.1: ...` and `ok GREET-1.2: ...` lines.
   - [ ] AC3: CI is green and `trace.sh` reports GREET-1.1 and GREET-1.2 as tested.

   ### Technical considerations

   POSIX sh, as Gimli's scripts.

   ### Expected test evidence

   The CI run of the pull request with the trace output.

   ### Preliminary risk tier

   risk:low: a new script in a scratch repository, used by nothing.
   ```

   ```sh
   . "$S/fixture.env"; cd "$W"
   gh issue create --repo "$FIX" --title "[Work item]: Add a greeting script" --label stage:refine --body-file "$S/issue.md"
   ```

   Note its number as `N`.

4. Take it through every stage in one interactive session, started in `$W`:

   ```sh
   . "$S/fixture.env"; cd "$W" && claude
   ```

   and in the session, `/gimli:refine <N>`. Refine moves the stage only in an
   interactive session, so this run is not `claude -p`. Then:

   - Answer each question from the issue's intent, in a word or a line, and
     confirm the refined body.
   - Let each skill hand on to the next (`/gimli:plan`, `/gimli:build`,
     `/gimli:test`, `/gimli:evidence`, `/gimli:assess`, `/gimli:review`,
     `/gimli:merge`). If a stage ends without handing on and does not say
     that it stops by design, start the next one by its name with `<N>` and
     record it as a finding.
   - Accept permission prompts for work in `$W`, its worktrees under
     `.claude/worktrees/` and `gh` on the scratch repository; refuse and
     record any prompt for a path outside them, or any tool call against
     `schalkje/Gimli`.
   - Edit no file in `$W` by hand and run no `gh` command for the session.
     If a stage cannot go on, record where and why; the run fails at that
     point.
   - The review workflow. Without the secret and the Claude GitHub App (P5),
     the `claude-code-review.yml` run that marking the pull request ready
     starts fails: the action stops saying `CLAUDE_CODE_OAUTH_TOKEN` or
     `ANTHROPIC_API_KEY` is required, or that the app is not installed.
     `/gimli:review` must then name that cause with the run's link in its
     `## AI review` comment and do round 1 as the local review
     (`docs/ai-review.md`, "A failed run"). If the owner set up the secret
     and the app, the workflow's review is round 1 instead.
   - If Assess lands on `risk:medium` or higher, `/gimli:merge` asks the
     owner: the owner decides, and the run records that the issue was not
     `risk:low`.

   End the session with `/exit` once Merge has reported.

5. Collect the evidence.

   ```sh
   . "$S/fixture.env"; cd "$W"
   gh issue view <N> --repo "$FIX" --json url,state,labels,closedAt | tee "$EV/run3-issue.json"
   gh api "repos/$FIX/issues/<N>/comments" --paginate \
     --jq '.[] | select(.body | test("^(Stage|Risk):")) | "\(.html_url) \(.body | split("\n")[0])"' | tee "$EV/run3-stage-comments.txt"
   gh pr list --repo "$FIX" --state merged --json number,url,title,mergeCommit | tee "$EV/run3-pr.json"
   gh api "repos/$FIX/commits/<merge sha>" --jq '.parents | length'
   gh run list --repo "$FIX" --workflow ci.yml --json databaseId,event,headBranch,conclusion,url | tee "$EV/run3-ci.json"
   gh run view <pr ci run-id> --repo "$FIX" --log > "$EV/run3-ci-log.txt"
   grep -m3 "$A" "$EV/run3-ci-log.txt"; grep -E "GREET-1\.[12]" "$EV/run3-ci-log.txt"
   gh run list --repo "$FIX" --workflow claude-code-review.yml --json databaseId,conclusion,url | tee "$EV/run3-review-runs.json"
   git status --porcelain | tee "$EV/run3-main-status.txt"
   ```

### What it must show

- The issue has a `Stage:` comment for every move, in order:
  `refine → plan`, `plan → build`, `build → test`, `test → evidence`,
  `evidence → assess`, `assess → review`, `review → merge`, and
  `merge → close`, and a `Risk:` comment from Assess with `risk:low`.
- `/gimli:build` opened the pull request, which says `Closes #<N>`.
- CI ran green on the pull request on all three systems. Its log shows the
  second checkout of `schalkje/Gimli` at A into `.gimli/` and the output of
  `.gimli/scripts/trace.sh` with GREET-1.1 and GREET-1.2 tested: Gimli's
  `trace.sh` on the scratch's own specs and tests (TRACE-5.7).
- The pull request was squash-merged by `/gimli:merge` without a question
  (one parent), and the issue is closed with no `stage:*` label.
- The review is recorded: the workflow's review, or the failed run named
  with its link and the local review's findings or its "No issues found"
  summary. A `## Review: blocked` because no local review could run is a
  failure of AC2.
- No file was copied by hand: every commit on the scratch's `main` is the
  setup commit of step 1 or the squash merge.
- Recorded, pass or not: whether `git status` in `$W` lists
  `.claude/worktrees/` as untracked. `setup.sh` writes no `.gitignore`, and
  a stage that stages everything in the main checkout would pick the
  worktrees up; if it does, that is a finding for Build.

### Capture

The links to the issue, each `Stage:` and `Risk:` comment, the pull request,
the CI runs (the push of step 1 and the pull request's), the review run and
the merge commit; the lines of the CI log that show A and GREET-1.1 and
GREET-1.2; the `## AI review` comment's link. The scratch repository is
private, so the links open only for those with access to it: the pull
request body carries the key lines as text as well.

### Cleanup

None yet: run 4 uses the install and the setup files. If the sequence stops
here, do the section "Cleanup".

### Results

| Run | Date | Result | Evidence |
|---|---|---|---|
| 3 | | | |

## Run 4: Pin and update (AC5)

In `$W` as run 3 left it, on `main`, the install pinned at A. Commit B1 is
the trial break's other side: it exists on GitHub, newer than A, while the
pin must keep the install at A.

### Steps

1. Make B1 on the fixture branch: one line added to a skill, `version`
   unchanged.

   ```sh
   . "$S/fixture.env"
   gh repo clone schalkje/Gimli "$S/gimli-b" -- --quiet
   cd "$S/gimli-b" && git switch -c test/fixture-183-update "$A"
   printf '\nFixture marker B1 of the plugin change, run 4.\n' >> skills/setup/SKILL.md
   git commit -am "Fixture B1: mark the setup skill (delete after the fixture run)"
   git push origin test/fixture-183-update
   echo "B1=$(git rev-parse HEAD)" >> "$S/fixture.env"
   ```

   The commit message names no issue number, so it adds nothing to an
   issue's timeline.

2. Show the pin holds (the trial break). Refresh first, as a user would,
   and update with the ref still at A.

   ```sh
   . "$S/fixture.env"; cd "$W"
   git ls-remote https://github.com/schalkje/Gimli refs/heads/test/fixture-183-update   # B1
   claude plugin marketplace update gimli 2>&1 | tee "$EV/run4-refresh-at-A.txt"
   claude plugin update gimli@gimli --scope project -y 2>&1 | tee -a "$EV/run4-refresh-at-A.txt"
   grep -A14 '"gimli@gimli"' "$CFG/plugins/installed_plugins.json" | tee "$EV/run4-installed-before.txt"
   git -C "$ML" rev-parse HEAD
   grep -c "Fixture marker B1" "$IP/skills/setup/SKILL.md"
   ```

3. Move the pin to B1 with setup.

   ```sh
   . "$S/fixture.env"; cd "$W"
   MSYS_NO_PATHCONV=1 claude -p "/gimli:setup --ref $B1" --output-format stream-json --verbose \
     --allowedTools "Bash(sh *setup.sh*)" "Read" < /dev/null > "$EV/run4-setup.jsonl"
   setup_lines "$EV/run4-setup.jsonl" | tee "$EV/run4-setup.txt"
   git diff --stat; git diff | tee "$EV/run4-diff.txt"
   ```

4. Update the marketplace and the plugin, the two commands the docs give.
   The first Test run used `claude plugin marketplace update gimli` here,
   which kept the ref recorded at `marketplace add` (A); that returned the
   issue to Build, which changed the documented command to this one.

   ```sh
   . "$S/fixture.env"; cd "$W"
   claude plugin marketplace add "schalkje/Gimli#$B1" --scope project 2>&1 | tee "$EV/run4-marketplace-update.txt"
   grep -A10 '"gimli"' "$CFG/plugins/known_marketplaces.json" | tee "$EV/run4-known-after.txt"
   git -C "$ML" rev-parse HEAD
   claude plugin update gimli@gimli --scope project -y 2>&1 | tee "$EV/run4-update.txt"
   claude plugin list | tee "$EV/run4-list-after.txt"
   grep -A14 '"gimli@gimli"' "$CFG/plugins/installed_plugins.json" | tee "$EV/run4-installed-after.txt"
   ```

   Take the `installPath` after the update as `IP2` (it may equal `IP`) and:

   ```sh
   grep -c "Fixture marker B1" "<IP2>/skills/setup/SKILL.md"
   ```

5. Only if step 4 left the install at A: B2 raises the version.

   ```sh
   . "$S/fixture.env"; cd "$S/gimli-b"
   sed -i 's/"version": "0.1.0"/"version": "0.1.1"/' .claude-plugin/plugin.json
   sed -i 's/Fixture marker B1/Fixture marker B2/' skills/setup/SKILL.md
   git commit -am "Fixture B2: raise the version (delete after the fixture run)"
   git push origin test/fixture-183-update
   echo "B2=$(git rev-parse HEAD)" >> "$S/fixture.env"
   ```

   Then repeat steps 3 and 4 with `$B2` and the marker `B2`, into files named
   `run4b-*`.

### What it must show

- Step 2 (trial break): with B1 on GitHub, the refresh and the update leave
  the install at A: the installed entry or the marketplace clone shows A,
  and the marker count is 0. If the install moved to B1 here, the pin does
  not hold: AC5 fails, and steps 3 to 5 prove nothing.
- Step 3: `.github/workflows/ci.yml: updated` and
  `.claude/settings.json: updated`, every other item `unchanged`, the
  ruleset `skipped`, status 0 (INSTALL-3.2); the diff changes only the ref
  line of each of those two files, from A to B1. A `.claude/settings.json:
  failed` is the finding run 1 step 4 predicts; record the entries setup
  printed, and for the rest of this run only, bring the file to setup's
  text for B1 by hand, saying so in the evidence.
- Step 4: the marketplace clone moves to B1; after the update the installed
  entry shows B1, the marker count in the installed copy is 1, and
  `claude plugin list` shows the plugin enabled.
- What the run records, either way: whether `claude plugin update` moved to
  B1 with `version` unchanged. If it did not, and moved to B2 in step 5, the
  update needs a new `version`: a release must raise `version` in
  `plugin.json` (it does under design decision 5, where a tag matches the
  version), and `docs/releasing.md` and `docs/installing.md` must say that a
  pin to a commit or a branch does not update without one. If it moved to
  neither, AC5 fails.

### Capture

`$EV/run4-*` (and `run4b-*`): the branch tip, the refresh at A, the
installed entry and the marker count before, setup's lines and diff, the
outputs of `claude plugin marketplace update gimli` and
`claude plugin update gimli@gimli`, the installed entry and the marker count
after, and the version finding in one sentence.

### Cleanup

The section "Cleanup", now.

### Results

| Run | Date | Result | Evidence |
|---|---|---|---|
| 4 | | | |

## Cleanup

Done after run 4, or as soon as the sequence stops. Record the output of
each step.

- **C1. Uninstall,** from `$W`, at the scopes used:

  ```sh
  . "$S/fixture.env"; cd "$W"
  claude plugin uninstall gimli@gimli --scope project
  claude plugin uninstall code-review@gimli --scope local    # only if run 3 step 2 installed it
  claude plugin marketplace remove gimli --scope project
  ```

- **C2. Confirm nothing of `gimli` is left** in the registry, and nothing
  else changed:

  ```sh
  . "$S/fixture.env"
  claude plugin list > "$EV/c2-plugins-after.txt"; claude plugin marketplace list > "$EV/c2-marketplaces-after.txt"
  diff "$EV/p3-plugins-before.txt" "$EV/c2-plugins-after.txt"
  diff "$EV/p3-marketplaces-before.txt" "$EV/c2-marketplaces-after.txt"
  grep -c '"gimli' "$CFG/plugins/known_marketplaces.json" "$CFG/plugins/installed_plugins.json"
  ls -d "$CFG/plugins/cache/gimli" "$CFG/plugins/marketplaces/gimli" 2>&1
  ls "$CFG/plugins/data" 2>/dev/null | grep -i gimli
  ```

  Both diffs are empty and both counts 0. A folder left under `cache/gimli`,
  `marketplaces/gimli` or `data/` is recorded as what the uninstall leaves,
  and removed by its exact path only when both counts are 0. Nothing else
  under `$CFG` is changed.
- **C3. Delete the fixture branch** once the evidence is in the pull request:

  ```sh
  . "$S/fixture.env"; cd "$S/gimli-b"
  git push origin --delete test/fixture-183-update
  git ls-remote https://github.com/schalkje/Gimli refs/heads/test/fixture-183-update   # prints nothing
  ```

  B1 and B2 then belong to no branch; links to them may stop working, so
  the evidence quotes the lines, not only the links.
- **C4. The scratch repository: the owner's call** (P5), made only after
  every link is in the pull request:
  - keep it as it is;
  - archive it, proposed: the links keep working, read only:
    `gh repo archive schalkje/gimli-fixture-183 --yes`;
  - delete it: `gh auth refresh -s delete_repo`, then
    `gh repo delete schalkje/gimli-fixture-183 --yes`. That removes the issue,
    the comments, the pull request and the runs, so every link in the
    evidence breaks; the quoted text is all that remains.

  Its committed `ci.yml` pins A, a commit of a branch that is deleted after
  the merge, so a later CI run there may fail to check Gimli out. That does
  not matter for an archived repository.
- **C5. Local files.** `rm -rf "$S"` once the evidence is in the pull
  request. It removes the clones, the evidence files and, if P3 set it, the
  separate `CLAUDE_CONFIG_DIR`.
- **C6. Processes.** The interactive session of run 3 ended with `/exit`;
  every other `claude` and `gh` call ended on its own. None is left running.

## Evidence

The Test stage puts the evidence in the pull request body, in the section
the template has for it, one block per run, written to a file and passed
with `gh pr edit <pr> --body-file <file>` (long text in a quoted argument is
cut off):

- the prerequisites: `claude --version`, the `gh` scopes, A, and whether P3
  set `CLAUDE_CONFIG_DIR`;
- run 1: the install commands and their output, the `gimli@gimli` lines of
  `claude plugin list`, the skills and agents of `claude plugin details`,
  the settings the CLI wrote and their diff with setup's, the step 6 Bash
  command and result, the cache size;
- run 2: both runs' item lines and the `no change` result;
- run 3: the links listed under its Capture, with the CI lines quoted;
- run 4: the trial break's lines, setup's lines, the two update commands'
  output, the after lines, and the version finding;
- cleanup: the C2 result, the C3 deletion, and the owner's call for C4.

Paths under the home folder are written with `~`. Each run's Results table
above is filled with the date, `pass` or `fail` and a pointer to its block
or its links. A failed run is a finding returned to Build with the run's
evidence, as the Test stage says; it is not adapted around.

## Settled here

Where these procedures depart from, or add to, test-design.md:

1. **Run 1's settings come from the CLI.** `claude plugin marketplace add
   --scope project` and `claude plugin install --scope project` write
   `.claude/settings.json` before setup runs, so run 2 counts 20 `created`
   and the settings `unchanged`, not 21 `created`. INSTALL-2.1's 21 items on
   a repository with no settings are covered by `setup_test.sh`. Run 1 step
   4 records whether setup takes the CLI's file as its own, which decides
   whether run 4 can move the pin.
2. **The script check of run 1** is `/gimli:setup --ref bad:ref`, a skill
   run whose script refuses before any write, so the repository stays fresh
   for run 2.
3. **Run 3's spec and test come from the issue's own change.** The setup
   commit has none, and its CI run shows the notice path; the pull request's
   CI run shows `trace.sh` on the scratch's specs and tests.
4. **The pins are commits, not tags.** No `v0.1.0` exists before the merge,
   so every ref is a full SHA: A on `feature/gimli-plugin`, B1 and B2 on a
   fixture branch. B1 keeps `version` at `0.1.0`; B2 raises it only if B1
   does not update.
5. **The local review needs a `code-review` skill**, which `setup.sh` does
   not provide. Run 3 installs `code-review@gimli` at local scope if none is
   enabled, and records it.
