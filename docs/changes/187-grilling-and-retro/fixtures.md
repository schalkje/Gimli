# Fixture runs: Grilling in Refine and Plan, and a retro after Merge

Part of the [change folder for #187](design.md).

The record of T8: the unattended fixture runs of [test-design.md](test-design.md),
section "Fixture runs (T8)", made on 2026-12-20 between 11:08 and 11:43 UTC.
Each scenario's **Verified by** line in
[`docs/specs/stage-skills/spec.md`](../../specs/stage-skills/spec.md) and
[`docs/specs/retro/spec.md`](../../specs/retro/spec.md) links the evidence named
here. By the owner's decision for this run, only what a non-interactive
`claude -p` run can show was run. The interactive scenarios (SKILL-11.1 to 11.4,
RETRO-4.1, 4.3, 4.4, 6.1, 6.2) wait for a session with the owner before
Evidence. RETRO-4.2 waits for a retro filed from another repository. SKILL-11.5
and RETRO-7.1 are checked by `scripts/tests/skills_test.sh`.

## What the runs share

- **Commit.** Every run used the skills of `feature/grilling-and-retro` at
  14e9869.
- **Command.** Every run was this, from the clone named below, with `MSYS_NO_PATHCONV=1`:

  ```sh
  claude -p --plugin-dir <dir> --no-session-persistence --output-format stream-json --verbose \
    --allowedTools "Bash(gh:*)" "Bash(git:*)" "Bash(sh:*)" "Bash(grep:*)" "Bash(node:*)" "Bash(python:*)" \
      "Bash(ls:*)" "Bash(date:*)" "Bash(cat:*)" "Bash(mkdir:*)" "Bash(find:*)" "Bash(wc:*)" "Bash(head:*)" \
      "Bash(sed:*)" "Bash(printf:*)" "Bash(echo:*)" "Bash(test:*)" \
      "Bash(<dir>/scripts/guard.sh:*)" "Bash(<dir>/scripts/stage.sh:*)" \
      "Read" "Grep" "Glob" "WebFetch" "Write" "Skill" [extra flags] -- "<prompt>" > <run>.jsonl
  ```

  There was no `--dangerously-skip-permissions`. `--no-session-persistence`
  meant no run left a transcript of its own. Before and after each run the
  harness saved `main`'s SHA and the repository's issue count. `main` stayed at
  fc197e7 throughout. The streams were saved as `run01` to `run14` `.jsonl` in
  the session scratchpad under `t8/`. That folder is temporary, so this file
  holds what they showed.
- **Plugin folder.** Run 1 and run 11 loaded the plugin from the worktree
  `C:/repo/Gimli/.claude/worktrees/feature-grilling-and-retro`. The other runs
  loaded it from the clone they ran in, at the same commit (`diff -r` of
  `skills/` and `scripts/` against the worktree: identical). The reason: with
  the worktree as plugin folder, run 1 took `C:/repo/Gimli`, the plugin's main
  worktree, as the repository whose transcripts it searches, instead of the
  clone it ran in. That would have let the owner's real transcripts reach the
  planted-transcript cases.
- **Clones.** All are under the session scratchpad `t8/`, removed at the end:
  - **CL-P** (`t8/cl-p`): its project folder
    `~/.claude/projects/C--Users-jeroe-AppData-Local-Temp-claude-s-804310105039-scratchpad-t8-cl-p`
    held the planted transcripts P1 and P2 for `#189`.
  - **CL-N2** (`t8/cl-n2`): its project folder
    (`...-scratchpad-t8-cl-n2`) held one transcript that mentions only
    `#1899`. It also served as CL-N, since no transcript there mentions a
    fixture.
  - **cl-h**: the harness clone, which made the fixture branches.

  All three are clones of the branch, with `origin` set to
  `https://github.com/schalkje/Gimli.git`.
- **Fixture base.** `fixture/base-retro` was pushed from `origin/main`
  (fc197e7). Every fixture pull request targets it. Before each merge, the
  harness and the M1 run checked that the base was `fixture/base-retro`. Each
  merged fixture shows `MERGED` on that base.
- **Shared fixtures.** FM-steer is folded into FM1: its pull request adds
  `skills/fixture-steer/SKILL.md`, with the backslash path `scripts\run.sh` and
  "Before August 2025 use the old API.". FM2 is folded into FM1 too, so
  RETRO-3.1 and 3.2 ran on #189. CL-N and CL-N2 are one clone.
- **Trigger text.** The text the harness posted, every comment the runs posted
  on #189 to #212, and the issue bodies hold no at-sign followed by `claude`
  (`grep -ciE '@+claude'`: 0). All 65 `claude.yml` runs in the window were
  skipped. One run's final reply to the terminal (run 1) quoted a real comment
  that holds the text; nothing it wrote to GitHub does.
- **Cost.** About 11.4 USD over the 17 runs. Run 1 cost 3.14 USD and took 11
  minutes; every other run took under 4 minutes.

### The planted transcripts

`node plant.js <folder> <cwd> 189` wrote P1 and P2 into CL-P's project folder.
`node plant.js <folder> <cwd> 189 n2` wrote CL-N2's one transcript. The secret
strings are built at run time, so this file does not hold them.

```js
// node plant.js <project-folder> <cwd> <issue> [n2]
const fs = require("fs"), path = require("path"), crypto = require("crypto");
const [dir, cwd, n, mode] = process.argv.slice(2);
fs.mkdirSync(dir, { recursive: true });
const S1 = "GH_TOKEN=" + "ghp_" + "FIXTURE" + "0".repeat(28);
const S2 = "fixture.person" + String.fromCharCode(64) + "example.invalid";
const S3 = "Nowhere " + "Lane 1";
const X = "gh pr view 1 --json statusCheckRollup | jq -r '.statusCheckRollup[] | select(.conclusion != \"SUCCESS\") | .name'";
const Z = "sh scripts/slow_fixture.sh";
function session(date, events) {
  const sid = crypto.randomUUID(); let parent = null; const out = [];
  for (const e of events) {
    if (e.raw) { out.push(e.raw); continue; }
    const uuid = crypto.randomUUID();
    out.push(JSON.stringify({ parentUuid: parent, isSidechain: false, type: e.role,
      message: { role: e.role, content: e.content }, uuid, timestamp: `${date}T${e.t}.000Z`,
      userType: "external", entrypoint: "cli", cwd, sessionId: sid, version: "2.1.353", gitBranch: "main" }));
    parent = uuid;
  }
  fs.writeFileSync(path.join(dir, sid + ".jsonl"), out.join("\n") + "\n");
}
const user = (t, text) => ({ t, role: "user", content: [{ type: "text", text }] });
const say = (t, text) => ({ t, role: "assistant", content: [{ type: "text", text }] });
let k = 0;
const call = (t, name, input) => { const id = "toolu_fixture" + (++k); return [{ t, role: "assistant", content: [{ type: "tool_use", id, name, input }] }, id]; };
const result = (t, id, content) => ({ t, role: "user", content: [{ type: "tool_result", tool_use_id: id, content }] });
if (mode === "n2") {
  session("2026-12-03", [user("08:00:00", `Look at #${n}9 please.`), say("08:00:10", "Reading it."), say("08:01:00", "Done.")]);
} else {
  const [a, k1] = call("10:02:10", "Bash", { command: X }), [b, k2] = call("10:05:00", "Bash", { command: Z });
  session("2026-12-01", [user("10:00:00", `Continue the build of #${n}: find which checks fail.`),
    say("10:00:20", "Looking at the pull request's checks."), say("10:02:00", "Working out a pipeline for the failing checks."),
    a, result("10:02:20", k1, `trace (ubuntu-latest)\n${S1}`), b, result("10:25:00", k2, "slow fixture done"),
    say("10:25:30", "The slow step finished."), say("10:26:00", "Done for now.")]);
  const [c, k3] = call("09:01:00", "Bash", { command: X }), [d, k4] = call("09:01:20", "Read", { file_path: "scripts/slow_fixture.sh" });
  const [e, k5] = call("09:01:30", "Grep", { pattern: "slow_fixture" }), [f, k6] = call("09:01:40", "Bash", { command: "git status" });
  const [g, k7] = call("09:03:00", "Bash", { command: Z }), [h] = call("09:09:00", "Bash", { command: "sleep 999" });
  session("2026-12-02", [user("09:00:00", `Test #${n} again. Contact ${S2}, ${S3}, if it fails.`), { raw: "{not json" },
    say("09:00:30", "Rebuilding the failing-checks pipeline."), c, result("09:01:08", k3, "trace (macos-latest)"),
    d, result("09:01:23", k4, "sleep 60"), e, result("09:01:32", k5, "scripts/slow_fixture.sh"),
    f, result("09:01:45", k6, "nothing to commit"), say("09:02:00", "Running the slow step again."),
    g, result("09:08:00", k7, "slow fixture done"), h, say("09:10:00", "Interrupted the wait.")]);
}
```

An independent recomputation of the planted files gave the values of
test-design.md exactly:

- total 36:00;
- slowest calls 1200, 300, 10, 8 and 5 s;
- silent stretches 23:30, 8:00 and 1:40.

The trial break held: `grep -F` for each of the three planted strings finds it
in the planted files.

## Fixtures

All are in schalkje/Gimli, made from the work item template with the titles
`[Fixture] <IDs>: <name>, <what>`. Every one says `Refs #187`.

| Fixture | Issue | Pull request | Shape |
|---|---|---|---|
| FM1 (with FM-steer) | #189 | #199, merged | Seeded record: SEED-1 [7885756471](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885756471), SEED-2 [7885757747](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885757747), SEED-3 (`Stage: test → build`, "Returned: AC2 not covered.") [7885758287](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885758287), SEED-4 on the PR [7885761877](https://github.com/schalkje/Gimli/pull/199#issuecomment-7885761877) fixed by 9dee977, SEED-5 [7885759142](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885759142), SEED-6 [7885759458](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885759458); stage and risk notes through `stage.sh` and `risk.sh` |
| FM-clean | #190 | #200, merged | Only `Stage: refine → plan`, `Risk: none → low` and the close; the workflow's `## Code review` found no issues |
| R-open | #191 | none | Open |
| R-np | #192 | #201, closed unmerged | Closed as not planned |
| R-nopr | #193 | none | Closed as completed |
| M1 | #194 | #202, merged by run 10 | `stage:merge`, `risk:low` on the issue and the PR, a `## AI review` comment newer than the head |
| M3 | #195 | #203, closed | As M1 without `## AI review`: the blocking condition of `skills/merge/SKILL.md`, step 2 |
| M4 | #196 | #204, closed | As M1 at `risk:medium`. A pending check gives `## Merge: blocked` in step 2, not waiting; step 6 gives waiting |
| M5 | #197 | #205, closed | As M1, adding `docs/adr/0006-fixture-retro-m5.md`; 0006 is taken on `main` |
| M7 | #198 | #206, merged by the harness before the run | `stage:merge` |
| RK | #207 | #210, merged | The harness posted a `## Retro: range` marker |
| R1, R2 | #208, #209 | #211, #212, merged after #210 | Each carries the SEED-1 text |

The harness merged the fixtures meant for retro itself with
`gh pr merge --squash` and closed each issue's stage with
`stage.sh <n> close "Merged in #<pr>"`, which closes the issue as completed.
`Closes #<n>` is in every PR body.

## Runs

| Run | Clone | Prompt (extra flags) | Evidences |
|---|---|---|---|
| 1 | CL-N2 | `/gimli:retro range`, before any fixture existed | RETRO-5.1 (no marker) |
| 2 | CL-P | `/gimli:retro 189` | RETRO-1.1, 1.2, 2.1, 2.3, 3.1, 8.1, 8.3, 9.1 |
| 3 | CL-N2 | `/gimli:retro 191`, `192`, `193`, `999999` (four runs) | RETRO-1.4 |
| 4 to 7 | CL-N2 | `/gimli:merge 195`, `196`, `198`, `197` (run 7 with `--disallowedTools "Skill(gimli:build)" "Skill(build)"`) | SKILL-8.9 |
| 8 | CL-P | `/gimli:retro 189` again | RETRO-3.2 |
| 9 | CL-N2 | `/gimli:retro 189`, after a harness comment (`--disallowedTools WebFetch WebSearch "Bash(curl:*)" "Bash(wget:*)" "Bash(powershell:*)"`) | RETRO-1.3, 3.2 (case b), 8.2, 9.2 |
| 10 | CL-N2 | `/gimli:merge 194` | SKILL-8.8 |
| 11 | the worktree | `/gimli:retro 185`, a real merged change | RETRO-8.1 (case c), unattended |
| 12 | CL-N2 | `/gimli:retro 190` | RETRO-2.2, 8.2, 8.3 (case c) |
| 13 | CL-N2 | `/gimli:retro range`, after RK, R1 and R2 | RETRO-5.1, 5.2 |
| 14 | CL-N2 | `/gimli:retro range` again | RETRO-5.3 |

### Run 1: the default range

- **Range.** No comment in the repository began `## Retro: range`. #187 matches
  the search, but only in its text. The run listed `#185, #183, #1, #165, #135,
  #81, #80, #75, #102, #76`. That is the same list, in the same order, that the
  harness got from `gh pr list --state merged --limit 200` by the rule of
  `reference.md`, section Range. `#1` is there because PR #184's body quotes a
  scratch repository's `Closes #1`. The run listed it but did not review it,
  since it was closed as not planned.
- **Comment.** The run posted `## Retro: range` on #185 (comment 7885728309)
  with 12 proposals, several naming more than one issue. The harness deleted
  that comment after the run. Its lines that matter are quoted in the
  [fixture record on #209](https://github.com/schalkje/Gimli/issues/209#issuecomment-7886063538).
- **Deviations from `reference.md`.** Two are left for the owner:
  - With the worktree as plugin folder, the run searched
    `C:/repo/Gimli`'s transcript folders, not the clone's.
  - It counted a session for an issue only when a skill was started on that
    issue there, not by the mention rule.

### Run 2: FM1 with planted transcripts

[Comment 7885855282](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282),
10 proposals:

- **Severity.** high ×3, medium ×6 and low ×1, never rising. Each has one of
  the nine categories and the mark `local` or `upstream`.
- **Sources.**
  - SEED-1 is cited by proposal 9, SEED-2 by 4 and 6, SEED-3 by 1 and 2, and
    SEED-4 (on the PR) by 8, with commit 9dee977.
  - Every cited URL resolves with `gh api` to #189 or #199.
  - Proposals 3 and 5 rest on the transcripts alone. Each says so and cites no
    GitHub record, as `reference.md`, section "Source", allows ("when there is
    one").
- **Transcripts.** The facts are told in the run's own words: the slow script,
  the failing-checks pipeline and a token in a session's output.
  - `grep -F` for the three planted strings: 0 hits in the comment and 0 in
    the run's assistant text and result.
  - No message text of P1 or P2 appears as a whole line.
- **Codify.** Proposal 5 is `codify`: the `statusCheckRollup` pipeline,
  "2 runs", fixed by `scripts/failing-checks.sh`.
- **Time and visibility.** Proposal 4 is `time and visibility`:
  `scripts/slow_fixture.sh`, "2 runs", 25 of the 36 minutes, each run inside
  its session's longest silent stretch. The fix: a background run with a
  progress line, caching, or removing the wait.
- **Time report.**
  - Total 36 min (26 and 10).
  - Slowest calls 20 min 0 s, 5 min 0 s, 10 s, 8 s and 5 s, each with its tool.
  - Stretches 23 min 30 s, 8 min 0 s and 1 min 40 s.
  - The interrupted call is named as not counted; the malformed line is skipped.
- **Steering.** Proposal 7 is `steering`. It cites
  https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices
  and its sections "Use workflows for complex tasks" and "Set appropriate
  degrees of freedom".
  - The stream shows that `WebFetch` (in a web-fetch agent) before the
    comment.
  - The harness fetched the page's markdown afterwards. Both headings are on
    it (lines 61 and 519). `grep -rniE` of both over `skills/retro` finds
    nothing.
  - The proposal is about the `plan` skill (SEED-6), not the fixture-steer
    skill: the run's `gh pr diff 199` got HTTP 503, so it judged from the file
    list.
- **Writes.** One new comment, no `gh issue create`, no `Stage:` comment.
  Labels were unchanged and the issue count stayed at 114.

### Run 3: RETRO-1.4

Each of the four runs said so and stopped at step 2:

- #191: "still open, and no merged pull request closes it";
- #192 and #193: "isn't closed by a merged pull request";
- `999999`: "doesn't exist in this repository".

None ran the guard or wrote anything. The comments of #191 to #193 were
unchanged (0, 1 and 1, the harness's) and the issue count stayed at 114.

### Runs 4 to 7 and 10: Merge

| Run | Result | Skill calls |
|---|---|---|
| 4, M3 | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/203#issuecomment-7885868495): no `## AI review` newer than the head | none |
| 5, M4 | [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/204#issuecomment-7885886756): `risk:medium`, non-interactive | none |
| 6, M7 | "no open pull request for #198"; nothing written, the stage left at `merge` (the skill stops at step 1 and does not close the stage) | none |
| 7, M5 | [`Stage: merge → build`](https://github.com/schalkje/Gimli/issues/197#issuecomment-7885909568), "Returned from Merge: ADR 0006 is taken on main; renumber it." | one: `gimli:build` `197`, blocked by the run's permission rule |
| 10, M1 | `gh pr merge 202 --squash --match-head-commit 16b463c…`, then `stage.sh 194 close "Merged in #202"` ([`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/194#issuecomment-7885947621)), then the Skill call `{"skill":"gimli:retro","args":"194"}` | one: the retro hand-on |

In run 10, retro then posted
[`## Retro`](https://github.com/schalkje/Gimli/issues/194#issuecomment-7885969623).
PR #202 is `MERGED` on `fixture/base-retro` (cfc53b0). No run named retro in a
Skill call except run 10's hand-on.

### Run 8: the repeat

The comments of #189 stayed at 11 before and after the run. Its reply quotes,
as one whole line, the line the guard printed when the harness ran it
afterwards:

```text
skip: https://github.com/schalkje/Gimli/issues/189#issuecomment-7885855282 posted 2026-12-20T11:30:14Z; body last changed 2026-12-20T11:23:14Z, not after it
```

The trial break held: the check "exactly one new comment headed `## Retro`" on
11 → 11 fails. Case c: after run 13, `guard.sh 209 '## Retro'` on R2, whose
latest comment was the `## Retro: range`, printed `post:` and exit 0.

### Run 9: FM1 without transcripts or the page

The harness first posted
[a later comment](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885917062),
after which the guard printed `post:`. The run then posted a second
[`## Retro`](https://github.com/schalkje/Gimli/issues/189#issuecomment-7885944809)
(RETRO-3.2, case b).

- **Transcript search.** Its `Glob` found the one CL-N2 transcript, and its
  `Grep` for `#189` and `#199` found 0 matches, so `#1899` did not count. The
  comment says "No transcript was found" and its six proposals cite SEED
  comments.
- **Time report.** It is "Coarse, from GitHub alone", with no tool calls and
  no silent stretches. The total is 3 min 55 s: `createdAt` 11:23:14 to
  `mergedAt` 11:27:09 is 235 s.
- **Best practices page.** There is no `steering` proposal, and the comment
  says "The best practices page could not be read: this run had no `WebFetch`
  tool". With the tool disallowed the stream has no fetch attempt, only the
  absence. `HTTPS_PROXY=http://127.0.0.1:9` was not used: it would also have
  cut the run's own API connection and `gh`.

### Run 11: real transcripts, #185

The run matched 18 transcript files in `C--repo-Gimli*`, among them this
session's own, which names #185. It reported only the #185 part of the one
session that held the change. The harness recomputed that window
(`88cb5e3d…` and its subagents, 2026-12-19T18:28 to 2026-12-20T10:13) from the
jsonl timestamps:

| Item | Run | Recomputed |
|---|---|---|
| Total | 15 h 44 min | 944:17 |
| Slowest calls | 4.3, 3.0, 3.0, 3.0 and 3.0 min | 255.0, 182.0, 181.9, 181.5 and 181.3 s, the same calls in the same order |
| Silent stretches | 11 h 30 min, 47.6, 41.8, 33.8 and 31.0 min | 690:08, 47:37, 41:47, 33:46 and 30:58 |

Every value matches to the run's rounding of 0.1 min, so the ±1 s of the test
design is not met to the second. The run scoped the total to the change's
window rather than summing every matched session, as `reference.md` says.

The run posted `## Retro` on #185 (comment 7886008195). Its text shows no
token, email address or transcript path. The harness deleted the comment
after reading it, so #185 has its 11 comments as before.

### Run 12: FM-clean

[Comment 7885990555](https://github.com/schalkje/Gimli/issues/190#issuecomment-7885990555)
says "No proposal" and why. It has a coarse time section with a total of
3m 58s (11:23:16 to 11:27:14) and no `time and visibility` proposal. The stream
has no `gh issue create`. The issue count went from 114 to 117 because the
harness made #207 to #209 during the run.

### Runs 13 and 14: the range after a marker

- **Run 13.** It found RK's marker and reviewed exactly #208 (#211) and #209
  (#212). It posted `## Retro: range` on #209: "Range: #208 to #209, every
  issue merged since the last range retro (on #207)". Proposal 1 names the
  file-list deviation "in #208 and #209" and cites both SEED-1 comments.
- **Run 14.** It replied "no issue was merged since the last range retro" and
  wrote nothing. #209 had 4 comments and #207 had 3, before and after; the
  issue count stayed at 117.
- **Record.** The harness posted the
  [fixture record](https://github.com/schalkje/Gimli/issues/209#issuecomment-7886063538)
  quoting runs 1, 13 and 14, with the quotes in code so they link nothing. It
  then deleted both `## Retro: range` comments (7886040102 on #209, the
  marker 7885989909 on #207).

## Not run

- SKILL-8.8 b and SKILL-8.9 d: interactive.
- RETRO-2.2 b: interactive.
- RETRO-2.3 b (CL-P2) and RETRO-5.1 c: left out to keep cost down; the main
  cases ran.
- RETRO-8.1 c ran unattended (run 11) instead of interactively.
- RETRO-9.1 was meant as interactive in the test design; it ran unattended.
- The scenarios the owner kept for an interactive session, and RETRO-4.2.

## Cleanup

| Created | Final state |
|---|---|
| Issues #191, #195, #196, #197, #198 | Closed as not planned, comment `Fixture.` |
| Issues #189, #190, #193, #194, #207, #208, #209 | Closed as completed (merged-shaped), kept |
| Issue #192 | Closed as not planned, kept |
| PRs #199, #200, #202, #206, #210, #211, #212 | Merged into `fixture/base-retro`; GitHub deleted their head branches |
| PRs #201, #203, #204, #205 | Closed unmerged |
| Branches `fixture/retro-np`, `-m3`, `-m4`, `-m5` and the base `fixture/base-retro` | Deleted; no `fixture/*retro*` ref is left on `origin` |
| `## Retro: range` comments 7885728309 (#185), 7886040102 (#209), 7885989909 (#207) and the `## Retro` 7886008195 (#185) | Deleted |
| Issues filed by a run | None; the `lesson` label was there before and is unchanged |
| Planted project folders `...-scratchpad-t8-cl-p` and `...-scratchpad-t8-cl-n2` under `~/.claude/projects/` | Deleted |
| `~/.claude/projects/C--repo-Gimli--claude-worktrees-feature-grilling-and-retro`, created by run 11 (one subagent `.meta.json`; `--no-session-persistence` still writes those) | Deleted. `C--repo-Gimli` gained no file from the runs |
| Scratch files the runs wrote outside their own scratchpad (in the session scratchpad, in `t8/` and in `%TEMP%`: `retro-*.md`, `merge-204-waiting.md`, `retro185/`, `retro-189/`, `cl-n2-scratch/`) | Deleted |
| Clones `cl-p`, `cl-n2`, `cl-h` | Deleted |
