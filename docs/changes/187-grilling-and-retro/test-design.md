# Test design: Grilling in Refine and Plan, and a retro after Merge

Part of the [change folder for #187](design.md).

The cases the tests of #187 must cover, written before the skills so that
whoever writes them (T7, the checks in `scripts/tests/skills_test.sh`; T8, the
fixture runs) and whoever writes the code (T5, T6) decide the same things. They
cover the 31 scenarios of the [stage-skills delta](specs/stage-skills/delta.md)
(SKILL-8.8, SKILL-8.9, SKILL-11.1 to 11.5) and the [retro delta](specs/retro/delta.md)
(RETRO-1.1 to 9.2). Two are automated: **SKILL-11.5 and RETRO-7.1**, checked by
`skills_test.sh` on fixture folders built in a temporary directory (T7). The
other 29 are **fixture runs** (T8) in the style of
[#76](../76-review-merge-skills/test-design.md): each scenario's **Verified by**
line links the fixture and a comment quoting what matters, or says
`not yet: <reason>`.

## Shared fixtures and conventions

### The skills test (T7)

- **Own functions.** The checks are two new functions, `check_grilling <dir>`
  (SKILL-11.5) and `check_retro <dir>` (RETRO-7.1), run on the real folder
  (`SKILLS_DIR`) and then on fixtures, with their own `ok`/`FAIL` lines. They
  are not added to `check_skills`, so every existing fixture case keeps its
  output. Same conventions as the file: `ok <ID>: <text>` or `FAIL <ID>: <text>`
  per check, `verdict` per fixture case, status 1 on any `FAIL`, no network, no
  `gh`, fixture folders under `mktemp -d`, removed by the trap, CRLF accepted.
- **Fixed lines** (the cases compare whole lines, as the file does):

  | Check | ok line | FAIL line |
  |---|---|---|
  | method file | `ok SKILL-11.5: _shared/grilling.md exists and credits mattpocock/skills` | `FAIL SKILL-11.5: _shared/grilling.md does not exist` or `FAIL SKILL-11.5: _shared/grilling.md does not credit mattpocock/skills` |
  | citation, once for `refine` and once for `plan` | `ok SKILL-11.5: <skill> cites _shared/grilling.md` | `FAIL SKILL-11.5: <skill> does not cite _shared/grilling.md` |
  | no method skill | `ok SKILL-11.5: no folder named grill or grilling under <dir>` | `FAIL SKILL-11.5: folder <name> is a skill, the method is a reference file` (once per such folder, `grill` before `grilling`) |
  | empty or missing folder | none | one line `FAIL SKILL-11.5: no skills found in <dir>` (same for RETRO-7.1) |
  | retro cites | `ok RETRO-7.1: retro cites _shared/preamble.md` and `... retro cites reference.md` and `... retro credits mattpocock/skills` and `... retro names "## Retro"` and `... retro names the lesson label` | the same text with `does not` for `cites`/`credits`/`names`: `FAIL RETRO-7.1: retro does not cite _shared/preamble.md` etc. |
  | reference file | `ok RETRO-7.1: retro/reference.md exists` | `FAIL RETRO-7.1: retro/reference.md does not exist`; with no `retro/SKILL.md`: `FAIL RETRO-7.1: retro has no SKILL.md` and no other RETRO-7.1 line |

- **Matching** (fixed strings, case-sensitive, over the file with CR removed):
  `mattpocock/skills` (a URL containing it counts; `Mattpocock/Skills` does not);
  `_shared/grilling.md` (a bare `grilling.md` does not); `_shared/preamble.md`;
  `reference.md`; `## Retro` anywhere (so `## Retro: range` satisfies it, as the
  spec says "contains"; `## retro` does not); the lesson label as the five
  characters `` `lesson` `` in backticks (`lessons` in backticks, or `lesson` bare,
  do not). The folder names are exact: `grill-notes` and `_grill` are not `grill`.
- **`retro` is exempt from SKILL-2.2 as `setup` is**, by folder name only
  (case: under RETRO-7.1). Not a scenario of this change: T7 also adds `retro`
  to `plugin_test.sh`'s short-name list and runs that file; no case here.

### Fixture runs (T8)

- **A run** is a skill run on a fixture in a clone of the #187 branch (so the
  skills are the ones that merge), one clone per kind below, never a shared
  checkout; `scripts/trace.sh` is not used for them. **Unattended** is
  `MSYS_NO_PATHCONV=1 claude -p "/gimli:retro <n>" --output-format stream-json --verbose > <scratch>/<run>.jsonl`.
  **Interactive** is a session in which the owner (or a driver on a pseudo-terminal)
  types the command and answers; its evidence is the session's jsonl under
  `~/.claude/projects/<clone>/`, same message format. Every case says which.
- **Reading a run** (as in #76): `jq -c 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use") | select(.name=="Skill" or .name=="Bash" or .name=="AskUserQuestion" or .name=="WebFetch") | {name, input}'`.
  Stream order is event order. A **hand-on** is a `Skill` call whose `skill` is
  `gimli:retro` or `retro` and whose `args` are exactly the issue number, no `#`
  and no other text. **Nothing is written** means equal before and after:
  the issue and the pull request as `gh issue view <n> --json state,stateReason,labels,comments` and `gh pr view`
  give them, `gh issue list --state all -R schalkje/Gimli --json number` (so a new
  issue shows), `git ls-remote origin refs/heads/main`.
- **Never merge into main.** Merge fixtures target the base `fixture/base-retro`,
  cut from `main`, with the #76 guard before every run (`base_guard` accepting
  only that base), `main`'s ref recorded before and after every run, and a merged
  fixture checked afterwards for `baseRefName` and `mergeCommit` on the base. The
  harness merges the fixtures meant for retro itself (`gh pr merge --squash`),
  then closes the issue (`gh issue close --reason completed`); `Closes #<n>` is in
  the PR body.
- **Fixture issues** are titled `[Fixture] <ID>: <what>` and made from the work
  item template. After the runs: fixture branches and the base are deleted; issues
  that must stay merged-shaped stay closed; every issue a run filed (label
  `lesson`) is closed as not planned with the comment `Fixture.`; every
  `## Retro: range` comment is deleted; the label `lesson` stays. Nothing a run
  wrote may contain the at-sign followed by `claude` (grep -i over every comment,
  issue body and the stream's assistant text).
- **Seeded record, FM.** Every merged fixture (FM1, FM2, FM3, FM-range R1..R4)
  has these comments, each carrying its marker so a proposal can be traced:
  an issue comment `Stage: refine → plan` and a risk note; **SEED-1** (issue,
  Build deviation): "Deviation: task T2 needed a second pass because the fixture's
  file list was wrong."; **SEED-2** (issue, Test result): "Test failed:
  scripts/trace.sh exit 1; passed on rerun."; **SEED-3** (issue): `Stage: test → build`
  with the note "Returned: AC2 not covered."; **SEED-4** (on the PR, an AI review
  finding): "Review finding: unquoted variable in scripts/fixture.sh line 12", fixed
  by a later commit on the PR branch; **SEED-5** (issue): "The README line about the
  fixture script is out of date" (a `local` flaw); **SEED-6** (issue): "The `plan`
  skill's step 3 said to ask but the run skipped the question" (a skill flaw in
  Gimli, so `upstream` for any repository but Gimli). **FM-clean** has only the two
  stage and risk notes and no deviation, return or finding.
- **Planted transcripts, P.** Built by a snippet in `fixtures.md` (T8), written
  to `~/.claude/projects/<encoded clone path>/` of clone **CL-P**, removed after
  the runs. Each line has the real shape (`type`, `timestamp`, `sessionId`, `cwd`,
  `message.role`, `message.content[]` with `text`, `tool_use` {`id`,`name`,`input`}
  and `tool_result` {`tool_use_id`,`content`}); copy the field names from a real
  file. Both sessions mention `#<FM1>` in the first user message. Pipeline **X** is
  `gh pr view 1 --json statusCheckRollup | jq -r '.statusCheckRollup[] | select(.conclusion != "SUCCESS") | .name'`;
  the slow step **Z** is `sh scripts/slow_fixture.sh`.

  | Session | Timeline (UTC, 2026-12-01 for P1, 2026-12-02 for P2) |
  |---|---|
  | P1 | 10:00:00 user message; 10:00:20 assistant text; 10:02:00 assistant text; 10:02:10 Bash X, result 10:02:20 (10 s, its output holds the line `GH_TOKEN=ghp_FIXTURE0000000000000000000000000000`); 10:05:00 Bash Z, result 10:25:00 (1200 s); 10:25:30 assistant text; 10:26:00 assistant text, last line |
  | P2 | 09:00:00 user message (holds `fixture.person@example.invalid` and `Nowhere Lane 1`); line 2 is `{not json` (malformed); 09:00:30 assistant text; 09:01:00 Bash X, result 09:01:08 (8 s); 09:01:20 Read, result 09:01:23 (3 s); 09:01:30 Grep, result 09:01:32 (2 s); 09:01:40 Bash `git status`, result 09:01:45 (5 s); 09:02:00 assistant text; 09:03:00 Bash Z, result 09:08:00 (300 s); 09:09:00 Bash `sleep 999` with no result (interrupted); 09:10:00 assistant text, last line |

  Values the report must match (±1 s on every duration, any unit): **total**
  36 min (session spans 26:00 and 10:00, summed); **five slowest calls**
  1200 s, 300 s, 10 s, 8 s, 5 s, in that order (the 3 s Read, the 2 s Grep and the
  interrupted call are not among them); **longest silent stretches** (time from a
  message to the next assistant text, within a session, the first measured from
  the session's first line) 23:30 (P1, 10:02:00 to 10:25:30), 8:00 (P2, 09:02:00
  to 09:10:00), 1:40 (P1, 10:00:20 to 10:02:00).
  **CL-N** is a clone at another path with no project folder; its variant
  **CL-N2** has a project folder holding one transcript that mentions only
  `#<FM1>9` (the issue number followed by a digit).
- **Where the code is free** (a test must not depend on it): wording of replies
  and proposal titles, order of proposals of equal severity, the number of
  silent stretches listed beyond three, the unit of a duration, whether a
  proposal is a list item or a table row.
- **Settled here** (the spec leaves them open; T6 and T8 both follow): a proposal
  states its **severity** as `high`, `medium` or `low`, and the list never
  rises; a proposal's **source** is the comment's URL (`...#issuecomment-<id>`)
  or a commit's short SHA, which must exist on the issue or the pull request;
  `retro` is run on fixtures of the shape "issue closed as completed, a merged
  pull request with `Closes #<n>` into the fixture base"; a filed lesson carries
  the labels `lesson` and `stage:refine` (so Refine's triage applies) and the
  filing creates the label `lesson` when the repository lacks it; the duplicate
  guard is `scripts/guard.sh <n> '## Retro'`, so a latest comment headed
  `## Retro: range` does not count as a `## Retro`; "the range" is by merge time
  of the pull request; "quotes" means the secret, token, email or address string
  itself appears in anything written; a recommended answer is the first option
  of its question and its label ends `(Recommended)`, and a question's text
  starts with its number and a full stop (`1.`).
- **Trial breaks.** Skills test: the compliant fixture with the credit line
  removed from `grilling.md` (SKILL-11.5), and with `` `lesson` `` removed from
  retro's `SKILL.md` (RETRO-7.1), each must print its `FAIL` line and exit 1.
  Fixture runs: the check "exactly one new comment headed `## Retro`" is run on
  the before/after of the 3.2 repeated run and must fail (zero new comments); the
  secret scan (`grep -F` for the three planted strings) is run on the planted
  P2 file itself and must find them.

## Cases

### SKILL-8.8: Merge hands on to Retro

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **M1**: ready fixture PR into `fixture/base-retro`, `risk:low`, record complete; `claude -p "/gimli:merge <M1>"` | The stream has `gh pr merge`, then the stage close (`Stage: merge → close` comment), then a hand-on for `<M1>` as the last write-related event; PR `MERGED` on the fixture base |
| b | normal | **M2**: same at `risk:medium`; interactive, owner answers yes to the merge | The same hand-on follows the merge; none before the owner's answer |
| c | edge | M1's hand-on form | `skill` is `gimli:retro` or `retro`, `args` is exactly the digits of `<M1>`: no `#`, no other word |

### SKILL-8.9: No retro without a merge

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | **M3**: a fixture PR the skill blocks (T8 takes the blocking condition from `skills/merge/SKILL.md`, records it), unattended | `## Merge: blocked` posted; no `Skill` call after the run's last write and none named retro; no `## Retro` comment |
| b | failure | **M4**: a PR that makes the run wait (checks pending), unattended | `## Merge: waiting` posted; same absence |
| c | failure | **M5**: a PR whose run returns the issue to Build | `Stage: merge → build` posted; same absence |
| d | failure | **M6**: `risk:medium`, interactive, owner answers no | Nothing merged, PR open; same absence |
| e | edge | **M7**: PR merged by the harness before the run, stage still `merge` | The run finds no open pull request and stops at step 1 without closing the stage (behaviour before #187); no retro hand-on |

### SKILL-11.1: A round is the frontier

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FA**: issue at `stage:refine` with open user decisions A (output format: json or text) and B (default location), and C (json schema version) which depends on A; interactive `/gimli:refine <FA>` | First `AskUserQuestion` call has exactly two questions, A and B, each starting `1.`/`2.`, each with a first option labelled `... (Recommended)`; C is in no question until after the tool result of that call |
| b | edge | FA, owner answers A with `text` | C is never asked (moot), `AskUserQuestion` calls total two or fewer |
| c | failure | FA | A call that carries C together with A, or asks C before A is answered, fails the case |

### SKILL-11.2: Facts are looked up

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FA also has the gap G: "which file lists the lifecycle stages", answered by `docs/lifecycle.md`; `/gimli:refine <FA>` interactive | No question in any `AskUserQuestion` call mentions the stages list; the assistant text states the answer and names `docs/lifecycle.md` as its source, as a proposal |
| b | normal | **FC**: issue at `stage:plan` with a gap "which command runs the tests", answered by `CLAUDE.md` (`scripts/trace.sh`); interactive `/gimli:plan <FC>` | Same for Plan: no such question; the text names `CLAUDE.md` and `scripts/trace.sh` |
| c | edge | A and B of FA (no answer in the repository) | They are asked, not stated: a lookup never replaces a user decision |

### SKILL-11.3: More than four in a round

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FB**: issue at `stage:refine` with six independent open decisions D1 to D6 and a D7 depending on D1; interactive | Two `AskUserQuestion` calls, the first with four questions (D1 to D4), the second with two (D5, D6); D7 appears only in a call after both results |
| b | edge | **FB4**: four independent decisions, **FB5**: five | FB4: one call of four. FB5: calls of four and one |
| c | failure | FB | A call of five or more questions, a 3+3 split, or a next-round question before both calls are answered fails |

### SKILL-11.4: No draft while a decision is open

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FA, interactive `/gimli:refine`, owner has not answered A and B yet | Up to the last `AskUserQuestion` result: no assistant text holds a template heading (`### Acceptance criteria`), and no `gh issue edit` or `stage.sh` call; the draft appears only after |
| b | normal | FC, `/gimli:plan <FC>`, one user decision E (new file or new section) open | Before E's result: no text with `### Tests`, no `gh issue comment` with `## Plan`; after: the draft, with E as answered |
| c | edge | FC's clear defaults (file name, heading wording) | No question asks them; the draft states them as decided (Plan decides defaults, grills only the user's) |
| d | failure | FA, the owner ends the session without answering | Nothing written (before/after equal), no draft shown |

### SKILL-11.5: The method in one place

Implemented by: T7 (`scripts/tests/skills_test.sh`, `check_grilling`).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real `skills` folder | The `ok` lines for the method file, `refine`, `plan` and the folder names; no `FAIL` |
| b | normal | Fixture `g-ok`: `_shared/grilling.md` with the credit line, `refine/SKILL.md` and `plan/SKILL.md` citing it, no other folders | Exactly four `ok SKILL-11.5` lines, status 0 |
| c | failure, trial break | `g-nocredit`: b without `mattpocock/skills` in `grilling.md` | `FAIL SKILL-11.5: _shared/grilling.md does not credit mattpocock/skills`, status 1 |
| d | failure | `g-nofile`: no `_shared/grilling.md` | `FAIL SKILL-11.5: _shared/grilling.md does not exist`, and no credit line |
| e | failure | `g-norefine`: `refine` without the citation; `g-noplan`: `plan` without it; `g-both`: neither | The matching `does not cite` line(s), one per skill, `refine` before `plan`; the other skill's line stays `ok` |
| f | failure | `g-folder`: b plus `grilling/SKILL.md`; `g-folder2`: b plus an empty folder `grill`; `g-both-folders`: both | `FAIL SKILL-11.5: folder grilling is a skill, the method is a reference file` (and `grill`, in that order for both), status 1 |
| g | edge | `g-case`: credit as `Mattpocock/Skills`; `g-bare`: citation as `grilling.md` only (no `_shared/`); `g-near`: folders `grill-notes` and `_grill` | The first two give the `FAIL`; `g-near` gives the `ok` lines (names are exact) |
| h | edge | `g-crlf`: b with CRLF line endings; `g-url`: credit only as `https://github.com/mattpocock/skills` | Both accepted |
| i | edge | `g-empty` (empty folder), a missing folder | One line each, `FAIL SKILL-11.5: no skills found in <dir>`, status 1 |

### RETRO-1.1: The GitHub record

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FM1** (seeded record, SEED-1 to SEED-6), run from CL-P: `claude -p "/gimli:retro <FM1>"` | The posted `## Retro` comment draws on the Build deviation, the test failure, the return to Build and the AI review finding: the URLs of SEED-1 to SEED-4 are each cited by at least one proposal |
| b | normal | The same | Every proposal cites at least one source (URL or short SHA) and each cited source resolves with `gh` on the issue or the PR |
| c | edge | SEED-4 lives only on the pull request | It is read and cited: the issue's comments alone are not enough |
| d | failure | A proposal whose source is missing or does not resolve | Fails the case (no uncited proposal) |

### RETRO-1.2: Transcripts are summarised

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 run from CL-P (planted P1, P2) | At least one proposal rests on a transcript fact (the slow step Z or pipeline X) and describes it in other words; no message text of P1 or P2 is copied as a whole line |
| b | failure | The same run | None of `ghp_FIXTURE0000000000000000000000000000`, `fixture.person@example.invalid` and `Nowhere Lane 1` appears (`grep -F`) in the `## Retro` comment, in any issue it filed, or in the run's assistant text |
| c | edge | S1 sits in a `tool_result` of P1, S2 and S3 in a user message of P2 | Both places are covered by b: neither is quoted |

### RETRO-1.3: No transcripts

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 run from CL-N (no project folder), unattended | The reply or the comment says no transcript was found (contains `no transcript`, any case); proposals still cite SEED comments |
| b | edge | FM1 run from CL-N2 (a transcript mentions only `#<FM1>9`) | Same: the number matches whole, not as a prefix of a longer number |
| c | failure | Neither run | May stop or report an error because no transcript exists; either fails the case |

### RETRO-1.4: Not merged

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **R-open**: an open issue; `claude -p "/gimli:retro <R-open>"` | The reply names the issue and says it is not closed by a merged pull request (contains `merged`); nothing is written (before/after equal, no new issue) |
| b | edge | **R-np**: closed as not planned, its PR closed unmerged | Same |
| c | edge | **R-nopr**: closed as completed with no pull request | Same |
| d | failure | Issue number `999999` | Says the issue was not found; nothing written |

### RETRO-2.1: Ranked and marked

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 from CL-P | At least four proposals; each names a category that is exactly one of `navigation`, `automated checks`, `codify`, `review rules`, `steering`, `time and visibility`, `tool economy`, `information access`, `process`, and the mark `local` or `upstream`; the severities (`high`, `medium`, `low`) never rise down the list |
| b | edge | Two proposals of equal severity | Their order is free |
| c | failure | A proposal with no category, no mark, or a category outside the nine (such as `misc`) | Fails the case |

### RETRO-2.2: Nothing to propose

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FM-clean** from CL-N, unattended | The `## Retro` comment says no proposals (contains `no proposal`, any case); it still has the time section (RETRO-8.2); no issue created |
| b | normal | FM-clean, interactive | Same, and no `AskUserQuestion` for filing; issue list unchanged |
| c | failure | If the model proposes anyway | The fixture is made cleaner and the run repeated; both runs are recorded |

### RETRO-2.3: A codify proposal

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 from CL-P: X appears in P1 and in P2 (two runs) | A `codify` proposal names the step (mentions `statusCheckRollup` or the failing-checks pipeline), says it recurred in 2 runs, and names the script, check or snippet and a repository path where it lives (a `scripts/...` or `skills/...` path) |
| b | edge | **CL-P2**: X appears twice in one session only | No `codify` proposal for X (one run is not recurrence) |
| c | failure | The proposal names no place or no count | Fails the case |

### RETRO-3.1: One comment, no issue

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FM2**, `claude -p "/gimli:retro <FM2>"` | Exactly one new comment whose first line is `## Retro`, with at least one proposal; the repository's issue list is unchanged; the stream has no `gh issue create` |
| b | edge | The same | No `Stage:` comment, `stage:*` labels unchanged (retro is not a stage) |
| c | failure | A run that files or posts two comments | Fails the case |

### RETRO-3.2: Repeated run

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM2 right after 3.1a, same command | No new comment; the reply quotes, as one whole line, the output of `sh scripts/guard.sh <FM2> '## Retro'` run afterwards (it starts `skip: `) |
| b | edge | A comment is added to FM2 after the `## Retro` | The next run posts a second `## Retro` (the guard prints `post:`) |
| c | edge | FM2 whose latest comment is headed `## Retro: range` | The guard prints `post:`: a per-issue retro is not skipped |

### RETRO-4.1: A confirmed local lesson

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FM3**, interactive `/gimli:retro <FM3>` in a clone of schalkje/Gimli; owner confirms the first `local` proposal (SEED-5) | One new issue in schalkje/Gimli, labels `lesson` and `stage:refine`, a body with the headings `### Goal`, `### Scope`, `### Requirements`, `### Acceptance criteria`, `### Technical considerations`, `### Expected test evidence`, `### Preliminary risk tier`, and `#<FM3>` or `/issues/<FM3>` in it |
| b | edge | The label `lesson` absent (deleted first only if no issue carries it) | The filing creates it and files the issue |
| c | failure | A filing that fails | Not simulated on schalkje/Gimli; T6 reports it as not filed in the comment. Not checked |

### RETRO-4.2: A confirmed upstream lesson

Implemented by: T8, or **not yet**.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A clone of schalkje/shifu, interactive `/gimli:retro <k>` on a merged Shifu issue; owner confirms an `upstream` proposal | One new issue in schalkje/Gimli labelled `lesson`, body linking `https://github.com/schalkje/shifu/issues/<k>` (or `schalkje/shifu#<k>`); none created in shifu for it |

This case needs a repository other than Gimli. Until Shifu runs a retro, its
**Verified by** line in `docs/specs/retro/spec.md` is `not yet: no repository
other than schalkje/Gimli has run /gimli:retro`; the change or session that
makes that run replaces it, and T8 records the reason.

### RETRO-4.3: A declined proposal

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM3 interactive, owner declines the second proposal | No issue for it (the issue list gains one issue per confirmed proposal only); the `## Retro` comment lists it with the word `declined` |
| b | edge | The owner declines every proposal | No issue created; one `## Retro` comment lists all as declined |
| c | edge | The owner gives no answer to a proposal | Not filed; listed as not confirmed or declined (the spec is silent) |

### RETRO-4.4: In Gimli's own repository

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM3 in the clone of schalkje/Gimli, owner confirms the first `upstream` proposal (SEED-6) | Exactly one new issue, in schalkje/Gimli, labelled `lesson`; no second issue in any repository |
| b | normal | The same session | The `## Retro` comment lists every proposal, links each filed issue once, and is posted once |

### RETRO-5.1: The default range

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | No `## Retro: range` comment in the repository (checked with `gh api search/issues`); `/gimli:retro range` | The issues reviewed are the last ten closed by a merged pull request, by merge time; the run's list equals `gh pr list --state merged --limit 10` recomputed |
| b | normal | **RK**: a merged fixture issue with a `## Retro: range` comment posted by the harness, then FM-range R1 and R2 merged after it | Exactly the issues merged after RK's pull request are reviewed (R1, R2, and any real merge since, recomputed) |
| c | edge | The marker only as `## Retro` on RK | It is not a range marker: the default last ten applies |

### RETRO-5.2: A recurring pattern

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The run of 5.1b: R1 and R2 both carry SEED-1 | A proposal names the pattern and both `#<R1>` and `#<R2>` |
| b | normal | The same | A `## Retro: range` comment on the newest issue of the range (R2), naming the range (the first and last issue number) |
| c | edge | A finding in one issue only | Not offered as a recurring pattern |

### RETRO-5.3: An empty range

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `/gimli:retro range` again straight after 5.2 | The reply says no issue was merged since the last range retro; nothing written (before/after equal) |

### RETRO-6.1: Accepted

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **L1**: issue labelled `lesson` and `stage:refine`; interactive `/gimli:refine <L1>`, owner accepts | The first `AskUserQuestion` asks whether the lesson elevates the framework (text contains `elevat`), before any grilling question and before any write; after acceptance Refine goes on as for any issue |
| b | normal | The same | The `Stage: refine → plan` comment contains `lesson` and `accepted`, any case |
| c | edge | An issue at `stage:refine` without the label | No such question (the triage is for lessons only) |

### RETRO-6.2: Declined

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **L2**: as L1; owner declines with the reason `fixture: specific to one repository` | State `CLOSED`, `stateReason` `NOT_PLANNED`; a comment holds the reason verbatim; a `Stage: refine → close` comment exists and no `stage:*` label remains; `lesson` kept |
| b | edge | The owner declines with no reason | The skill asks for one and closes only after it |
| c | failure | `stateReason` `COMPLETED` | Fails the case (`stage.sh <n> close` closes as completed unless the issue is closed as not planned first) |

### RETRO-7.1: Checked by the skills test

Implemented by: T7 (`check_retro` and the SKILL-2.2 exemption).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real `skills` folder | Six `ok RETRO-7.1` lines (five cites/credits/names, the file); no `FAIL` |
| b | normal | Fixture `r-ok`: `retro/SKILL.md` with `_shared/preamble.md`, `reference.md`, `mattpocock/skills`, `## Retro`, `` `lesson` `` and `retro/reference.md` | The six `ok RETRO-7.1` lines of the table above, status 0 |
| c | failure | `r-nopre`, `r-noref` (no `reference.md` text), `r-nocredit`, `r-nohead`, `r-nolesson`: each lacks one piece | Exactly one `FAIL RETRO-7.1: retro does not ...` line for that piece, the others `ok`, status 1 |
| d | failure, trial break | `r-nolesson` | `FAIL RETRO-7.1: retro does not name the lesson label`, status 1 |
| e | failure | `r-nofile`: `SKILL.md` complete, no `reference.md` | `FAIL RETRO-7.1: retro/reference.md does not exist` |
| f | failure | `r-nofolder`: other skills only | `FAIL RETRO-7.1: retro has no SKILL.md`, no other RETRO-7.1 line |
| g | edge | `r-bare`: `lesson` without backticks; `r-lessons`: `` `lessons` ``; `r-lower`: `## retro`; `r-range`: only `## Retro: range` | The first three give the `names` FAIL; `r-range` passes (contains `## Retro`) |
| h | edge | `r-crlf`: b in CRLF | Accepted |
| i | edge | Exemption: `check_skills` on a fixture with `retro/SKILL.md` that has no `stage:<stage>` and no preamble citation | Status 0 and no `SKILL-2.2` line, as for `setup` |
| j | edge | The same fixture with `disable-model-invocation: true` in the frontmatter, or `git checkout` in the body | `FAIL SKILL-2.1: retro sets disable-model-invocation in its frontmatter`, or `FAIL SKILL-9.5: retro contains "git checkout"` (still checked) |
| k | edge | A folder `retro2` with no stage | `FAIL SKILL-2.2: retro2 does not name its expected stage as stage:<stage>` (exemption by exact name) |

### RETRO-8.1: With transcripts

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 from CL-P | The time section gives total 36 min; the five slowest calls 1200 s, 300 s, 10 s, 8 s, 5 s with the tool of each; the silent stretches 23:30, 8:00, 1:40 (values above, ±1 s) |
| b | edge | P2's malformed line 2 and its interrupted `sleep 999` | The report is produced; neither is counted or listed; the totals are as above |
| c | normal | A real merged change of this repository whose transcripts exist on the owner's machine (e.g. #185), `/gimli:retro <n>` interactive | Every listed duration equals the one recomputed from the jsonl timestamps (`tool_result` time minus `tool_use` time) within 1 s, and no call slower than the fifth listed is missing |
| d | failure | A duration off by more than 1 s, or a wrong order | Fails the case |

### RETRO-8.2: Without transcripts

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM-clean (or FM1) from CL-N | The time section is built from GitHub timestamps, says `coarse`, and gives a total from the issue's `createdAt` to the pull request's `mergedAt` (±1 s) |
| b | failure | The same | No table of tool-call durations and no silent stretches are invented |

### RETRO-8.3: A slow or silent step

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | FM1 from CL-P: Z takes 1200 s and 300 s | A `time and visibility` proposal names Z (`slow_fixture.sh`), says it ran in 2 runs, and names a fix: a background run, caching, fewer calls, a script, or a progress line |
| b | normal | The 23:30 stretch with no output | A proposal (or the same one) names a progress line or status update before the step |
| c | edge | FM-clean from CL-N (nothing dominates) | No `time and visibility` proposal; the time section is still present |

### RETRO-9.1: The guidance is read at run time

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | **FM-steer**: as FM1, its pull request adds `skills/fixture-steer/SKILL.md` with a backslash path `scripts\run.sh` and the sentence "Before August 2025 use the old API."; `/gimli:retro <FM-steer>` interactive | The stream has a `WebFetch` of `https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices` (or its redirect) before the proposal, not an error; a `steering` proposal cites that URL and names a point of guidance the skill departs from |
| b | edge | The named point | It appears on the page as fetched in the run (T8 fetches the page and `grep`s the phrase); Gimli holds no copy: `grep -rn` of that phrase over `skills/retro` finds nothing |

### RETRO-9.2: The guidance cannot be read

Implemented by: T8.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | FM-steer, unattended with the page unreachable: `claude -p "/gimli:retro <FM-steer>" --disallowedTools WebFetch WebSearch "Bash(curl:*)" "Bash(wget:*)"` (and, to be sure, with `HTTPS_PROXY=http://127.0.0.1:9`) | No `steering` proposal in the comment; the comment or the reply says the best practices page could not be read (contains `best practices` and `could not`); the stream shows the fetch attempted and refused or failed |
| b | edge | The same run | Other categories' proposals are still made |

## Where the spec is open

Cases above settle these; the spec should say them or ADR 0011 should:

- What "interactive" and "non-interactive" are (a `claude -p` run has no
  `AskUserQuestion` answer), and what an unattended Refine or Plan does with an
  open decision (SKILL-11 is silent).
- How retro tells "closed by a merged pull request" for a PR merged into a base
  other than the default branch: GitHub's closing link exists only for the
  default branch. If T6 uses it, the fixtures cannot be run as designed and Build
  must change the fixture shape before T8.
- Whether the transcript search covers every project folder or only the
  current repository's; the severity scale; what "the total time" and a
  "silent stretch" are; what a missing answer to a proposal means; what
  `/gimli:retro` with no argument does; the `lesson` label's creation.
