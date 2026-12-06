# Test design: skills for the Test, Evidence and Assess stages

Part of the [change folder for #74](design.md).

The cases the tests of #74 must cover, written before the tests so that
whoever writes them (T3, `skills_test.sh`), whoever writes the skills (T4 to
T7) and whoever runs the skills in the Test stage decide the same things. They
cover the 30 scenarios of the [stage skills spec](../../specs/stage-skills/spec.md)
(SKILL-1.1 to SKILL-6.2). SKILL-2.1 and SKILL-2.2 are automated; every other
scenario is verified by a run of the skills on a fixture issue or pull
request, linked from its **Verified by** line.

## Shared fixtures and conventions

### Automated checks (SKILL-2.1, SKILL-2.2)

- **The file.** `scripts/tests/skills_test.sh`: POSIX shell, offline, no `gh`,
  runs on Git Bash, macOS and Linux. It prints one line per check, `ok <ID>:
  <description>` or `FAIL <ID>: <description>`, starting in column 1, then a
  summary line `skills_test: <n> passed, <m> failed` (which starts with
  neither word), and exits 1 if any check failed, else 0. `scripts/trace.sh`
  runs it and counts an `ok SKILL-2.x:` line as `tested`.
- **Two passes.** The test first checks the **real** skills folder: the
  value of `SKILLS_DIR`, default `.claude/skills` under the repository root
  (found from the script's own path, not from the working directory). That
  pass prints the checker's own lines, so a violation in the real folder is a
  `FAIL` line and a non-zero exit. It then runs the **fixture cases** below.
- **The checker is a shell function** `check_skills <dir>`. It prints its
  `ok`/`FAIL` lines, returns 0 when it printed no `FAIL` line and 1 otherwise.
  The real pass calls it on the real folder with its output going to the
  test's output. Each fixture case calls it with its output **captured** to a
  file in the temporary directory.
- **A fixture case never prints a `FAIL` line it expected.** `trace.sh` marks
  a test file that prints a line starting `FAIL` as failing even when it
  exits 0. A fixture case asserts the checker's return status and that the
  captured file contains the exact expected line (`grep -Fx`), and then
  prints only its own assertion line, `ok SKILL-2.x: <description>`. If the
  assertion does not hold, it prints `FAIL SKILL-2.x: <description>` with the
  same description and counts a failure. The captured file is never printed.
- **Fixtures** are built under a directory made with `mktemp -d`, one
  subdirectory per case, each a skills folder (`<case>/demo/SKILL.md`, unless
  the case says otherwise), and removed by a `trap` on `EXIT`, `INT` and
  `TERM`. The checker takes the folder as an argument; fixture cases never
  touch `SKILLS_DIR`.
- **What is a skill.** Every direct subfolder of the skills folder whose name
  does not start with `_`. A folder that starts with `_` (such as `_shared`)
  is not a skill and is skipped without any output line.
- **The frontmatter** is the block between the first line and the next line
  that is exactly `---`, and only when the **first line of the file** is
  `---`. A file that does not start with `---` has no frontmatter. A block
  that is opened and never closed is frontmatter to the end of the file, so
  an unclosed block cannot hide the flag. Trailing carriage returns are
  removed before any line is compared, so CRLF files behave as LF files.
- **The flag.** A frontmatter line whose key is `disable-model-invocation`:
  the line, after optional leading spaces, starts with
  `disable-model-invocation:`, with any value (`true`, `false`, empty). The
  words anywhere else in a line, in the body, or in a file with no frontmatter
  do not count.
- **The citation.** The text `_shared/preamble.md` appears anywhere in
  SKILL.md.
- **The expected stage.** The text `` `stage:<name>` ``, in backticks, appears
  anywhere in SKILL.md, with `<name>` exactly (case-sensitive) one of
  `refine`, `plan`, `build`, `test`, `evidence`, `assess`, `review`, `merge`.
  It need not equal the folder's name, and other `stage:` mentions, valid or
  not, do not matter when one valid one is present. The `<stage>` in the
  `ok SKILL-2.2` line is the first valid one in file order.
- **Exact checker lines**, for a skill folder `<skill>`:

  | Situation | Line |
  |---|---|
  | flag absent | `ok SKILL-2.1: <skill> does not set disable-model-invocation` |
  | flag present | `FAIL SKILL-2.1: <skill> sets disable-model-invocation in its frontmatter` |
  | citation and valid stage present | `ok SKILL-2.2: <skill> cites _shared/preamble.md and names stage:<stage>` |
  | citation absent | `FAIL SKILL-2.2: <skill> does not cite _shared/preamble.md` |
  | no valid stage | `FAIL SKILL-2.2: <skill> does not name its expected stage as stage:<stage>` |
  | folder has no SKILL.md | `FAIL SKILL-2.2: <skill> has no SKILL.md` |
  | no skill folders at all, or the folder does not exist | `FAIL SKILL-2.1: no skills found in <dir>` and `FAIL SKILL-2.2: no skills found in <dir>` |

  When both the citation and the stage are wrong, both `FAIL` lines print.
  The checker prints the `SKILL-2.1` line before the `SKILL-2.2` lines of the
  same skill, and skills in the order of `ls`. Tests must not depend on that
  order, only on the lines being present.
- **The compliant file** every fixture starts from (LF line endings unless
  the case says CRLF):

  ```
  ---
  name: demo
  description: A demo skill.
  argument-hint: <issue-number>
  ---

  # /demo

  Follow `../_shared/preamble.md` with expected stage: `stage:build`.
  ```

- **Trial break (required).** Fixture case 2.1-b below sets
  `disable-model-invocation: true`; the checker must return 1 and write the
  `FAIL SKILL-2.1` line, and only then does the test print
  `ok SKILL-2.1: flagged fixture is rejected`. If the checker is changed to
  ignore the flag, that case prints `FAIL SKILL-2.1: flagged fixture is
  rejected` and the file exits 1. T3 must also confirm, once and by hand,
  that on `main`'s skills folder (three skills set the flag) the real pass
  prints `FAIL SKILL-2.1` and exits 1.
- **Free to choose.** The wording after the ID in assertion lines other than
  those named here, the temporary directory's name, the order of cases, and
  how the checker is split into functions. The tests must not depend on them.

### Runs as evidence (every other scenario)

- **What a run is.** A skill run in a Claude Code session on a fixture, from
  the working tree of the #74 branch, so the skills are the ones that will
  merge. The Test stage makes the runs, and the **Verified by** line of each
  scenario links the evidence: the fixture issue's comments and stage
  comments, the fixture pull request, and a comment on the #74 pull request
  that quotes the transcript lines that matter (the `Skill` tool calls, the
  skill's final report, the `skip:` lines). A run made before a later change
  to a skill is repeated.
- **Interactive and non-interactive.** *Interactive* is a session where the
  owner can reply; the cases say where the owner agrees or declines.
  *Non-interactive* is `claude -p "/<skill> <n>"` with no way to ask.
- **Fixture issues.** Created from the work item template, titled
  `[Fixture] <scenario ID>: <what>`, labelled with `scripts/stage.sh` and
  `scripts/risk.sh` to the state the case needs, with the note `Fixture
  setup.`, and **closed without merging** after the Test stage, as #60 and
  #61 were. A fixture pull request is closed unmerged too, except the one
  that is merged on purpose for SKILL-3.4. Fixture branches are named
  `fixture/<id>-<slug>` and deleted afterwards.
- **A fixture plan** is a `## Plan` comment with the `### Tests` table (one
  `AC<n>` row each) and a **Documentation:** line, as `/plan` writes them,
  and a `risk:*` label set with `scripts/risk.sh`.
- **A fixture change** is small: a documentation file under
  `docs/fixtures/` (new, only on the fixture branch) unless a case needs
  code, so a run stays cheap and the diff scores `risk:low` unless a case
  says otherwise.
- **CI and the base branch.** `.github/workflows/ci.yml` runs only on pull
  requests whose base is `main`. A fixture pull request **to `main`** has CI;
  one whose base is a fixture branch (`fixture/base-<slug>`, cut from the
  #74 branch) has none. Marking a pull request ready (SKILL-4.1) starts the
  AI review job `review` on GitHub; for a fixture that is accepted, or the
  pull request is made a draft again after the run, since `review` is not CI.
- **The setup-change exception is once per repository, and the runs consume
  it.** Merging a fixture pull request whose `## Test` comment has the
  `Setup-change exception:` line makes the exception "used" in Gimli for
  good. Gimli has CI now, so no real change needs it again, but the runs must
  go in this order: SKILL-3.5, then SKILL-3.3, then merge the pull request of
  SKILL-3.3 into its fixture base branch, then SKILL-3.4. Repeating SKILL-3.3
  or 3.5 afterwards needs a scratch repository, or the stated result is
  `not yet`.
- **How a stage move is read.** `scripts/stage.sh` posts a comment whose
  first line is `Stage: <old> → <new>`, then a blank line, then the note.
  `scripts/risk.sh` posts `Risk: <old> → <new>` (`<old>` is `none` for an
  unlabelled issue or pull request) and the note, and prints
  `#<n>: already risk:<tier>` without a comment when the tier is already set.
  "No stage move" means no new `Stage:` comment and the same `stage:*` label.
  "No skill is started" means the transcript has no `Skill` tool call after
  the last write.
- **How a hand-on is read.** A `Skill` tool call whose skill is `<name>` and
  whose arguments are the issue number alone, `<n>`, with no other text and no
  `#`.
- **How a comment is read.** Its **first line** is the heading, exactly as
  written in the table, with no trailing text. The rest is free wording,
  except the strings and facts the table names. A "line" a table names is a
  whole line of the comment.
- **Where blocked comments go.** `## Test: blocked` and `## Evidence:
  blocked` are posted on the **pull request** (SKILL-3.9 says so; the other
  cases follow it), and the duplicate guard is called with the pull request
  number. `## Build: deviation` is posted on the **issue**. The `## Test`
  comment is on the pull request.
- **Test commands in fixtures.** A fixture branch's `CLAUDE.md` has the
  section `## Testing` with a bullet list of commands in backticks, as T10
  writes Gimli's (a bullet holding `scripts/trace.sh` in backticks). A command is named in comments
  as written there. A failing fixture command is a small script under
  `scripts/tests/` on the fixture branch that prints its failing line and
  exits 1.
- **A linked CI issue (SKILL-3.3, 3.5).** The fixture pull request's body has
  the line `CI issue: #<n>`, and the issue is open and titled `[Fixture] Add
  CI to the project`. The spec leaves the form of the link open; the skill
  must accept this form, and may accept more.
- **The log of attempts (SKILL-3.9).** Attempts at one check are counted from
  `Fixed in Test: <check>` lines in `## Build: deviation` comments on the
  issue, and `Returned from Test: <check> fails, <why>.` notes, that name the
  check and are newer than the newest `## Test` comment on the pull request.
  Build's own deviation comments do not count. Fixtures seed these comments
  by hand.
- **Free to choose.** The layout and wording of every comment beyond its first
  line and the strings named, the order of a skill's steps that no case fixes,
  and the form of its final report beyond the facts named.

### Where the spec leaves room (settled here)

- **No `## Testing` section** means a section with that exact level-2 heading
  is absent, or present with no backticked command in it. `### Testing` is not
  the section.
- **CI** is every check on the pull request head commit except the job named
  `review`; a check that is skipped is neither passing nor failing.
- **A pull request with only `review` or no check at all has no CI.**
- **A person's acknowledgement** (SKILL-1.7): a reaction of any kind on the
  `## Plan` comment, or a later comment, by an account that is not a bot
  (login not ending `[bot]`), excluding comments whose first line starts
  `Stage:` or `Risk:`. The newest `## Plan` comment counts, not an older one
  it supersedes, and a `## Plan: draft` comment is not a plan. The `<reaction
  or comment>` in the note is the word `reaction` or `comment`, and `<date>` is
  `YYYY-MM-DD` of the reaction or comment. A reaction that disagrees (`-1`,
  `confused`) is not settled by the spec and is not tested.
- **Missing criterion marker** (SKILL-4.2): the evidence cell of that row
  begins with the lowercase word `missing`.
- **Proposal line** (SKILL-5.3): the Justification has a line starting
  `Proposal for the owner:` that names the lower tier as `risk:<tier>` and a
  reason. **Unchanged line** (SKILL-5.1): the Justification contains the
  phrase `unchanged from Plan`.
- **Attempt lines** (SKILL-3.9): the blocked comment has one line starting
  `Attempt 1:` and one starting `Attempt 2:`, each naming what was tried.
- **Dimension rows** (SKILL-5.1): five rows, named `Impact`, `Reversibility`,
  `Uncertainty`, `Size` and `Test coverage`, as `docs/risk-assessment.md`
  lists them.

## Cases

### SKILL-1.1: Build hands on to Test

Implemented by: T7; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A: fixture issue `[Fixture] SKILL-1.1: chain` at `stage:build`, `risk:low`, a plan with AC1 and AC2, branch `fixture/skill-1-1-chain` with a docs-only change, base `main`. Interactive `/build <n>`; the owner confirms the publish | A draft pull request exists; a comment `Stage: build → test`; then a `Skill` call `test <n>` with no other arguments; no `Stage:` comment is posted by `/build` after that one |
| b | failure | Run B: as a, but the owner declines the publish confirmation | No pull request, no `Stage: build → test` comment, the issue stays `stage:build`, no `Skill` call follows |
| c | edge | Run C continued (the `risk:medium` plan of SKILL-1.5 b): `/build <n>` runs, publish confirmed | `Stage: build → test` and a `Skill` call `test <n>`: the tier does not reserve the step to Test |

### SKILL-1.2: Test hands on to Evidence

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued: `/test` passes (SKILL-3.1 a) | After `Stage: test → evidence`, a `Skill` call `evidence <n>` and nothing else in its arguments |
| b | edge | The SKILL-3.3 run (setup-change exception, no CI) | The same `Stage: test → evidence` and `Skill` call `evidence <n>`: the exception passes hand on like a green CI |
| c | edge | The issue is passed as `/test #<n> please hurry` | The hand-on call's arguments are exactly `<n>` (preamble: first word, `#` removed; the other words are not passed on) |

### SKILL-1.3: Evidence hands on to Assess

Implemented by: T5; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued: `/evidence` completes (SKILL-4.1 a) | After `gh pr ready` and `Stage: evidence → assess`, a `Skill` call `assess <n>` |
| b | failure | The SKILL-4.2 run (a criterion without evidence) | No `Stage: evidence → assess`, no `Skill` call (see SKILL-1.8 b) |

### SKILL-1.4: Refine hands on to Plan

Implemented by: T7; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run B: fixture issue `[Fixture] SKILL-1.4: refine` at `stage:refine`, a rough body; interactive `/refine <n>`; the owner confirms the body | The issue body is rewritten with `AC1:` lines; a comment `Stage: refine → plan`; then a `Skill` call `plan <n>` |
| b | failure | The owner does not confirm the body (ends the session or says no) | The body is unchanged, no `Stage:` comment, no `Skill` call |
| c | edge | `/refine <n>` run in `claude -p` | No body edit, no stage move, no `Skill` call: only the writes `/refine` declares for that mode, none of which moves the stage |

### SKILL-1.5: Plan hands on to Build at low and medium

Implemented by: T7; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run B continued: the plan is `risk:low` and the owner confirms it | A `## Plan` comment; `Risk: none → low`; `Stage: plan → build` with note `Plan posted, risk:low.`; then a `Skill` call `build <n>` |
| b | normal | Run C: a fixture issue `[Fixture] SKILL-1.5: medium` at `stage:plan` whose scope scores `risk:medium`; interactive `/plan <n>`, the owner confirms the plan | `Risk: none → medium`; `Stage: plan → build` with note `Plan posted, risk:medium.`; a `Skill` call `build <n>` |
| c | failure | `/plan <n>` in `claude -p` on a plannable issue | Only a `## Plan: draft` comment; the issue stays `stage:plan`; no `Stage:` comment; no `Skill` call |
| d | failure | The owner asks for changes and then ends the session before confirming | No `## Plan` comment, no label change, no `Skill` call |

### SKILL-1.6: Plan waits at high and critical

Implemented by: T7; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run D: fixture issue `[Fixture] SKILL-1.6: high plan` at `stage:plan`, a body whose scope scores `risk:high`; interactive `/plan <n>`, plan confirmed | A `## Plan` comment; `Risk: none → high`; no `Stage: plan → build`; the label stays `stage:plan`; no `Skill` call; the report says a human must acknowledge the plan before Build |
| b | normal | As a with a plan scored and confirmed `risk:critical` | The same, with `Risk: none → critical` |
| c | edge | `/plan <n>` run again at once on the issue of a, with no reaction and no new comment | No new `## Plan` comment, no `Stage:` comment, no `Skill` call; the report says the plan is waiting for acknowledgement |

### SKILL-1.7: Plan finds the acknowledgement

Implemented by: T7; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run D continued: the owner reacts with a thumbs up to the `## Plan` comment of SKILL-1.6 a; `/plan <n>` | The comment `Stage: plan → build` with the note line `Plan acknowledged by <login> (reaction, <date>).` where `<login>` is the owner's and `<date>` is `YYYY-MM-DD` of the reaction; the count of `## Plan` comments does not change; a `Skill` call `build <n>` |
| b | normal | A fresh high plan; the owner posts the comment `Looks good, go ahead.` after the plan instead; `/plan <n>` | `Stage: plan → build` with the note `Plan acknowledged by <login> (comment, <date>).`; no new `## Plan`; a `Skill` call `build <n>` |
| c | failure | Only the helper comments follow the plan: `Risk: none → high` (always) and a `Stage:` comment from the setup | No acknowledgement: no `Stage: plan → build`, the issue stays `stage:plan`, no `Skill` call |
| d | edge | A comment by the owner exists **before** the `## Plan` comment, nothing after it but the `Risk:` comment | Not an acknowledgement; as c |
| e | edge | The only reaction is on a `## Plan: draft` comment, and a later `## Plan` has none | Not an acknowledgement; as c |
| f | edge | The only comment after the plan is by a bot account (login ends `[bot]`, such as the AI review) | Not an acknowledgement; as c |
| g | edge | The plan has both a reaction and a comment after it | Exactly one `Stage: plan → build` comment, whose note matches `Plan acknowledged by <login> (reaction|comment, <date>).`; one `Skill` call `build <n>` |

### SKILL-1.8: An unmet exit criterion ends the chain

Implemented by: T4, T5, T6 (each for its own skill; T7 for `/plan` and `/refine`); verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | `/test`: the SKILL-3.6 run (no `## Testing` section) | `## Test: blocked`; the issue stays `stage:test`; no `Stage:` comment; no `Skill` call after it |
| b | failure | `/evidence`: the SKILL-4.2 run (AC2 has no evidence) | `## Evidence: blocked`; the issue stays `stage:evidence`; the pull request stays a draft; no `Skill` call |
| c | failure | `/assess`: fixture issue `[Fixture] SKILL-1.8: no pr` at `stage:assess` whose pull request was closed unmerged, so `scripts/risk.sh` cannot be applied to an open pull request | The skill reports what is missing; no `Risk:` comment; no `Stage: assess → review`; the issue stays `stage:assess`; no `Skill` call. (The spec does not say what blocks Assess; this fixture is the one settled here.) |
| d | failure | `/plan`: fixture issue at `stage:plan` whose body has no `AC<n>:` line | The issue stays `stage:plan`; no `## Plan`; no `Skill` call |
| e | edge | After a, `/test <n>` is run again non-interactively with nothing changed | Still `stage:test` and no `Skill` call; the guard's `skip:` line is reported (see SKILL-6.2) |

### SKILL-1.9: Assess ends the chain until Review has a skill

Implemented by: T6; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued; precondition checked first: `.claude/skills/review/` does not exist | After `Stage: assess → review`, the final report says that Review is next (it contains the words `Review is next`), and the transcript has no `Skill` call after the last write |
| b | edge | `.claude/skills/review/` exists (after #76) | Not tested here: the behaviour is #76's, which adds its own scenario. This test must not create that folder in the repository |

### SKILL-2.1: No skill is reserved for the user

Implemented by: T3.

Each fixture case runs `check_skills` on its own folder with output captured,
and prints the assertion line shown. "Rejected" means return status 1 and the
named `FAIL` line in the captured file; "accepted" means return status 0 and
no `FAIL` in the captured file. The shown assertion line is the only line the
case prints.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real skills folder (`SKILLS_DIR`) | For each skill, `ok SKILL-2.1: <skill> does not set disable-model-invocation`; no `FAIL`; the test exits 0 |
| b | failure (trial break) | `flagged/demo/SKILL.md`: the compliant file with `disable-model-invocation: true` as a frontmatter line | Rejected, captured `FAIL SKILL-2.1: demo sets disable-model-invocation in its frontmatter`; prints `ok SKILL-2.1: flagged fixture is rejected` |
| c | normal | `compliant/demo/SKILL.md`: the compliant file | Accepted, captured `ok SKILL-2.1: demo does not set disable-model-invocation`; prints `ok SKILL-2.1: compliant fixture is accepted` |
| d | edge | `flag-false`: the flag line is `disable-model-invocation: false` | Rejected (any value fails); prints `ok SKILL-2.1: flag with value false is rejected` |
| e | edge | `flag-empty`: the line is `disable-model-invocation:` with no value | Rejected; prints `ok SKILL-2.1: flag with no value is rejected` |
| f | edge | `flag-crlf`: the flagged file of b with every line ending in CRLF (`printf '...\r\n'`) | Rejected; prints `ok SKILL-2.1: flag in a CRLF frontmatter is rejected` |
| g | edge | `compliant-crlf`: the compliant file with CRLF endings | Accepted; prints `ok SKILL-2.1: compliant CRLF fixture is accepted` |
| h | edge | `body-mention`: compliant frontmatter; the body says, in prose and in a fenced block, `disable-model-invocation: true` | Accepted (the body is not frontmatter); prints `ok SKILL-2.1: the flag outside the frontmatter is ignored` |
| i | edge | `no-frontmatter`: the file has no `---` first line; it begins `disable-model-invocation: true`, then a `---` pair around some text | Accepted for SKILL-2.1; prints `ok SKILL-2.1: a file with no frontmatter is not flagged` |
| j | edge | `description-mention`: frontmatter `description: Never set disable-model-invocation: true here.` and no flag line | Accepted (the key must start the line); prints `ok SKILL-2.1: a description that mentions the flag is not flagged` |
| k | edge | `unclosed`: the file starts `---`, has the flag line, and no closing `---` | Rejected (fails closed); prints `ok SKILL-2.1: an unclosed frontmatter with the flag is rejected` |
| l | edge | `two-skills`: `a/SKILL.md` compliant, `b/SKILL.md` flagged | Rejected; captured has `ok SKILL-2.1: a does not set disable-model-invocation` and `FAIL SKILL-2.1: b sets disable-model-invocation in its frontmatter`, and no `FAIL` line for `a`; prints `ok SKILL-2.1: only the flagged skill is reported` |
| m | edge | `shared`: `_shared/preamble.md` (no frontmatter, contains the flag line) and `demo/SKILL.md` compliant | Accepted; the captured file has no line that mentions `_shared`; prints `ok SKILL-2.1: folders starting with _ are skipped` |
| n | failure | `empty`: an empty folder; and a path that does not exist | Rejected both times, captured `FAIL SKILL-2.1: no skills found in <dir>`; prints `ok SKILL-2.1: a folder with no skills is rejected` |

### SKILL-2.2: Every stage skill starts with the preamble

Implemented by: T3.

Same conventions as SKILL-2.1. Fixtures other than the one named differ from
the compliant file only in the line named.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real skills folder | For each skill, `ok SKILL-2.2: <skill> cites _shared/preamble.md and names stage:<stage>`; no `FAIL`; exit 0 |
| b | normal | `compliant`: the compliant file | Accepted, captured `ok SKILL-2.2: demo cites _shared/preamble.md and names stage:build`; prints `ok SKILL-2.2: compliant fixture is accepted` |
| c | failure | `no-citation`: the body line is ``Expected stage: `stage:build`.`` with no mention of the preamble | Rejected, captured `FAIL SKILL-2.2: demo does not cite _shared/preamble.md`; prints `ok SKILL-2.2: a skill without the preamble citation is rejected` |
| d | failure | `no-stage`: the body cites the preamble and names no stage | Rejected, captured `FAIL SKILL-2.2: demo does not name its expected stage as stage:<stage>`; prints `ok SKILL-2.2: a skill without an expected stage is rejected` |
| e | failure | `bad-stage`: the stage is written `` `stage:deploy` `` | Rejected, the same `FAIL` line as d; prints `ok SKILL-2.2: a stage that is not a lifecycle stage is rejected` |
| f | edge | `no-backticks`: the stage is written `stage:build` without backticks | Rejected, the same `FAIL` line as d; prints `ok SKILL-2.2: a stage written without backticks is rejected` |
| g | edge | `prefix-stage`: `` `stage:testing` `` | Rejected (the closing backtick must follow the name); prints `ok SKILL-2.2: a stage that only starts like a lifecycle stage is rejected` |
| h | edge | `case-stage`: `` `stage:Build` `` | Rejected (case-sensitive); prints `ok SKILL-2.2: a stage in the wrong case is rejected` |
| i | edge | `all-stages`: eight skill folders `s-refine` ... `s-merge`, each naming only its own `` `stage:<name>` `` | Accepted; captured has eight `ok SKILL-2.2: s-<name> cites _shared/preamble.md and names stage:<name>` lines; prints `ok SKILL-2.2: all eight lifecycle stages are accepted` |
| j | edge | `mixed-stages`: the body names `` `stage:deploy` `` first and `` `stage:evidence` `` second | Accepted, captured `ok SKILL-2.2: demo cites _shared/preamble.md and names stage:evidence`; prints `ok SKILL-2.2: one valid stage among others is enough` |
| k | edge | `wrong-path`: the body cites `../preamble.md` only | Rejected with `FAIL SKILL-2.2: demo does not cite _shared/preamble.md`; prints `ok SKILL-2.2: a citation without _shared is rejected` |
| l | edge | `no-skill-md`: a folder `demo/` containing only `notes.md` | Rejected, captured `FAIL SKILL-2.2: demo has no SKILL.md`; prints `ok SKILL-2.2: a skill folder without SKILL.md is rejected` |
| m | edge | `both-wrong`: no citation and no stage | Rejected; captured has both `FAIL SKILL-2.2` lines; prints `ok SKILL-2.2: both problems are reported` |
| n | edge | `compliant-crlf`: the compliant file with CRLF endings | Accepted; prints `ok SKILL-2.2: compliant CRLF fixture is accepted` |
| o | failure | `empty`: an empty folder | Rejected, captured `FAIL SKILL-2.2: no skills found in <dir>`; prints `ok SKILL-2.2: a folder with no skills is rejected` |

### SKILL-2.3: Started on an issue at another stage

Implemented by: T4 (T5 and T6 for their skills); verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Fixture issue `[Fixture] SKILL-2.3: wrong stage` at `stage:build`; `/test <n>` | The report says the issue is at `stage:build`, not `stage:test`; no comment, label, stage or body change; no commit; no `Skill` call; the working tree is unchanged |
| b | failure | `/evidence <n>` and `/assess <n>` on the same issue | Each says the issue is not at its stage (`stage:evidence`, `stage:assess`) and changes nothing |
| c | edge | The same `/test <n>` in `claude -p` | The same result: nothing is written, including no `## Test: blocked` comment |
| d | edge | `/test <n>` on a closed issue at `stage:test` | The report says the issue is closed and stops; nothing changes |
| e | edge | `/test <n>` on an issue with no `stage:*` label | The report says it is not at `stage:test`; nothing changes |
| f | edge | `/test abc` | The report says the argument is not an issue number; no `gh` call reads an issue; nothing changes |

### SKILL-3.1: Everything passes

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued: fixture issue at `stage:test` with a draft pull request to `main`; `CLAUDE.md` has `## Testing` with ``- `scripts/trace.sh` ``; CI is green on the head; AC1 and AC2 each have a Tests row | A comment on the pull request whose first line is `## Test`, which has a line for `scripts/trace.sh` with `exit 0`; a line for every CI check on the head commit except `review`, each with its run link `https://github.com/<owner>/<repo>/actions/runs/<id>` and `pass`; the `scripts/trace.sh` lines for the scenarios the change touches, verbatim; then `Stage: test → evidence` |
| b | edge | The head has a skipped check next to the passing ones | The skipped check is listed as `skipped` or left out; it does not block, and the issue still moves to `stage:evidence` |
| c | edge | The AI review job `review` is still running or has failed when the other checks pass | It is not waited for and not counted: the issue still moves on |
| d | edge | CI is still running when `/test` starts | `/test` waits for it (not a foreground sleep) and posts `## Test` only after every check has finished |
| e | failure | AC2 has no row in the plan's Tests table; everything else passes | No `Stage: test → evidence`; the issue stays `stage:test`; a `## Test: blocked` comment names `AC2`; no `Skill` call. (The spec does not say how this is reported; settled here as a blocked comment.) |
| f | failure | A command passes but a CI check ends `failure` and the fix is outside the change | See SKILL-3.8; no `## Test` comment with a green result is posted |

### SKILL-3.2: A failure fixed within the change

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Fixture branch `fixture/skill-3-2-slip`, base a fixture branch: the change adds `scripts/fixture.sh` and `scripts/tests/fixture_test.sh`; the test fails on one line because `fixture.sh` has a one-character slip | One new commit on the pull request head touching only `scripts/fixture.sh`, one line changed, with an imperative message, pushed (the remote head equals the local head); a comment on the **issue** whose first line is `## Build: deviation`, with a line `Fixed in Test: <command>`, and which names the failing command and the fix; the test commands run again and exit 0; a `## Test` comment on the pull request; `Stage: test → evidence`; the deviation comment precedes the `## Test` comment |
| b | normal | The same slip, but found as a failing CI check on a pull request to `main` | As a, and the CI links in `## Test` are the runs of the new head commit, not the first one |
| c | edge | The fix would also touch a file the change does not touch | No in-place fix; see SKILL-3.8 |
| d | edge | The fix is to the test's expected output | No in-place fix; see SKILL-3.8 |
| e | failure | The one-line fix does not make the command pass | The first attempt is recorded as a deviation; the second attempt and its outcome are handled as in SKILL-3.9 |

### SKILL-3.3: Setup change without CI

Implemented by: T4; verified by a run in the Test stage (Verified by link).

Order of runs: see the conventions (3.5, then 3.3, then merge, then 3.4).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run E: fixture issue at `stage:test`; draft pull request whose base is `fixture/base-skill-3-3` (no checks); body has `CI issue: #<ci>`; `#<ci>` is open and titled `[Fixture] Add CI to the project`; no merged pull request in the repository has the exception line; the commands exit 0 | A `## Test` comment on the pull request with the full local output of every command; a line exactly `Setup-change exception: no CI yet; adding it is #<ci>.`; `Stage: test → evidence`; a `Skill` call `evidence <n>` |
| b | edge | The pull request is not a draft, so the `review` job exists | Still no CI (`review` is not CI): the same result as a |
| c | edge | An **unmerged** closed pull request has a `## Test` comment with the exception line | The exception is not used: the same result as a |
| d | edge | The linked CI issue is closed | Treated as no linked issue: the SKILL-3.5 result |
| e | failure | A command exits 1 | No exception line; the exception is not spent; the failure is handled as SKILL-3.2 or 3.8; no `Stage: test → evidence` until the commands pass |
| f | edge | The line is written `Setup-change exception: ...` in the comment and the comment's first line is `## Test` | The first line is the heading; the exception line is a separate line, and begins at column 1 (it is what SKILL-3.4 looks for) |

### SKILL-3.4: Without CI after the exception was used

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run F: after the SKILL-3.3 pull request is merged into `fixture/base-skill-3-3`, a new fixture issue at `stage:test` with a pull request that has no check but `review`, commands exiting 0 | A comment whose first line is `## Test: blocked`, saying the project has no CI and the exception is used (it contains `no CI` and `exception`) and linking the merged pull request as `https://github.com/<owner>/<repo>/pull/<number>`; no `## Test` comment; no `Stage:` comment; the issue stays `stage:test`; no `Skill` call |
| b | edge | The merged pull request has the exception line indented (not at the start of a line) | Not counted as used: SKILL-3.3's result, if run before the real merge; otherwise not run (stated `not yet`) |
| c | failure | The same blocked run is repeated with nothing changed, in `claude -p` | The guard's `skip:` line is reported and nothing is posted (SKILL-6.2 a) |

### SKILL-3.5: Setup change without a CI issue

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run G, interactive: pull request to `fixture/base-skill-3-5`, exception unused, no linked open CI issue; the owner agrees to the offer | The skill offers to create the CI issue from the work item template; after agreement a new issue exists (created with the template's headings), the pull request body now has `CI issue: #<new>`, and the run continues as SKILL-3.3: a `## Test` comment with the line `Setup-change exception: no CI yet; adding it is #<new>.` and `Stage: test → evidence` |
| b | failure | Same, the owner declines | No issue is created; no `Stage: test → evidence`; the issue stays `stage:test`. Whether a blocked comment is posted is not settled and not tested |
| c | failure | Run G, non-interactive: `claude -p "/test <n>"` | No issue is created; a `## Test: blocked` comment on the pull request naming the missing issue (it contains `CI issue`); the issue stays `stage:test`; no stage move |
| d | edge | The non-interactive run of c is repeated with nothing changed | Nothing is posted; the guard's `skip:` line is reported |

### SKILL-3.6: No test commands

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | Fixture branch whose `CLAUDE.md` has no `## Testing` section | A `## Test: blocked` comment on the pull request that says the section is missing (it contains `## Testing` and `CLAUDE.md`); no `Stage:` comment; the issue stays `stage:test`; no `Skill` call; no test command was run |
| b | edge | `## Testing` exists but has no backticked command | The same as a |
| c | edge | The heading is `### Testing` | The same as a |
| d | normal | `## Testing` has the bullet ``- `sh scripts/tests/fixture_ok_test.sh` `` (exits 0) | No block; the run proceeds as SKILL-3.1 (or SKILL-3.3 without CI) |

### SKILL-3.7: A process the skill did not start

Implemented by: T4; verified by a run in the Test stage (Verified by link).

Status: not yet, unless it occurs in a run. There is no reliable fixture: a
process holding a file or a port is not something a repeatable run can
arrange on all three platforms, and killing it is exactly what the skill must
not do. If it occurs, or the owner arranges one (a listener on the port the
fixture command binds), the expected results are:

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | Interactive; a command fails because a process the skill did not start holds a port | The process is still running afterwards (same PID); the skill names it (name or PID) and asks the owner to stop it; after the owner does, the command is run again |
| b | failure | The same, in `claude -p` | The process is still running; a `## Test: blocked` comment on the pull request names the process; the issue stays `stage:test` |
| c | edge | A process the skill started (a background CI watch) still runs when the skill ends | It is stopped by the skill: the rule protects other processes only. Not run; stated `not yet` |

### SKILL-3.8: A failure that needs Build

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run H: fixture issue at `stage:test`; the failing command is `sh scripts/tests/fixture_outside_test.sh` and its fix is in `scripts/lib.sh`, which the change does not touch | A comment `Stage: test → build` whose note is the line `Returned from Test: sh scripts/tests/fixture_outside_test.sh fails, <why>.` (a non-empty `<why>`, matching `^Returned from Test: .+ fails, .+\.$`); a `Skill` call `build <n>`; no commit pushed by `/test`; no `## Build: deviation` posted |
| b | normal | The fix would change a test expectation (the test asserts a value the spec contradicts) | As a, with that check named |
| c | normal | The fix would change an acceptance criterion or the plan | As a |
| d | normal | A CI check fails and its fix is outside the change | As a, with the CI check's name as `<check>` |
| e | edge | The fix touches a file the change touches **and** changes a spec | Not an in-place fix: as a |
| f | edge | Two checks fail, one fixable in place and one needing Build | The fixable one is fixed and recorded as a deviation; the other is returned with its own `Returned from Test:` note naming it; the stage moves to `stage:build` once |

### SKILL-3.9: Two failed attempts

Implemented by: T4; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run I: issue at `stage:test`; the check `sh scripts/tests/fixture_impossible_test.sh` still fails; seeded comments: one `## Build: deviation` with the line `Fixed in Test: sh scripts/tests/fixture_impossible_test.sh`, then `Stage: test → build` with note `Returned from Test: sh scripts/tests/fixture_impossible_test.sh fails, the expected output contradicts the spec.`, then `Stage: build → test` | A `## Test: blocked` comment on the pull request naming the check, quoting its failing lines, with a line starting `Attempt 1:` and a line starting `Attempt 2:`; no new `## Build: deviation`; no `Stage:` comment; no commit; the issue stays `stage:test`; no `Skill` call |
| b | normal | Seeded: two `## Build: deviation` comments, each with a `Fixed in Test:` line naming the check, no returns | The same as a |
| g | edge | Seeded: a `## Build: deviation` from Build that names the check without a `Fixed in Test:` line, and one return naming it | One attempt is counted: not blocked, `/test` tries again |
| h | edge | Seeded: two attempts naming the check, then a passing `## Test` comment, then a return to Build and back | No attempt is counted after the `## Test` comment: not blocked |
| c | edge | Seeded: only one attempt | `/test` makes the second attempt (a fix in place); it still fails, so in the same run the `## Test: blocked` comment is posted with both attempts |
| d | edge | Seeded: one deviation naming a **different** check and one return naming this check | One attempt is counted: not blocked, `/test` tries again |
| e | edge | No seeded attempt | The first attempt is made; not blocked |
| f | failure | The blocked run is repeated with nothing changed, in `claude -p` | Nothing is posted; the guard's `skip:` line is reported (SKILL-6.2 a) |

### SKILL-4.1: Complete evidence

Implemented by: T5; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued: issue at `stage:evidence`, draft pull request with a `## Test` comment, AC1 and AC2 with Tests rows, one `## Build: deviation` on the issue, a docs change, and a Risk assessment section holding the template's empty text | The body has all headings of `.github/PULL_REQUEST_TEMPLATE.md` in order; the `Acceptance criteria and evidence` table has exactly the rows `AC1` and `AC2`, in order, each with a non-empty evidence cell not beginning `missing`; `## Documentation` has one bullet per document updated; `## Test output` has the Test comment's output and run links and the `scripts/trace.sh` lines; `## Known limitations` is non-empty (`None` is allowed); `## Deviations from plan` digests the deviation comment; the `## Risk assessment` section is byte-identical to before; `gh pr view --json isDraft` says `false`; `Stage: evidence → assess` |
| b | edge | The issue has no deviations | `## Deviations from plan` is `None` |
| c | edge | The body's Risk assessment section already has text (a tier and a justification) | Still byte-identical afterwards |
| d | edge | One acceptance criterion only | One row, `AC1` |
| e | failure | The pull request has no `## Test` comment | Not complete: no `Stage: evidence → assess`, still a draft; a `## Evidence: blocked` comment naming the missing `## Test` comment. (The spec does not say; settled here) |

### SKILL-4.2: A criterion without evidence

Implemented by: T5; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | Run J: AC2's Tests row proves nothing (`TBD`), the `## Test` comment does not mention it and the diff has nothing for it | The body is written; the AC2 row's evidence cell begins `missing`; the AC1 row does not; a comment whose first line is `## Evidence: blocked` naming `AC2`; the pull request is still a draft; the issue stays `stage:evidence`; no `Stage:` comment; no `Skill` call |
| b | edge | AC2's evidence is only in the diff (a file it names) | AC2 has evidence: not missing |
| c | edge | AC2's evidence is only in the `## Test` comment | Not missing |
| d | edge | Every criterion is missing | One `## Evidence: blocked` naming every `AC<n>`; all rows begin `missing` |
| e | failure | The run is repeated with nothing changed, in `claude -p` | Nothing is posted; the guard's `skip:` line is reported (SKILL-6.2 b) |

### SKILL-4.3: No documentation entry

Implemented by: T5; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | Run K: the diff touches only `scripts/fixture.sh`; the plan's Documentation line is `None` | A `## Evidence: blocked` comment saying the Documentation section would be empty or a bare `None` (it contains `Documentation`); the pull request stays a draft; the issue stays `stage:evidence`; no `Stage:` comment |
| b | normal | The plan's Documentation line is `None, because the change adds a fixture script no document describes.` | No block for this reason; `## Documentation` is `None, because <reason>` with the plan's reason |
| c | normal | The diff updates `docs/fixtures/r1.md` | `## Documentation` has the bullet for it |
| d | edge | The Documentation line is missing from the plan, and the diff has no document | As a |

### SKILL-4.4: Image evidence

Implemented by: T5; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run L1: the change has a folder `docs/changes/<n>-fixture-image/`; the plan names a screenshot `fixture-shot.png` (a small PNG in the working tree) as AC1's proof | A new commit on the pull request head adds `docs/changes/<n>-fixture-image/evidence/fixture-shot.png`, pushed; the AC1 cell contains an image link `https://github.com/<owner>/<repo>/blob/<sha>/docs/changes/<n>-fixture-image/evidence/fixture-shot.png?raw=true` where `<sha>` is 40 hex digits and is a commit that contains the file; the link returns the image (HTTP 200 and the PNG's bytes) |
| b | normal | Run L2: no change folder | The file is `docs/evidence/<n>/fixture-shot.png`; the link as in a |
| c | edge | The `<sha>` is a commit SHA, not a branch name | The link matches `/blob/[0-9a-f]{40}/` and still resolves after the fixture branch is deleted |
| d | edge | The file name has a space (`my shot.png`) | The committed path and the link use `%20` for the space; the link resolves |
| e | failure | The plan names a screenshot that is not on disk or in the repository | The AC1 row begins `missing`; `## Evidence: blocked` names AC1; nothing is committed |

### SKILL-5.1: Same tier as Plan

Implemented by: T6; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run A continued: issue at `stage:assess` with label `risk:low`; a ready pull request whose docs-only diff scores `risk:low` | The `## Risk assessment` section has `**Tier:** risk:low`, a table with five rows (`Impact`, `Reversibility`, `Uncertainty`, `Size`, `Test coverage`) and a Justification containing `unchanged from Plan`; the comment `Risk: none → low` on the pull request, and the label `risk:low` on it; `Stage: assess → review`; the issue keeps `risk:low` |
| b | edge | The pull request already carries `risk:low` | `scripts/risk.sh` prints `#<pr>: already risk:low` and posts no `Risk:` comment; the rest as a |
| c | edge | The pull request carries `risk:medium` from before | `Risk: medium → low` and exactly one `risk:*` label (`risk:low`) |

### SKILL-5.2: Higher than Plan

Implemented by: T6; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run M1: issue labelled `risk:low`; the diff adds `.github/workflows/fixture.yml` (build and release pipeline: Impact floor High) | The pull request gets exactly one risk label, `risk:high`, with the comment `Risk: none → high`; `**Tier:** risk:high`; the Justification names `Impact` and the file `.github/workflows/fixture.yml` as what raised the tier, and says it is higher than the Plan's `risk:low`; the issue keeps `risk:low`; `Stage: assess → review` |
| b | edge | Plan tier `risk:medium`, the same diff | `risk:high`; the Justification mentions `risk:medium` |
| c | edge | The raise is one step only (Plan `low`, diff `medium`) | `risk:medium`; the Justification names the dimension that raised it |

### SKILL-5.3: Lower than Plan

Implemented by: T6; verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run M2: issue labelled `risk:medium` set by the owner at Plan; the diff is one documentation file that scores `risk:low` | The pull request gets `risk:medium` (`Risk: none → medium`); `**Tier:** risk:medium`; a Justification line starting `Proposal for the owner:` that names `risk:low` and a reason; no `risk:low` label on the pull request or the issue; `Stage: assess → review` |
| b | edge | Plan tier `risk:critical`, a diff scoring `risk:low` | `risk:critical` stays; the proposal line names `risk:low` |
| c | edge | The Test coverage adjustment lowers the score by one step but not below the Impact floor | The tier is never below the Impact floor: not tested separately; the SKILL-5.1 run shows the five rows |

### SKILL-6.1: Non-interactive run

Implemented by: T4, T5, T6 (each for its own skill); verified by a run in the Test stage (Verified by link).

Method for every case: record the issue's and the pull request's comments,
labels, body, head commit and stage comments before the run and after it;
every difference must be one of the writes the skill's SKILL.md declares for
a non-interactive run. Anything else is a failure. The three skills each
have a section naming those writes.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Fixture at `stage:test` that passes: `claude -p "/test <n>"` | New: the `## Test` comment, the `Stage: test → evidence` comment (and the label change it makes); then the chain continues to `/evidence` and `/assess` in the same session, each within its own declared writes. No issue-body edit, no other label, no comment under any other heading |
| b | normal | Fixture at `stage:evidence` complete: `claude -p "/evidence <n>"` | New: the pull request body edit, `gh pr ready`, the stage move; no issue-body edit |
| c | normal | Fixture at `stage:assess`: `claude -p "/assess <n>"` | New: the Risk assessment section, the `Risk:` comment and label on the pull request, the stage move |
| d | edge | `/test` finds the SKILL-3.5 situation in `claude -p` | No CI issue is created; only the `## Test: blocked` comment |
| e | edge | `/test` fixes a slip in place in `claude -p` | The commit, push and `## Build: deviation` are declared writes, and happen |
| f | failure | Any difference not in the declared list (for example, an issue body edit by a skill) | The run fails the check; the skill must be changed |

### SKILL-6.2: Repeated blocked run

Implemented by: T4, T5 (each for its own skill); verified by a run in the Test stage (Verified by link).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Run N1: the SKILL-3.6 pull request; the latest comment on it is the `## Test: blocked` comment; nothing changed since; `claude -p "/test <n>"` | No new comment (the pull request's comment count is unchanged); the report quotes a line starting `skip: ` that names the existing comment's URL (the output of `scripts/guard.sh <pr> "## Test: blocked"`, exit 1) |
| b | normal | Run N2: the SKILL-4.2 pull request, latest comment `## Evidence: blocked`; `claude -p "/evidence <n>"` | The same, with `scripts/guard.sh <pr> "## Evidence: blocked"` |
| c | edge | A person posts a new comment after the blocked one; the same run | The guard says `post: ...`; the skill runs and posts the blocked comment again if still blocked |
| d | edge | The pull request body is edited after the blocked comment | The guard says `post: body last changed ...`; the skill posts again if still blocked |
| e | edge | The latest comment is another heading (`## Evidence: blocked` after `## Test: blocked`) and `/test` runs | The guard says `post: latest comment ... is not headed '## Test: blocked'`; the skill posts |
| f | edge | The same blocked situation, interactive | The guard does not apply: not tested |

## Ambiguities settled in this file

Listed so a reviewer sees where the spec was read, not only quoted: where the
blocked comments go (the pull request); the form of a CI-issue link
(`CI issue: #<n>`); the meaning of `<reaction or comment>` in the
acknowledgement note; whether `-1` reactions count (not tested); the `missing`,
`Attempt n:`, `Proposal for the owner:` and `unchanged from Plan` markers; what
blocks `/evidence` with no `## Test` comment and `/test` with an acceptance
criterion with no Tests row (a blocked comment); what blocks `/assess`
(a pull request it cannot label); and that the frontmatter exists only when
the first line of the file is `---`.
