# Test design: Package Gimli as a Claude Code plugin

Part of the [change folder for #183](design.md).

The cases the tests of this change must cover, written before the tests so
that whoever writes them, and whoever writes the code, work from the same
list. They cover the scenarios the [installation](specs/installation/delta.md)
and [traceability](specs/traceability/delta.md) deltas add: INSTALL-1.1 to
INSTALL-4.2 and TRACE-5.7 and TRACE-5.8. TRACE-5's requirement text changes
too; its scenarios TRACE-5.1 to TRACE-5.6 keep their cases, except that
TRACE-5.4 c must be rewritten (see "trace_test.sh"). The stage-skills and
task-routing deltas rename names in about 70 scenarios without changing their
behaviour; they get no new cases, only the test changes under "Renamed
scenarios".

## Shared fixtures and conventions

### Which test covers what

| Test file | Task | Scenarios | How |
|---|---|---|---|
| `scripts/tests/plugin_test.sh` (new) | T8 | INSTALL-1.1 to INSTALL-1.5, INSTALL-4.1, INSTALL-4.2 | Checkers run on the repository root, then on fixture roots |
| `scripts/tests/setup_test.sh` (new) | T10 | INSTALL-2.1 to INSTALL-2.5, INSTALL-3.1, INSTALL-3.2 | `setup.sh` in throwaway git repositories, with `gh` and `claude` stubs |
| `scripts/tests/trace_test.sh` | T9 | TRACE-5.7, TRACE-5.8, and TRACE-5.4 c rewritten | Copies of `trace.sh` in fixture repositories |
| `scripts/tests/skills_test.sh`, `scripts/tests/route_test.sh` | T8 | Renamed SKILL and ROUTE scenarios | As today, with the changes under "Renamed scenarios" |

### All three new or changed test files

- **Scenario IDs.** A check prints `ok <ID>: <case letter>, <description>`
  or `FAIL <ID>: <case letter>, <description>`, with one or more spaces after
  `ok` or `FAIL`, which is the form TRACE-2 reads. A case that cannot run on
  this machine prints `skip <ID>: <case letter>, <reason>`, which `trace.sh`
  does not count. The header comment names the scenarios the file covers and
  this test design, as the existing tests do; `trace_test.sh`'s header goes
  from "TRACE-1.1 to TRACE-5.6" to "TRACE-1.1 to TRACE-5.8" and adds this
  file. A file prints a summary line and exits 1 if any check failed.
- **Offline.** No network, no real `gh`, no `jq`. POSIX `sh`, plus `git`,
  which `setup.sh` and `trace.sh` themselves need and which is present
  wherever the repository is checked out.
- **One temporary folder.** `T=$(mktemp -d)`, removed by an `EXIT` trap; every
  fixture lives under it. No test writes into the repository.
- **Carriage returns.** Every comparison of text removes `\r` from both sides
  first (`tr -d '\r'`), unless a case says otherwise. No line a test prints
  holds a carriage return.
- **Git's environment.** Every run whose result depends on which repository
  git finds runs under `env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE`, so
  a hook or an outer git command cannot point it elsewhere.
  `GIT_CEILING_DIRECTORIES` is set only where a case says so.
- **Inner checks stay inside.** A check that runs on a fixture and is meant
  to fail writes its lines to a file under `$T`, never to standard output;
  only the verdict line reaches standard output (the `skills_test.sh`
  pattern). Otherwise a fixture's expected `FAIL` line would fail `trace.sh`.

### plugin_test.sh (T8)

- **Checkers on a root.** One function per scenario, each taking a root
  folder: `check_manifest` (1.1), `check_cited` (1.2), `check_relative` (1.3),
  `check_names` (1.4), `check_dotclaude` (1.5), `check_block` (4.1),
  `check_pins` (4.2). Each prints its lines and returns 0 only when it printed
  no `FAIL`. The test first runs all of them on
  `ROOT=$(cd "$(dirname "$0")/../.." && pwd)` and prints their lines as they
  are: those lines are the scenario's evidence. Then it runs them on fixture
  roots under `$T` and prints one verdict line per case.
- **Finding lines.** `FAIL INSTALL-<n>: <rel>:<line>: <finding>`, where
  `<rel>` is the path relative to the checked root with forward slashes,
  `<line>` counts from 1 and `<finding>` contains the matched text. One `FAIL`
  line per occurrence, so a line with two findings gives two. A checker that
  finds nothing prints exactly one `ok INSTALL-<n>: <what holds>` line. A
  fixture verdict checks the status, the number of `FAIL` lines, and that each
  expected `<rel>:<line>` appears with its matched text; the rest of the
  wording is the test author's.
- **What is read.** Regular files, recursively, in byte order of their paths
  (`LC_ALL=C sort`). A binary file (one with a NUL byte; `grep -I` skips it)
  is not read. Every line counts, frontmatter included, unless a rule below
  exempts it.
- **Fences** are recognised as TRACE-1 says: a line of three or more
  backticks or tildes, indented at most three spaces, closed by a line of the
  same character at least as long; a backtick run followed by another backtick
  on its line is inline code.
- **The fixed lists** sit at the top of `plugin_test.sh`:
  `STAGES='refine plan build test evidence assess review merge'` and
  `KINDS='design docs implement review spec test-design test-e2e test-unit'`.
  Two guard checks keep them true: the folders of `skills/` other than
  `_shared` and `setup` are exactly `STAGES`, and the base names of
  `agents/*.md` are exactly `KINDS`, both compared as sorted lists. Their lines
  are `ok INSTALL-1.4: the stage list matches skills/` and
  `ok INSTALL-1.4: the kind list matches agents/`, or `FAIL` with the
  difference.
- **Scope of INSTALL-1.4:** `skills/`, `agents/`, `README.md`, `CLAUDE.md`,
  `docs/` without `docs/changes/` and `docs/adr/`, and `.github/`. Nothing
  else: `templates/`, `scripts/` and `vendor/` are outside it (see the
  ambiguities).
- **A short skill name** is `/` followed by a word of `STAGES`, case-sensitive,
  where:
  - the character before the `/` is the start of the line, a space, a tab, a
    backtick, `(`, `[`, `"`, `'`, `*`, the pipe character or `,`;
  - the character after the word is the end of the line, a space, a tab, a
    backtick, `.`, `,`, `;`, `:`, `!`, `?`, `)`, `]`, `"`, `'` or `*`.

  So these are found: `` `/plan` ``, `/plan 12`, `by /evidence.`, `(/review)`,
  `**/merge**`, `/plan:` and a line ending in `/test`; and these are not:
  `/gimli:plan`, `/code-review`, `/code-review:code-review`,
  `skills/plan/SKILL.md`, `../review/SKILL.md`, `docs/plan.md`,
  `scripts/tests`, `/tests`, `/test-design`, `/reviewer`, `/<stage>`, `/Plan`
  and `.../pull/1/merge`. Two names separated by one space (`/plan /build`)
  are two findings.
- **An agent name** is `gimli-` followed by a word of `KINDS`, with neither
  the character before `gimli` nor the one after the kind a letter, digit,
  `_` or `-`. Found: `gimli-implement`, `gimli-test-design`,
  `.claude/agents/gimli-docs.md`. Not found: `gimli:implement`, `gimli-<kind>`,
  `gimli-*`, `gimli-plugin`, `183-gimli-plugin`, `gimli-logo.png`,
  `gimli-implementer`.
- **The one exemption for INSTALL-1.4** is a Verified by paragraph in a file
  under `docs/specs/`: from a line starting `**Verified by:**` up to, not
  including, the next blank line, heading, fence or `**Verified by:**` line,
  or the end of the file, as TRACE-3 defines the paragraph. Design decision 9
  keeps those lines as they were. `/code-review` passes by the rule above, and
  the search patterns quoted in change folders are under `docs/changes/`, so
  neither needs an exemption.
- **A relative citation (INSTALL-1.3)** is `scripts/<seg>.sh` or
  `docs/<seg>.md`, where `<seg>` is one path segment of letters, digits, `.`,
  `_` and `-`, and the character before `scripts` or `docs` is not a letter,
  digit, `_` or `-`. It is allowed only when the text immediately before it is
  exactly `${CLAUDE_PLUGIN_ROOT}/`. So `<wt>/scripts/x.sh`, `./scripts/x.sh`,
  `$CLAUDE_PLUGIN_ROOT/scripts/x.sh` and `"${CLAUDE_PLUGIN_ROOT}"/scripts/x.sh`
  are findings, and `docs/changes/<n>-<slug>/tasks.md` and
  `scripts/tests/x_test.sh` are not occurrences at all. Scope: `skills/` and
  `agents/`.
- **A fenced example of a target repository's own files** is a fenced block
  whose opening fence's info string has the word `target` among its
  space-separated words, as in ```` ```sh target ```` or ```` ```target ````.
  Its lines, fences included, are exempt from INSTALL-1.3 only. T5 marks any
  such block that way; an unmarked fence is checked like any other text.
- **A cited path (INSTALL-1.2)** is the longest run of letters, digits, `.`,
  `_`, `/` and `-` right after `${CLAUDE_PLUGIN_ROOT}/`, with one trailing `.`
  removed (the end of a sentence). It resolves when `[ -e "<root>/<path>" ]`;
  a folder counts. An empty path (`${CLAUDE_PLUGIN_ROOT}/` followed by
  anything else) is a finding. On the real root, at least one cited path must
  be found, or the check prints
  `FAIL INSTALL-1.2: no ${CLAUDE_PLUGIN_ROOT} path in skills/ or agents/`.
  Letter case and untracked files are caught by the Linux CI run, which is
  case-sensitive and checks out only tracked files; the test does not
  compare case itself.
- **The manifests without jq.** A JSON file is read as one line (CR and LF
  removed). A top-level field is read after the outer braces are removed and
  every nested `{...}` is deleted, repeated until none is left, so `"name"`
  inside `"author"` or `"owner"` is never taken for the plugin's. A plugin
  entry of `marketplace.json` is one object of the `"plugins"` array; its
  `"name"` and `"source"` are read inside that object, in any key order. A
  string value that holds a brace or bracket is not supported; neither file
  has one. A version is valid when it matches `^[0-9]+\.[0-9]+\.[0-9]+$`.
- **`claude plugin validate .`** runs only on the real root, only when
  `command -v claude` finds it and `PLUGIN_TEST_NO_CLAUDE` is not set:
  `(cd "$ROOT" && claude plugin validate . < /dev/null)`. Status 0 prints
  `ok INSTALL-1.1: claude plugin validate . passes`, warnings included; any
  other status prints a `FAIL INSTALL-1.1:` line with it. Without `claude`,
  the line is `skip INSTALL-1.1: claude plugin validate: claude is not on PATH`
  and the shape checks above carry the scenario.
- **The CLAUDE.md block (INSTALL-4.1).** A marker is a whole line, after CR
  removal, exactly `<!-- gimli:begin -->` or `<!-- gimli:end -->`, with no
  spaces before or after. The block is the lines strictly between the two
  markers. It must equal the lines of `templates/CLAUDE.gimli.md`, compared
  line by line, so whether the template ends with a newline does not matter.
  There must be exactly one of each marker, begin first.
- **The action pins (INSTALL-4.2).** In every `*.yml` and `*.yaml` directly in
  `templates/workflows/` and `.github/workflows/`, a line matching
  `^[ \t-]*uses:[ \t]*` gives a value, without surrounding quotes; the action
  is the text before `@`, the ref the text after it up to a quote, space, `#`
  or the end. Values starting `./` or `docker://` are skipped. For each action
  used in both folders, every ref in both must be one and the same 40-character
  lowercase hexadecimal SHA. Guards: `templates/workflows/` holds at least one
  workflow, and at least one action is used in both folders.

### setup_test.sh (T10) and the contract of setup.sh (T7)

What T7 writes and T10 tests. The spec leaves these open; both tasks follow
them.

- **Arguments.** `setup.sh [--ref <ref>] [--ruleset]`, options in any order,
  each at most once. Any other argument, `--ref` without a value, `--ref=<v>`
  or an option given twice is a usage error: status 2, the header comment on
  standard error (lib.sh's `usage`), whose synopsis line is
  `setup.sh [--ref <tag>] [--ruleset]`.
- **The ref** is one or more letters, digits, `.`, `_`, `/` and `-`, not
  starting with `-`, so a tag, a branch or a commit SHA all pass. Anything else
  exits 2 with one line on standard error starting `setup.sh: ` and naming the
  value in single quotes.
- **The default ref** is `v` and the `version` of
  `$(dirname "$0")/../.claude-plugin/plugin.json`. That file is read only
  when `--ref` is not given. A version not of the form `<n>.<n>.<n>`, or none,
  exits 2 with one line on standard error starting `setup.sh: ` and containing
  `.claude-plugin/plugin.json`.
- **The target** is `git rev-parse --show-toplevel` of the working directory,
  so a run from a subfolder writes at the top level. Outside a repository the
  run exits 2 with the one line `setup.sh: not in a git repository` on
  standard error.
- **Order.** All of the checks above come before any write and any `gh` call;
  a run that exits 2 writes nothing and calls nothing.
- **Sources**, relative to `$(dirname "$0")/..`, and nothing else:
  `.github/ISSUE_TEMPLATE/*`, `.github/PULL_REQUEST_TEMPLATE.md`,
  `templates/workflows/*`, `templates/settings.json`,
  `templates/CLAUDE.gimli.md`, `.claude-plugin/plugin.json`, and
  `scripts/protect-main.sh` for the ruleset. If T7 needs another source file,
  it says so in its report so that `mkplugin` below copies it too.
- **Rendering.** Every `__GIMLI_REF__` in a workflow and in the settings
  template is replaced by the ref. Every source has its carriage returns
  removed before it is compared or written, so what setup.sh writes holds
  none.
- **Items and their lines.** One line on standard output per item,
  `<item>: <status>`. The items are, today 22:
  - `.github/ISSUE_TEMPLATE/<name>` for each file in Gimli's
    `.github/ISSUE_TEMPLATE/` (`config.yml`, `work-item.yml`);
  - `.github/PULL_REQUEST_TEMPLATE.md`;
  - `.github/workflows/<name>` for each file in `templates/workflows/`;
  - `label <name>` for each of `stage:refine`, `stage:plan`, `stage:build`,
    `stage:test`, `stage:evidence`, `stage:assess`, `stage:review`,
    `stage:merge`, `risk:low`, `risk:medium`, `risk:high`, `risk:critical`
    and `lesson`;
  - `.claude/settings.json`;
  - `CLAUDE.md`;
  - `ruleset protect-main`.

  Every item gets exactly one line. Their order is the code's choice: the
  tests compare the lines sorted with `LC_ALL=C sort`. Standard output holds
  nothing else.
- **Statuses.** `created`: the item was absent and is written. `updated`: it
  existed, differed, and is written. `unchanged`: it matches and is not
  written; the file is not opened for writing and keeps its modification
  time. `skipped`: the ruleset without `--ruleset`. `failed`: the item could
  not be brought into shape; standard error says why. A failed item never
  stops the others.
- **Exit status.** 0 when no item failed, 1 when one did, after every item
  was handled; 2 only for the checks under "Order". On status 0 without
  `--ruleset`, standard error is empty. With `--ruleset`, standard error may
  hold `protect-main.sh`'s output, which never reaches standard output.
- **Files** (templates, workflows): an existing file matches when its content
  without carriage returns equals the rendered source. One that differs is
  overwritten with the rendered source (`updated`); a target's own edits to
  these files are not kept.
- **CLAUDE.md.** The markers are as in INSTALL-4.1. The block written is
  `<!-- gimli:begin -->`, the template's lines, `<!-- gimli:end -->`, each
  followed by a newline.
  - Absent: the file is the block alone (`created`).
  - No markers: the file's content, with a newline added if it lacks a final
    one, then one empty line, then the block (`updated`). An empty file gets
    the block alone, also `updated`.
  - One begin marker, then one end marker: if the lines between equal the
    template's (carriage returns removed) it is `unchanged`; otherwise only
    those lines are replaced, and every byte before the begin marker and after
    the end marker is kept (`updated`).
  - Any other set of markers (a begin without an end, an end first, two of
    either): `failed`, the file unchanged, and a line on standard error
    starting `setup.sh: CLAUDE.md: `.
- **.claude/settings.json** is in one of three states.
  1. Absent: written as the rendered template (`created`).
  2. Its content without carriage returns equals the template rendered with
     some ref: the file setup.sh wrote. With the same ref it is `unchanged`;
     with another, it is rewritten with the new ref (`updated`).
  3. Anything else. It holds the Gimli entries when its text with every
     space, tab, CR and LF removed contains all of `"extraKnownMarketplaces"`,
     `"source":"github"`, `"repo":"schalkje/Gimli"`, `"ref":"<ref>"` and
     `"gimli@gimli":true`. Then it is `unchanged`. Otherwise it is `failed`,
     the file is not touched, and standard error holds the line
     `setup.sh: .claude/settings.json lacks the Gimli entries; add these, then run setup again:`
     followed by the rendered template.

  `.claude/settings.local.json` is never read or written.
- **Labels.** Read once with
  `gh label list --limit <at least 1000> --json name --jq '.[].name'`. A
  label matches when one of the same name, ignoring letter case as GitHub
  does, exists; its colour and description are not compared, and an existing
  label is never edited. A missing label is made with
  `gh label create <name>` and options of T7's choice except `--force`
  (`created`). A create that fails makes that label `failed`, with a line on
  standard error starting `setup.sh: label <name>: `. A list that fails makes
  all 13 labels `failed`.
- **Ruleset.** Without `--ruleset`: `ruleset protect-main: skipped`, and no
  `gh` call other than `label list` and `label create`. With `--ruleset`:
  `sh "$(dirname "$0")/protect-main.sh"` with no argument. Its first line of
  output `Created ruleset ...` gives `created`, `Updated ruleset ...` gives
  `updated`, a non-zero status gives `failed`. The ruleset is never
  `unchanged`, because `protect-main.sh` always writes.
- **Nothing else.** No `claude` command, no git command that writes (`add`,
  `commit`, `config`, `stash`), and no file outside the target's working
  tree.

The fixtures:

- **The `gh` stub** `$T/bin/gh`, first on `PATH`, built on the logging stub of
  `notes_test.sh`. Every call appends its arguments, joined by single spaces,
  as one line to `$STUB_LOG`, with the value after `--jq` written as `<jq>`.
  Then:
  - `label list`: prints the lines of `$STUB_LABELS`, only the first 30
    unless `--limit <n>` is given, then the first `<n>`, as real `gh` does.
    With `STUB_LIST_FAIL=1`, prints an error on standard error and exits 1.
  - `label create <name> ...`: if `<name>` equals a line of `$STUB_LABELS`
    ignoring case, prints `label with name "<name>" already exists` on
    standard error and exits 1; if `<name>` equals `$STUB_CREATE_FAIL`, exits
    1 with an error; otherwise appends `<name>` to `$STUB_LABELS`.
  - `repo view ...`: prints `$STUB_REPO`, `owner/target` by default.
  - `api --paginate repos/<r>/rulesets...`: prints `$STUB_RULESET_IDS`, empty
    by default.
  - `api -X POST ...` or `api -X PUT ...`: reads standard input into
    `$T/stub.input` and prints `42`.
  - any other `api` call: prints `{}`.
  - anything else: prints `gh stub: unexpected call: <args>` on standard
    error and exits 1.

  As in `notes_test.sh`, a probe call before the cases proves the stub is the
  first `gh` on `PATH`, or the file prints one `FAIL` line and exits 1.
- **The `claude` stub** `$T/bin/claude` appends its arguments to
  `$T/claude.log` and exits 0. Every case checks that the file is absent.
- **A fresh repository per case**: `newrepo <case>` makes `$T/<case>/repo`
  with `git init -q`, no commit, an empty `$STUB_LABELS` and an empty
  `$STUB_LOG`.
- **Running setup.sh**: `run_setup <setup.sh> <args>...` runs
  `sh <setup.sh> <args>` from the case's repository (or the folder the case
  names), with `HOME=$T/home`, an empty folder, under the git environment
  rule, with standard input from `/dev/null`, and keeps standard output,
  standard error and the status. After every run `$T/home` must still be
  empty.
- **The real script by default.** Cases run `$ROOT/scripts/setup.sh`. A case
  that needs another template or version runs a copy:
  `mkplugin <dir> [<version>]` copies the source files listed above, with
  their paths, from `$ROOT` into `<dir>`, and with a version replaces the
  `version` value in the copy of `plugin.json`.
- **Expected values are computed from the sources**, so that a new workflow,
  issue template or version needs no test change. `items <status>` prints the
  expected item lines for the plugin folder in use, every item with
  `<status>` and the ruleset `skipped`. `render <source> <ref>` prints the
  source with `__GIMLI_REF__` replaced and carriage returns removed. A case
  says which items differ from `items`.
- **"No file changed" (INSTALL-2.2, INSTALL-3.2).** Two measures, both
  outside `.git`:
  - Content: `snap <repo>` prints, for every file of
    `find . -name .git -prune -o -type f -print` in `LC_ALL=C sort` order,
    the output of `cksum` on it. The snapshot before the run and the one
    after it must be byte-equal (`cmp`), so a file changed, added or removed
    shows.
  - Modification time, without `stat`, whose options differ between GNU
    (Git Bash, Linux) and BSD (macOS): after the first run, `sleep 1`,
    `touch $T/<case>.mark`, `sleep 1`, then the run under test. After it,
    `find . -name .git -prune -o -type f -newer $T/<case>.mark -print` must
    print nothing. The two sleeps put the mark at least a second after the
    first run's writes and at least a second before any write of the second
    run, so the check holds on file systems with one-second timestamps.
    `sleep`, `touch` and `find -newer` are POSIX and behave the same on the
    three systems. The mark lies outside the repository.

  Folders are not checked: their modification times change when any file
  inside them is made or removed, which is not what the scenario names.
- **"No label written"**: every line of `$STUB_LOG` for the run starts with
  `label list`.

### trace_test.sh (T9)

- **No run of the real tests.** A no-argument run of `trace.sh` reads the
  repository of the working directory. If the code under test were wrong, a
  run from inside Gimli would run Gimli's own tests, `trace_test.sh` among
  them, and that one would start the next. So every no-argument case runs a
  copy of the script in a fixture "plugin" repository `P`, never the
  repository's `scripts/trace.sh`, and never with the working directory
  inside Gimli.
- **`P`**, the repository that holds the script: `$D/plugin`, `git init -q`,
  with `scripts/trace.sh` and `scripts/lib.sh` copied from the repository (as
  TRACE-5.4 a already does), and a decoy:
  `docs/specs/decoy/spec.md` holding `#### Scenario DEC-1.1: Decoy`, and
  `scripts/tests/decoy_test.sh` that runs `: > "$0.ran"`, prints
  `FAIL DEC-1.1: decoy` and exits 1. If the copy reads `P`'s folders, the
  decoy's `ran` file appears and its line shows in the output.
- **`R`**, the target repository: `$D/target`, `git init -q`, with
  `docs/specs/x/spec.md` (one scenario, `X-1.1`, as `mkspec` writes it) and
  `scripts/tests/x_test.sh` that runs `: > "$0.ran"`, prints
  `ok X-1.1: works` and exits 0. No commit is needed: `git rev-parse
  --show-toplevel` works in an empty repository.
- **`O`**, a folder outside any repository: `$D/outside`, with the same two
  folders as `R`, run with `GIT_CEILING_DIRECTORIES` set to the physical path
  of `$D` (`cd "$D" && pwd -P`). Git then looks for a repository in `O`
  itself and does not go up into `$D` or anything above it, so it finds none
  even if the system's temporary folder lies inside a repository. The
  physical path matters on macOS, where `mktemp -d` gives `/var/...` and git
  sees `/private/var/...`. Before the TRACE-5.8 cases, a guard runs
  `git rev-parse --show-toplevel` in `O` with the same environment; if it
  succeeds, the file prints
  `FAIL TRACE-5.8: setup: git finds a repository at <path> above $D` and runs
  no TRACE-5.8 case. A `FAIL`, not a `skip`, so CI cannot pass with the
  scenario untested.
- **TRACE_RUNNING.** When `trace.sh` runs `trace_test.sh`, `TRACE_RUNNING` is
  set, and TRACE-5.4 refuses any no-argument run while it is. So every
  TRACE-5.7 and TRACE-5.8 run that wants to reach the repository lookup clears
  it: `env -u TRACE_RUNNING -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE sh
  "$P/scripts/trace.sh"`. No loop follows: the tests that copy runs are
  `R`'s `x_test.sh` or the decoy, neither of which starts `trace.sh`.
- **The order inside trace.sh** (T6): the `TRACE_RUNNING` refusal of TRACE-5.4
  comes first, before git is asked anything. Then, with no arguments, `git
  rev-parse --show-toplevel` with its standard error discarded; when it fails
  `trace.sh` prints the one line
  `trace.sh: not in a git repository; give <specs> <tests>` on standard
  error and exits 2, before any test runs. With two arguments it does not
  call git at all.
- **Paths in messages.** Where a message holds the repository's top level, the
  form is git's (`C:/...` on Git Bash). Tests match such a message by its
  start and its end, never by the whole path.
- **TRACE-5.4 c must be rewritten in the same change.** Today it runs the copy
  in `$R` with no arguments while the working directory is in Gimli
  (`$HERE`). After T6, that run would read Gimli's own folders and run
  `trace_test.sh` again with `TRACE_RUNNING` cleared, without end. T9 makes
  `$R` a repository (`git init -q "$R"`) and runs the case from inside it:
  `(cd "$R" && env -u TRACE_RUNNING sh "$R/scripts/trace.sh")`. That form
  passes with the old and with the new `trace.sh`. **Build must not run
  `trace_test.sh` or `trace.sh` with T6's `trace.sh` before T9's rewrite is
  in the same tree.** TRACE-5.4 a and TRACE-5.5 j are safe as they are,
  because the refusal comes first.
- **Commits in fixtures** (TRACE-5.7 d only) use
  `git -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -q --no-verify`.

### Renamed scenarios (T8)

The stage-skills and task-routing deltas change names, not behaviour. Their
existing cases stay; T8 changes only what the rename moves:

- **`skills_test.sh`**: the default `SKILLS_DIR` becomes `$ROOT/skills`, and
  its header says so. `check_skills` applies SKILL-2.2 only to the eight
  folders of `STAGES`: `skills/setup/` is a skill but not a stage skill, has
  no expected stage, and would otherwise fail SKILL-2.2 (see the
  ambiguities). SKILL-2.1, SKILL-9.5 and SKILL-10.2 apply to every folder,
  `setup` included.
- **`route_test.sh`**: every expected agent name `gimli-<kind>` becomes
  `gimli:<kind>`, for example `gimli:implement opus high` for ROUTE-1.1. The
  model and effort columns do not change.

### Trial breaks

Each check that a later green run leans on must be shown failing once.

1. **The main one, `setup_test.sh`, INSTALL-2.2 h.** After the mark and before
   the "no file changed" check, the test runs `touch "$repo/CLAUDE.md"`, which
   changes no byte. The content snapshot must still be equal, and the
   modification-time check must report `./CLAUDE.md`, so the inner check
   fails. The outer line is
   `ok INSTALL-2.2: h, trial break: a touched file is found by its modification time`.
   If this passes, the sleeps or `find -newer` do not work on that machine,
   and case a of INSTALL-2.2 proves nothing there.
2. **`plugin_test.sh`, INSTALL-1.4 m.** `check_names` on a fixture whose
   `README.md` line 3 is ``Run `/plan 12` next.`` must fail with one finding
   `README.md:3` naming `/plan`.
3. **`trace_test.sh`, TRACE-5.7 g.** The TRACE-5.7 a check, run with the
   working directory in `P` instead of `R`, must fail: the output is `P`'s
   decoy line, not `X-1.1 tested x_test.sh`. This shows the check tells the
   two repositories apart whatever the code does.

### Fixture runs (T11)

Four runs in the Test stage, written up by T11 in `fixtures.md`. They are not
unit tests and print no `ok` lines; T11 says which scratch repository each
uses (a scratch GitHub repository for 2 and 3, which need labels, issues and
CI), how it is removed, and what is captured. In Git Bash every
`claude -p "/gimli:<skill> ..."` call is run as
`MSYS_NO_PATHCONV=1 claude -p "<prompt>" --allowedTools ... < /dev/null`,
the prompt before `--allowedTools` (mechanics.md).

| Run | AC | What is done | What it must show |
|---|---|---|---|
| 1 | AC1 | In a fresh scratch repository, settings that pin `schalkje/Gimli` at a commit of this branch pushed to `origin`; `claude plugin install gimli@gimli --scope project` | `claude plugin list` shows `gimli@gimli` enabled at that commit; `claude plugin details gimli@gimli` lists the skills `/gimli:refine` to `/gimli:merge`, `/gimli:setup`, and the eight agents `gimli:<kind>`; `_shared` is not a skill; a skill run that executes a `${CLAUDE_PLUGIN_ROOT}` script prints its output; the cache copy under `~/.claude/plugins/cache/gimli/gimli/` has its size recorded (`du -sk`) and holds no `.claude/worktrees/` |
| 2 | AC3 | `/gimli:setup` in the scratch of run 1, run twice, declining `--ruleset` | Run 1: 21 `created` lines and `ruleset protect-main: skipped`, exit 0; `gh label list` shows the 13 labels. Run 2: every line `unchanged` (the ruleset `skipped`); `git status --porcelain` and a `cksum` listing of the working tree identical after run 1 and after run 2 |
| 3 | AC2 | The setup output committed to the scratch's `main`; one `risk:low` issue taken from `/gimli:refine` to `/gimli:merge` | A `Stage:` comment for every move; the pull request opened by `/gimli:build`; the template `ci.yml` run green on it, having checked out Gimli at the pinned ref and run its `trace.sh` on the scratch's own specs and tests; the squash merge; the issue closed |
| 4 | AC5 | Pin `schalkje/Gimli` at commit A of this branch and install; change the ref to a later commit B, whose text of one skill differs, with `/gimli:setup --ref B`; `claude plugin marketplace add schalkje/Gimli#B --scope project` and `claude plugin update gimli@gimli --scope project` (`claude plugin marketplace update gimli` keeps the ref recorded at `marketplace add`, as the first Test run found) | Before the update the installed copy is A (commit in `claude plugin list` or `installed_plugins.json`) and shows A's text: the pin holds (this is the run's trial break). After it, the installed copy is B and shows B's text |

Two things T11 checks first and records: the scratch of run 3 needs
`docs/specs/` and `scripts/tests/` of its own, or the template CI's `trace.sh`
exits 2 under TRACE-5.3 (see the report); and whether `claude plugin update`
moves to B when `version` in `plugin.json` is the same at A and B. If it does
not, B also raises the version, on a fixture branch, and `fixtures.md` says
so.

## Cases

### INSTALL-1.1: Marketplace lists the plugin

Implemented by: T8 (`plugin_test.sh`, `check_manifest`). Fixture roots hold
only `.claude-plugin/marketplace.json` and `.claude-plugin/plugin.json`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | `ok` lines for the marketplace entry and for `plugin.json`, which names `gimli` and a version `<n>.<n>.<n>`; status 0 |
| b | normal | Marketplace with `code-review` and then `{"name": "gimli", "source": "./", ...}` over several lines; `plugin.json` with `"name": "gimli"`, `"version": "0.1.0"` | Status 0, no `FAIL` |
| c | edge | The gimli entry with `"source"` before `"name"`, all on one line, listed before `code-review` | Status 0 |
| d | failure | Marketplace whose top-level `"name"` is `gimli` and whose only entry is `code-review` | One `FAIL INSTALL-1.1:` line: no entry named gimli with source `./`. The marketplace's own name is not an entry |
| e | failure | The gimli entry with source `"./vendor/x"`; separately, with `"."`; separately, with `"./ "` | One `FAIL` line each: the source must be exactly `./` |
| f | edge | `plugin.json` with `"author": {"name": "schalkje"}` before `"name": "gimli"` | Status 0: the top-level name is read, not the author's |
| g | failure | `plugin.json` with `"author": {"name": "gimli"}` and `"name": "gimli-x"` | One `FAIL` line: it does not name `gimli` |
| h | failure | Versions `v0.1.0`, `0.1`, `0.1.0-rc.1`, `"version"` missing, each in its own fixture | One `FAIL` line each, naming the value (or that there is none) |
| i | failure | No `plugin.json` | One `FAIL` line naming `.claude-plugin/plugin.json` |
| j | edge | Both files of b with CRLF line endings | Status 0; no carriage return in any line |
| k | normal | `claude` on `PATH`, `PLUGIN_TEST_NO_CLAUDE` unset, real root | `ok INSTALL-1.1: claude plugin validate . passes`, or a `FAIL` line with the status |
| l | edge | `PLUGIN_TEST_NO_CLAUDE=1`, or no `claude` on `PATH` | `skip INSTALL-1.1: claude plugin validate: claude is not on PATH`; the shape lines of a still print |
| m | failure | A stub `claude` first on `PATH` that exits 3, run on the real root | A `FAIL INSTALL-1.1:` line naming status 3, captured, judged by the verdict line `ok INSTALL-1.1: m, a failing validate is reported` |

### INSTALL-1.2: Every cited path resolves

Implemented by: T8 (`check_cited`). Fixture roots hold `scripts/stage.sh`
and `docs/lifecycle.md` as empty files.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | One `ok INSTALL-1.2:` line; at least one cited path found; status 0 |
| b | normal | `skills/demo/SKILL.md` citing `` `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` `` and `agents/demo.md` citing `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md` | Status 0 |
| c | failure | `skills/demo/SKILL.md` line 4 citing `${CLAUDE_PLUGIN_ROOT}/scripts/nope.sh` | One finding `skills/demo/SKILL.md:4` naming `scripts/nope.sh` |
| d | failure | `agents/demo.md` line 2 with two citations, `scripts/stage.sh` and `docs/nope.md` | One finding, `agents/demo.md:2` naming `docs/nope.md` |
| e | edge | A citation at the end of a sentence, `see ${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md.` | Status 0: the final `.` is not part of the path |
| f | edge | `${CLAUDE_PLUGIN_ROOT}/scripts/` and `${CLAUDE_PLUGIN_ROOT}/docs/changes/<n>-<slug>/`, with `docs/changes/` present | Status 0: a folder counts; the path stops at `<` |
| g | failure | `${CLAUDE_PLUGIN_ROOT}/ ` followed by a space; separately `${CLAUDE_PLUGIN_ROOT}/<path>` | One finding each: an empty path |
| h | edge | A citation inside a fenced block in `skills/_shared/preamble.md`, path missing | One finding `skills/_shared/preamble.md:<line>`: fences, `_shared` and target examples are all checked |
| i | edge | The file of c with CRLF line endings | The same finding; no carriage return in the path or the line |
| j | failure | No `${CLAUDE_PLUGIN_ROOT}` anywhere under `skills/` or `agents/`, run as on the real root | `FAIL INSTALL-1.2: no ${CLAUDE_PLUGIN_ROOT} path in skills/ or agents/` |

### INSTALL-1.3: No path relative to the working directory

Implemented by: T8 (`check_relative`).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | One `ok INSTALL-1.3:` line; status 0 |
| b | normal | `skills/demo/SKILL.md` with `sh "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build` and `${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md` | Status 0 |
| c | failure | Line 5: `` Run `scripts/stage.sh <n> build`. ``; line 6: `Read docs/lifecycle.md.` | Two findings, `skills/demo/SKILL.md:5` naming `scripts/stage.sh` and `:6` naming `docs/lifecycle.md` |
| d | failure | One line holding `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` and a bare `scripts/risk.sh` | One finding naming `scripts/risk.sh`: the rule is per occurrence |
| e | failure | `./scripts/x.sh`, `<wt>/scripts/x.sh`, `$CLAUDE_PLUGIN_ROOT/scripts/x.sh`, `"${CLAUDE_PLUGIN_ROOT}"/scripts/x.sh`, one per line | Four findings |
| f | edge | `docs/changes/<n>-<slug>/tasks.md`, `scripts/tests/x_test.sh`, `docs/specs/a/spec.md`, `myscripts/x.sh`, `gimli-docs/x.md`, `docs/<name>.md`, one per line | Status 0: none is an occurrence |
| g | failure | `agents/demo.md` frontmatter `description: ... with scripts/risk.sh` | One finding `agents/demo.md:3`: frontmatter counts |
| h | edge | A block opened by ```` ```sh target ```` holding `sh scripts/trace.sh`, then closed | Status 0 |
| i | failure | The same block opened by ```` ```sh ```` | One finding: an unmarked fence is checked |
| j | edge | A block opened by ```` ````target ```` (four backticks) holding a line of three backticks and then `scripts/x.sh` | Status 0: the three-backtick line does not close it |
| k | edge | `skills/demo/SKILL.md` of c with CRLF line endings | The same two findings, no carriage return |

### INSTALL-1.4: Namespaced names only

Implemented by: T8 (`check_names`). Each fixture file holds the lines the
case names, one per line, from line 1.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | `ok INSTALL-1.4:` lines for the names and for both list guards; status 0 |
| b | failure | `README.md` with `` `/refine` ``, `/plan 12`, `by /build.`, `(/test)`, `**/evidence**`, `/assess:`, `/review,`, and a line ending in `/merge` | Eight findings, `README.md:1` to `README.md:8`, each naming its stage |
| c | edge | `CLAUDE.md` with `/gimli:plan`, `/code-review`, `/code-review:code-review`, `skills/plan/SKILL.md`, `../review/SKILL.md`, `docs/plan.md`, `scripts/tests`, `/tests`, `/test-design`, `/reviewer`, `/<stage>`, `/Plan`, `https://github.com/o/r/pull/1/merge` | Status 0 |
| d | failure | `docs/x.md` with the line `/plan /build` | Two findings, both `docs/x.md:1` |
| e | failure | `docs/architecture/agents.md` with `gimli-implement`, `gimli-test-design`, `.claude/agents/gimli-docs.md` | Three findings |
| f | edge | `docs/x.md` with `gimli:implement`, `gimli-<kind>`, `gimli-*`, `gimli-plugin`, `183-gimli-plugin`, `gimli-logo.png`, `gimli-implementer` | Status 0 |
| g | edge | `docs/changes/9-x/design.md` and `docs/adr/0001-x.md`, each with `/plan` and `gimli-implement` | Status 0: out of scope |
| h | edge | `docs/specs/a/spec.md`: a Verified by paragraph over two lines, `/build` on the first and `gimli-implement` on the second | Status 0 |
| i | failure | The same spec with `/build` in a THEN line, and with `/merge` on the first line after the blank line that ends the paragraph | Two findings: only the paragraph is exempt |
| j | failure | `.github/workflows/x.yml` with `/merge`; `skills/_shared/preamble.md` with `/plan`; `agents/demo.md` frontmatter `description: Called by /build`; `docs/a/b/c.md` with a fenced block holding `/test` | Four findings |
| k | edge | `scripts/README.md`, `templates/CLAUDE.gimli.md` and `vendor/x.md`, each with `/plan` and `gimli-docs` | Status 0: out of scope |
| l | edge | `docs/img.png` holding a NUL byte and the bytes `/plan `; and `README.md` line 2 `` `/plan` `` with CRLF endings | One finding, `README.md:2`, with no carriage return; the binary file is not read |
| m | failure | **Trial break 2**: `README.md` line 3 ``Run `/plan 12` next.`` | One finding `README.md:3` naming `/plan`; outer line `ok INSTALL-1.4: m, trial break: a short skill name in README.md is found` |
| n | failure | List guards: a fixture with `skills/` holding the eight stages, `_shared`, `setup` and `extra`, and `agents/` holding the eight kinds and `extra.md` | One `FAIL` line for each guard, naming `extra` |

### INSTALL-1.5: No skill or agent left in .claude

Implemented by: T8 (`check_dotclaude`). A skill or agent left behind is any
file, at any depth, under `.claude/skills/` or `.claude/agents/`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | One `ok INSTALL-1.5:` line; status 0 |
| b | edge | No `.claude/` at all | Status 0 |
| c | edge | Empty folders `.claude/skills/` and `.claude/agents/`, and the files `.claude/settings.json` and `.claude/worktrees/x/.claude/skills/plan/SKILL.md` | Status 0: only the two folders are checked, and a worktree under `.claude/worktrees/` is not one of them |
| d | failure | `.claude/skills/plan/SKILL.md` | One finding naming `.claude/skills/plan/SKILL.md` |
| e | failure | `.claude/agents/gimli-implement.md` and `.claude/agents/.gitkeep` | Two findings: any file counts |

### INSTALL-2.1: First run creates everything

Implemented by: T10 (`setup_test.sh`). `run_setup $ROOT/scripts/setup.sh
--ref v0.1.0` in a fresh repository unless the case says otherwise.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `newrepo`, empty `$STUB_LABELS` | Status 0; standard error empty; sorted standard output equals sorted `items created` (22 lines, the ruleset `skipped`). Every template and workflow file equals `render <source> v0.1.0`; no written file holds `__GIMLI_REF__` or a carriage return; `.github/workflows/ci.yml` contains `v0.1.0`. `.claude/settings.json` equals the rendered template, and its text without white space contains `"source":"github"`, `"repo":"schalkje/Gimli"`, `"ref":"v0.1.0"` and `"gimli@gimli":true`. `CLAUDE.md` is `<!-- gimli:begin -->`, the template's lines, `<!-- gimli:end -->`. `$STUB_LOG` has exactly 13 lines `label create <name> ...`, one per label name (order free), the rest `label list` lines, nothing else; no `--force`. No `claude.log`; `$T/home` empty; `git ls-files` prints nothing and `git rev-parse -q --verify HEAD` fails: nothing was staged or committed |
| b | edge | Run from `repo/sub/dir`, an existing subfolder | As a, with every file at the top level and nothing under `repo/sub/` |
| c | edge | The repository at `$T/c/my repo` (a space) | As a |
| d | edge | `mkplugin` copy whose sources are all converted to CRLF | As a against the CR-stripped sources: no written file holds a carriage return |
| e | edge | Some items already there: `stage:build` and `lesson` in `$STUB_LABELS`, and `.github/PULL_REQUEST_TEMPLATE.md` equal to the source | Those three `unchanged`, every other item as in a; 11 `label create` lines; the existing file's modification time kept (the mark) |
| f | failure | A folder `O` with no repository, under `GIT_CEILING_DIRECTORIES` as for TRACE-5.8 | Status 2; standard output empty; standard error exactly `setup.sh: not in a git repository`; `O` still empty; `$STUB_LOG` empty |
| g | failure | Arguments `--ref`; `--foo`; `x`; `--ref=v0.1.0`; `--ref v1 --ref v2`; `--ruleset --ruleset`, each in a fresh repository | Status 2; standard output empty; standard error holds `setup.sh [--ref <tag>] [--ruleset]`; the repository has no file outside `.git`; `$STUB_LOG` empty |
| h | failure | `--ref 'v1;x'`, `--ref 'a b'`, `--ref -x`, `--ref ''`, each in a fresh repository | Status 2; standard output empty; standard error one line starting `setup.sh: ` and holding the value in single quotes (for `-x`, either this or the usage error of g); nothing written; `$STUB_LOG` empty |
| i | failure | `STUB_CREATE_FAIL=stage:plan` | Status 1; `label stage:plan: failed`; every other item as in a; standard error has a line starting `setup.sh: label stage:plan: ` |
| j | failure | `STUB_LIST_FAIL=1` | Status 1; all 13 labels `failed`; every file item `created` and written as in a; no `label create` line |

### INSTALL-2.2: Second run changes nothing

Implemented by: T10. Each case first runs `--ref v0.1.0` as INSTALL-2.1 a,
then takes `snap`, waits, writes the mark, waits, and runs again with the
same arguments. "No file changed" is the measure under "setup_test.sh".

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A repository after INSTALL-2.1 a | Status 0; standard error empty; sorted output equals sorted `items unchanged`; the snapshots equal; nothing newer than the mark; every log line of the second run starts `label list`; no `claude.log` |
| b | edge | Between the runs, every written text file converted to CRLF (as `core.autocrlf` would leave it); the snapshot is taken after the conversion | As a: a difference only in carriage returns is a match, and the CRLF files are not rewritten |
| c | edge | `$STUB_LABELS` holds 40 other labels before the first run, so Gimli's 13 are lines 41 to 53 on the second | As a. A `label list` without a large enough `--limit` would see only 30 and try to create labels that exist; the stub refuses, the label is `failed` and the case fails |
| d | edge | Between the runs, `$STUB_LABELS` rewritten with `Stage:Build`, `RISK:LOW` and `Lesson` in place of those three | As a: a name that differs only in case matches |
| e | edge | Between the runs, `.github/workflows/ci.yml` edited by hand (a line appended) | `.github/workflows/ci.yml: updated`, its content equal to the rendered source again; every other item `unchanged`; the snapshot differs only in that file and only that file is newer than the mark |
| f | edge | Between the runs, `.github/ISSUE_TEMPLATE/config.yml` removed | `.github/ISSUE_TEMPLATE/config.yml: created`, every other item `unchanged` |
| g | edge | Both runs with `--ref v0.1.0 --ruleset` and `STUB_RULESET_IDS=42` for the second | Every item `unchanged` except `ruleset protect-main: updated`; no file changed, no label written; the second run's log holds `protect-main.sh`'s `api` calls. The ruleset is always written with `--ruleset` (see the ambiguities) |
| h | failure | **Trial break 1**: after the mark, `touch "$repo/CLAUDE.md"` and no run | The snapshots equal; the modification-time check prints `./CLAUDE.md`, so the inner check fails; outer line `ok INSTALL-2.2: h, trial break: a touched file is found by its modification time` |

### INSTALL-2.3: CLAUDE.md keeps the project's own text

Implemented by: T10. `OWN` is the three lines `# My project`, an empty line,
`Our own rules.`, ending in a newline. `BLOCK(t)` is
`<!-- gimli:begin -->`, the lines of template `t`, `<!-- gimli:end -->`.
Each case checks the whole file, byte for byte, and the status on the
`CLAUDE.md:` line; every other item behaves as in INSTALL-2.1 a or 2.2 a.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `CLAUDE.md` = `OWN` | `CLAUDE.md: updated`; the file is `OWN`, an empty line, `BLOCK(template)`; status 0 |
| b | normal | After a, the `mkplugin` copy's template gets one more line `Extra rule.`; the user has put `Edited.` on the line after `Our own rules.` and `After the block.` on a line after the end marker | `CLAUDE.md: updated`; every byte before the begin marker and after the end marker equal to before the run; between the markers exactly the new template's lines |
| c | edge | `CLAUDE.md` = `Our own rules.` with no final newline | `updated`; the file is `Our own rules.`, a newline, an empty line, `BLOCK` |
| d | edge | `CLAUDE.md` exists with 0 bytes | `updated`; the file is `BLOCK` alone |
| e | edge | `CLAUDE.md` = `OWN`, an empty line, `BLOCK`, all with CRLF endings | `CLAUDE.md: unchanged`; the file byte-equal, nothing newer than the mark |
| f | edge | `CLAUDE.md` with `BLOCK` in which one line of the template was edited by hand | `updated`; the block equals the template again; everything outside it byte-equal |
| g | edge | `OWN`, then `BLOCK`, then `More own text.`: the block in the middle, matching | `unchanged`; the file byte-equal |
| h | edge | `OWN` with a line ``We keep `<!-- gimli:begin -->` markers.`` and a line `<!-- gimli:begin --> ` (a trailing space) | Neither is a marker: `updated`, the block appended as in a, both lines kept |
| i | failure | `OWN` and a begin marker with no end marker | `CLAUDE.md: failed`; the file byte-equal; standard error has a line starting `setup.sh: CLAUDE.md: `; every other item `created`; status 1 |
| j | failure | An end marker before a begin marker; separately, two complete blocks | As i, each |

### INSTALL-2.4: Settings it cannot merge

Implemented by: T10. `MSG` is the line
`setup.sh: .claude/settings.json lacks the Gimli entries; add these, then run setup again:`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `.claude/settings.json` = `{`, `  "permissions": { "allow": [] }`, `}`; `--ref v0.1.0` | `.claude/settings.json: failed`, every other item `created` and written as in INSTALL-2.1 a; the settings file byte-equal and not newer than a mark taken before the run; standard error exactly `MSG` followed by `render templates/settings.json v0.1.0`; status 1 |
| b | edge | A settings file of its own with other keys, other indentation, the `source` object's keys in another order, and the entries at `v0.1.0`; `--ref v0.1.0` | `.claude/settings.json: unchanged`; the file byte-equal; status 0 |
| c | failure | The file of b, run with `--ref v0.2.0` | `failed`; the file byte-equal; standard error `MSG` and the template rendered with `v0.2.0`; the workflows hold `v0.2.0`; status 1 |
| d | failure | The file of b with `"gimli@gimli": false` | `failed`, as a |
| e | failure | An empty `.claude/settings.json` (0 bytes) | `failed`, as a: an existing file is never overwritten |
| f | edge | The file setup.sh wrote at `v0.1.0`, converted to CRLF, run with `--ref v0.1.0` | `unchanged`; the file byte-equal |
| g | edge | No `settings.json`, but `.claude/settings.local.json` holding `{"x": 1}` | `.claude/settings.json: created`; `settings.local.json` byte-equal |

### INSTALL-2.5: Ruleset only when asked

Implemented by: T10.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | INSTALL-2.1 a's run, without `--ruleset` | `ruleset protect-main: skipped`; no `$STUB_LOG` line starts with `api` or `repo view`; no `$T/stub.input` |
| b | normal | `--ref v0.1.0 --ruleset`, `STUB_RULESET_IDS` empty | `ruleset protect-main: created`; every other item as in INSTALL-2.1 a; status 0; the log holds, in this order among its other lines, `repo view --json nameWithOwner --jq <jq>`, `api -X PATCH repos/owner/target ...`, `api --paginate repos/owner/target/rulesets?includes_parents=false --jq <jq>`, `api -X POST repos/owner/target/rulesets --input - --jq <jq>`; `$T/stub.input` holds `"name": "protect-main"`; standard output holds none of `protect-main.sh`'s lines |
| c | edge | As b with `STUB_RULESET_IDS=42` | `ruleset protect-main: updated`; the log has `api -X PUT repos/owner/target/rulesets/42 --input - --jq <jq>` |
| d | edge | `--ruleset --ref v0.1.0` (the options swapped) | As b |
| e | failure | As b with `STUB_RULESET_IDS` holding `1` and `2` on two lines | `ruleset protect-main: failed`; standard error holds `protect-main.sh`'s line containing `2 rulesets named protect-main in owner/target`; every other item `created`; status 1 |

### INSTALL-3.1: Default ref

Implemented by: T10. `V` is `v` and the version read from the real
`.claude-plugin/plugin.json` by the test; the test first checks that `V`
matches `^v[0-9]+\.[0-9]+\.[0-9]+$`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `run_setup $ROOT/scripts/setup.sh` with no argument | As INSTALL-2.1 a with `V` in place of `v0.1.0`: workflows and settings equal the sources rendered with `V` |
| b | edge | A `mkplugin` copy with version `9.8.7`, no argument | Workflows and settings rendered with `v9.8.7`, so the default follows `plugin.json` and is not written into the script |
| c | edge | A repository set up with `--ref v0.2.0`, then a run with no argument | Settings and the workflows whose templates hold `__GIMLI_REF__` `updated` to `V`; every other item `unchanged`: no `--ref` means `V`, not the pin already there |
| d | failure | `mkplugin` copies with version `1.2`, with `"version"` removed, and with no `plugin.json`, each with no argument | Status 2; standard output empty; standard error one line starting `setup.sh: ` and containing `.claude-plugin/plugin.json`; nothing written; `$STUB_LOG` empty |
| e | edge | The copy of d without `plugin.json`, run with `--ref v0.1.0` | As INSTALL-2.1 a: the file is read only for the default |

### INSTALL-3.2: Update to another ref

Implemented by: T10. `REFD` is the set of workflows whose template holds
`__GIMLI_REF__`, computed from `templates/workflows/`; the test first checks
that `ci.yml` is in it.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A repository set up with `--ref v0.1.0`; snapshot, mark; then `--ref v0.2.0` | `.claude/settings.json: updated` and `.github/workflows/<w>: updated` for each `<w>` in `REFD`; every other item `unchanged`; status 0. Those files equal their sources rendered with `v0.2.0`, and no file setup.sh wrote holds `v0.1.0`. Every other file is in the snapshot unchanged and not newer than the mark; no label written |
| b | edge | After a, `--ref v0.2.0` again | Every item `unchanged`, as INSTALL-2.2 a |
| c | edge | After a, `--ref v0.1.0` (back) | As a with the two refs swapped |
| d | edge | A repository set up with `--ref v0.1.0`, then `--ref 3d3c42e5aac5ba805825da76410c181273ba90b1` (a commit), then `--ref feature/x` | Each run as a, writing the value as given; the second leaves no `v0.1.0` |
| e | edge | A workflow template without `__GIMLI_REF__` (a `mkplugin` copy that adds `templates/workflows/plain.yml`) | `.github/workflows/plain.yml` `created` on the first run and `unchanged` on the second, while the `REFD` workflows are `updated` |

### INSTALL-3.3: Move the ref in settings setup did not write

Implemented by: T15 fix (added in Build after the review of T15).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `own_settings` (the owner's file of INSTALL-2.4 b, ref `v0.1.0`), run with `--ref v0.2.0`, then again | First run: status 0, empty standard error, `.claude/settings.json: updated`, the file equals `own_settings` with only the ref changed. Second run: `unchanged`, not newer than the mark |

INSTALL-2.4 c changes with it: the owner's file at another ref now moves, so
case c gives the file a second `"ref"` key (another marketplace) and still
expects `failed`.

### INSTALL-4.1: Block matches the template

Implemented by: T8 (`check_block`). Fixture roots hold `CLAUDE.md` and
`templates/CLAUDE.gimli.md`, the template being the two lines `## Rules` and
`Follow them.`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | One `ok INSTALL-4.1:` line; status 0 |
| b | normal | `CLAUDE.md`: `# P`, the begin marker, `## Rules`, `Follow them.`, the end marker, `More.` | Status 0 |
| c | edge | b with CRLF endings, the template LF; and the template without a final newline | Status 0 both |
| d | failure | b with `Follow them!` | One `FAIL` line naming `CLAUDE.md` and the first differing line |
| e | failure | b with an empty line after the begin marker | One `FAIL` line: the lines must be equal, empty ones included |
| f | failure | `CLAUDE.md` without markers; one with the begin marker only; one with the end marker first; one with two blocks; one whose begin marker has a trailing space | One `FAIL` line each, saying which marker is missing, out of order or doubled |
| g | failure | No `templates/CLAUDE.gimli.md` | One `FAIL` line naming it |

### INSTALL-4.2: Pins match

Implemented by: T8 (`check_pins`). `A` and `B` are two different 40-character
lowercase hexadecimal strings.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The repository root | One `ok INSTALL-4.2:` line naming the actions compared (`actions/checkout` at least); status 0 |
| b | normal | `.github/workflows/ci.yml` and `templates/workflows/ci.yml`, each `- uses: actions/checkout@A # v7.0.1` | Status 0 |
| c | failure | The template's ref `B` | One `FAIL` line naming `actions/checkout`, both refs and both `<rel>:<line>` places |
| d | edge | Template lines `uses: "actions/checkout@A"`, `      uses: 'actions/checkout@A'` and `uses: actions/checkout@A` in a `.yaml` file | Status 0: quotes, indentation and the extension do not matter |
| e | edge | `anthropics/claude-code-action@B` only in the templates, `actions/checkout@A` in both | Status 0: an action in one folder only is not compared |
| f | failure | `actions/checkout@v4` in both | One `FAIL` line: not a commit SHA |
| g | failure | `.github/workflows/` using `actions/checkout@A` in one file and `@B` in another, the template `@A` | One `FAIL` line naming both refs |
| h | edge | `uses: ./local-action` and `uses: docker://alpine:3` in both, plus `actions/checkout@A` in both | Status 0: local and docker actions are skipped |
| i | edge | Both files of b with CRLF endings; and a ref of `A` in upper case | Status 0 for the first; one `FAIL` (not lowercase hexadecimal) for the second |
| j | failure | No file in `templates/workflows/`; separately, no action used in both folders | One `FAIL` line each, so the check cannot pass on nothing |

### TRACE-5.7: Default folders of the working directory's repository

Implemented by: T9 (`trace_test.sh`). `run0` is
`env -u TRACE_RUNNING -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE sh "$P/scripts/trace.sh"`
with standard input from `/dev/null`, run from the folder the case names.
Every case also checks that `$P/scripts/tests/decoy_test.sh.ran` does not
exist.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `P` and `R`; `run0` from `R` | Standard output exactly `X-1.1 tested x_test.sh`; status 0; `R`'s `x_test.sh.ran` exists |
| b | edge | `run0` from `R/docs/specs/x` | As a: the top level, not the working directory, gives the folders |
| c | edge | `R` at `$D/my target` (a space) | As a |
| d | edge | `R` with its files committed; `git -C R worktree add -q --detach $D/wt`; in `$D/wt` only, `docs/specs/y/spec.md` with `Y-1.1` and `**Verified by:** not yet: r` | `run0` from `$D/wt`: `X-1.1 tested x_test.sh` then `Y-1.1 not-yet r`, status 0. `run0` from `R`: only `X-1.1 tested x_test.sh`. A linked worktree reads its own folders |
| e | failure | `R` without `docs/specs` | Status 2; standard output empty; standard error one line starting `trace.sh: not a folder: ` and ending `/docs/specs`; `x_test.sh.ran` absent |
| f | edge | `run0` from `R` with `TRACE_RUNNING` not cleared but set to `/some/other` | Status 2; standard error exactly `trace.sh: already running the tests; a test must pass folders`: the refusal of TRACE-5.4 still comes first |
| g | failure | **Trial break 3**: case a's check run from `P` instead of `R`, in a subshell with its output discarded | The check fails (the output is the decoy's line); outer line `ok   trial-break: the TRACE-5.7 check fails when run from the script's repository` |

### TRACE-5.8: Outside a git repository

Implemented by: T9. `O` and `GIT_CEILING_DIRECTORIES` as under
"trace_test.sh"; the guard runs first. `run0` as in TRACE-5.7, from `O`,
with `GIT_CEILING_DIRECTORIES` exported.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `O` holding `docs/specs/x/spec.md` and `scripts/tests/x_test.sh` | Status 2; standard output empty; standard error exactly the one line `trace.sh: not in a git repository; give <specs> <tests>` (no `fatal:` line from git); `O`'s `x_test.sh.ran` absent; the decoy's `ran` file absent |
| b | edge | `O` empty | As a |
| c | edge | `run0` from `O` with `TRACE_RUNNING=1` instead of cleared | Status 2; standard error exactly `trace.sh: already running the tests; a test must pass folders` |
| d | edge | From `O`, `sh "$P/scripts/trace.sh" docs/specs scripts/tests` with `TRACE_RUNNING` cleared | Status 0; standard output `X-1.1 tested x_test.sh`: with two arguments no repository is needed |
| e | failure | The guard: `git rev-parse --show-toplevel` succeeds in `O` | `FAIL TRACE-5.8: setup: git finds a repository at <path> above $D`, and cases a to d are not run |

## Where the spec is ambiguous, and what was settled

1. **INSTALL-2.1 says every item is `created`**, but INSTALL-2.5 has the
   ruleset `skipped` in that same run without `--ruleset`. Settled: every
   item but the ruleset.
2. **Status words.** The spec names `created`, `updated`, `unchanged` and
   `skipped`, and no word for an item that could not be written (INSTALL-2.4,
   a label `gh` refuses, a ruleset that fails, broken `CLAUDE.md` markers).
   Settled: `failed`, with the reason on standard error and status 1.
3. **The ruleset with `--ruleset` is never `unchanged`.** `protect-main.sh`
   always writes (POST or PUT), so a second run with `--ruleset` reports
   `updated`, against "write nothing for an item that already matches".
   INSTALL-2.2 is read as the run of INSTALL-2.1, without `--ruleset`.
4. **"The workflows name `v0.1.0`"** cannot hold for a workflow that has no
   reason to name Gimli (likely `claude.yml`). Settled: the workflows whose
   template holds `__GIMLI_REF__`, of which `ci.yml` must be one;
   INSTALL-3.2's `updated` applies to those only.
5. **What a label match is.** Settled: same name, ignoring case; colour and
   description are not compared and an existing label is never edited.
6. **"Holds the Gimli entries"** in INSTALL-2.4 has no JSON reader to lean on.
   Settled by the three states of `.claude/settings.json` above: a file setup
   wrote is rewritten for a new ref; any other file is only checked, by
   substrings with white space removed, and never written.
7. **Target files edited by hand.** INSTALL-2 says setup writes the
   templates and workflows; settled that it overwrites a differing copy
   (`updated`), so a target's edits to them are lost. Only `CLAUDE.md`
   outside the markers and an existing `settings.json` are kept.
8. **Carriage returns.** Not in the spec. Settled: compared without them and
   written without them, so a Windows checkout with `core.autocrlf` does not
   turn a second run into `updated`.
9. **INSTALL-1.3's `docs/<name>.md`** is read literally as one path segment.
   That leaves Gimli's nested process docs out of the check:
   `docs/specs/task-routing/spec.md`, `docs/changes/README.md`,
   `docs/changes/_template/*`, `docs/specs/README.md`,
   `docs/architecture/*.md`. The agents cite some of them today, and a target
   repository has none of them, so T5 should cite them through
   `${CLAUDE_PLUGIN_ROOT}` even though INSTALL-1.3 does not force it; once
   cited so, INSTALL-1.2 checks them. A wider rule would need a list of which
   nested `docs/` paths are Gimli's and which the target's; that is a spec
   change, not a test choice.
10. **"Fenced examples of a target repository's own files"** cannot be told
    from other fences by their text. Settled: the word `target` in the
    opening fence's info string marks them.
11. **INSTALL-1.4 and the Verified by lines.** The scope includes
    `docs/specs/`, whose Verified by lines keep the old names by design
    decision 9. Settled: Verified by paragraphs under `docs/specs/` are
    exempt, or the scenario would contradict the deltas.
12. **INSTALL-1.4's scope leaves out `scripts/README.md` and `templates/`.**
    `scripts/README.md` names `gimli-implement` today (T14 updates it), and
    `templates/CLAUDE.gimli.md` reaches every target. The test keeps to the
    spec's list; `templates/CLAUDE.gimli.md` is covered through INSTALL-4.1,
    since it must equal the block in `CLAUDE.md`, which is in scope. T15's
    review covers `scripts/README.md`.
13. **"Stage skill" and `/gimli:setup`.** INSTALL-1.4 forbids short names of
    stage skills only, so `/setup` is not checked. SKILL-2.2's WHEN reads
    "every `skills/*/SKILL.md`", which now includes `skills/setup/`, which has
    no expected stage; its title and requirement speak of stage skills.
    Settled: SKILL-2.2 applies to the eight stage folders; the spec's WHEN
    line could say so.
14. **INSTALL-1.5 "no skill or agent"**: settled as no file at all under the
    two folders.
15. **INSTALL-1.2 "names a file"**: a folder counts, and an empty path is a
    finding.
16. **TRACE-5.8's message and its order against TRACE-5.4** are open in the
    spec. Settled: the refusal while `TRACE_RUNNING` is set comes first, and
    the message is `trace.sh: not in a git repository; give <specs> <tests>`.
17. **"No file's modification time changes"**: files only, not folders, and
    measured outside `.git`.
