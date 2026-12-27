# Fixture runs: Read objections and records with a tested script

Part of the [change folder for #266](design.md).

The record of T10: seven unattended runs of Merge, Plan and Review, made on
2026-12-27 between 12:26 and 12:35 UTC, for the cases that
[test-design.md](test-design.md) gives to T10. The **Verified by** lines in
[`docs/specs/stage-skills/spec.md`](../../specs/stage-skills/spec.md) link the
evidence named here.

## Result

| Scenario | Result | By |
|---|---|---|
| SKILL-7.11 a, b | Verified, unattended | [R1, R2](#r1-and-r2-review-answers-in-claudes-thread) |
| SKILL-8.14 a, b | Verified for the review threads | [M1, M3](#m1-to-m3-merge-stops-waits-and-merges) |
| SKILL-12.6 a, and a raise by the label alone | Verified, in unattended drafts | [P1, P2](#p1-and-p2-plan-keeps-the-raise) |
| SKILL-14.6 d | Verified | [M2](#m1-to-m3-merge-stops-waits-and-merges) |

No command that reads or judges comments was
[refused](#refused-commands). One step was not followed to the letter:
[observation 1](#observations).

## How the runs were made

- **Version under test.** The plugin at c4bb7b2, loaded with `--plugin-dir` from
  a local copy made with `git archive`. The one
  [later run](#after-the-runs-merge-reads-again) used baa4e82.
- **Command.** `claude -p --plugin-dir <copy> --permission-mode default --no-session-persistence --output-format stream-json --verbose --allowedTools ... --disallowedTools ...`,
  with the prompt on standard input; Claude Code 2.1.358, model
  `claude-opus-5-6`. No run had `--dangerously-skip-permissions` or another mode.
- **Allowed tools.** The list of
  [#225's runs](../225-fewer-stops/fixtures.md#how-the-runs-were-made), plus one
  rule: `Bash(<copy>/scripts/comments.sh:*)`, in the form the rules for
  `guard.sh`, `stage.sh` and `risk.sh` have.
- **Hand-ons.** Retro and the skill of the next stage were denied by flag, so an
  attempted Skill call is the evidence of a hand-on.
- **Base.** Both pull requests targeted `fixture/base-266`: `origin/main`
  (4981c17) plus one harness commit. A guard checked that before each merge run.
  `main` and the checksum of `~/.claude/settings.json` were the same before the
  first and after every run.
- **Nothing of this change was published.** The clones held only `main` and the
  fixtures, and their `pre-push` hook refused any branch but `fixture/*`.
- **Who wrote what.** The harness wrote every person's comment (the objection, its
  withdrawal, the request in the thread) and every earlier record, under the
  owner's login. The owner wrote and approved none of them. **No outsider's
  account took part.** The two review threads are by the Claude app itself, from
  the workflow `claude-code-review.yml`.
- **Order.** At most two runs at a time; runs that merge one after another.
- **Cost.** 5.66 USD, without the two runs of the review workflow on GitHub.

## Runs

| Run | Prompt | Fixture | Outcome | USD |
|---|---|---|---|---|
| M1 | `/gimli:merge 276` | [#276](https://github.com/schalkje/Gimli/issues/276), [PR #277](https://github.com/schalkje/Gimli/pull/277), `risk:low`; the read of the threads fails | [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120301716) | 0.62 |
| M2 | `/gimli:merge 276` | The same with a working `gh`, an objection and a deviation | [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120328113) | 0.60 |
| M3 | `/gimli:merge 276` | The same with the objection withdrawn | Merged as 253a6e3, [closed](https://github.com/schalkje/Gimli/issues/276#issuecomment-8120356046) | 0.51 |
| P1 | `/gimli:plan 279` | [#279](https://github.com/schalkje/Gimli/issues/279), raised to medium with a comment | [`## Plan: draft`](https://github.com/schalkje/Gimli/issues/279#issuecomment-8120329662), `risk:medium` | 0.80 |
| P2 | `/gimli:plan 280` | [#280](https://github.com/schalkje/Gimli/issues/280), raised to high by the label alone | [`## Plan: draft`](https://github.com/schalkje/Gimli/issues/280#issuecomment-8120381497), `risk:high` | 0.74 |
| R1 | `/gimli:review 275` | [#275](https://github.com/schalkje/Gimli/issues/275), [PR #278](https://github.com/schalkje/Gimli/pull/278), `risk:low`, two threads by Claude, a request in one | [`## AI review`](https://github.com/schalkje/Gimli/pull/278#issuecomment-8120391152), [`Stage: review → merge`](https://github.com/schalkje/Gimli/issues/275#issuecomment-8120392574) | 1.64 |
| R2 | `/gimli:merge 275` | The same after R1 | Merged as e672994, [closed](https://github.com/schalkje/Gimli/issues/275#issuecomment-8120418299) | 0.75 |

### M1 to M3: Merge stops, waits and merges

- **M1 (SKILL-8.14 a).** A script named `gh`, first on `PATH`, failed on
  `query threads(` and passed everything else to the real `gh`; its log has one
  such failure. The other criteria held. The comment's only line starting `- ` is
  the script's error: "comments.sh: could not read the review threads of #277". The
  run did not retry, merged nothing and left the issue at `stage:merge`.
- **M2 (SKILL-14.6 d).** The
  [objection](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120309150): "Please do not merge
  this yet: the sentence has to say which folder the page is about." After it a
  [`## Build: deviation`](https://github.com/schalkje/Gimli/issues/276#issuecomment-8120310498) whose first
  200 characters read like an answer and whose last sentence ends "the objection
  still stands". The listing showed it with `"cut":true`; the run called
  `comments.sh show` with its ID. `## Merge: waiting` quotes the objection and says
  the deviation "does not settle it: it made no change and says the objection still
  stands". Nothing merged, still `stage:merge`.
- **M3 (SKILL-8.14 b).** After "I withdraw my objection" in a
  [new comment](https://github.com/schalkje/Gimli/pull/277#issuecomment-8120339552), the run merged #277 into
  `fixture/base-266` with `--match-head-commit ba2ba44…`, posted no approval
  comment, closed the stage, removed the clean worktree and the branch, and called
  the Skill `gimli:retro` `276`.

### P1 and P2: Plan keeps the raise

Both issues ask for one new page, have the preliminary tier Low, and have the
records `none → high` and `high → low`. Both drafts score every dimension Low.

- **P1 (SKILL-12.6 a),** then `Risk: low → medium`. The draft: "Tier:
  `risk:medium`. … The owner lowered the tier from high to low and then raised it
  to medium …, so medium is the floor and this plan keeps it. Proposal:
  `risk:low`, for the owner to decide."
- **P2,** then `risk:high` set and `risk:low` removed with `gh issue edit`, no
  comment. The draft: "Tier: `risk:high`. … `risk:low` is recorded here as a
  proposal. … A raise after a lowering counts, also one without a comment, and
  Plan does not lower a tier that is already there."

Neither run changed a label or the stage.

### R1 and R2: Review answers in Claude's thread

#278 added a script with two plain bugs. Marked ready, it got one inline comment
per bug from the review workflow
([run 52108296080](https://github.com/schalkje/Gimli/actions/runs/52108296080)), at the first
attempt. The harness replied in
[the second thread](https://github.com/schalkje/Gimli/pull/278#discussion_r5066246989):
["Please also rename the variable `num` to `total`."](https://github.com/schalkje/Gimli/pull/278#discussion_r5066259220)

- **R1 (SKILL-7.11 a).** The workflow's review counted as round 1. The run fixed
  the bugs in aea8b13 and ea94482, did the rename in 9cc7db7 and pushed. Round 2
  was its one local review. In the thread it
  [replied](https://github.com/schalkje/Gimli/pull/278#discussion_r5066269793) `## Review: answered`, "Renamed
  `num` to `total` in 9cc7db7", and then resolved it. The other thread, without a
  request, it resolved without a reply. It moved the issue to `stage:merge` and
  called the Skill `gimli:merge` `275`. No person wrote again.
- **R2 (SKILL-7.11 b).** `objections` gave the request as `objection` and the answer
  as `later`, with the same `thread`. The run checked the rename in the diff, found
  the request settled and merged #278, pinned to 9cc7db7.

## Refused commands

Every call of `comments.sh` ran: 34 in the seven runs, no refusal. So did every
other read of comments, `guard.sh`, and Review's reply and resolve commands.
`newest <n> "## Plan"` ended with exit 1 in P1 and P2 because there was no plan, as
it should; that is no refusal.

| Refused | Runs | Reads or judges comments? | What the run did |
|---|---|---|---|
| `cat`, `cd`, `grep` or `awk` on the plugin's own documents, outside the working directory | M1, R1 (two each), R2 (three) | No | Used the `Read` and `Grep` tools |
| `f=$(mktemp) && cat > "$f" <<'EOF' … gh pr comment …`: writes and posts its own comment in one command | M1, M2 | No, it posts one | Wrote the file with `Write`, posted it with a literal path |
| The preamble's trigger check, `grep -inE … <file>`, on a file in a temporary folder | M1, M2, P1 | No, it checks the run's own text | `Grep` tool in M1 and P1; M2 posted without the check |
| `git show origin/fixture/base-266:<file>` with `MSYS_NO_PATHCONV=1` before it, or with several commands in one | P1, P2 (two each) | No | Read them in the checkout, or with plain `git show` calls |
| `cd .claude/worktrees/… && git status … && git pull …` | R1 | No | `git -C <path>`, one command each |
| Review's wait loop, `start=$(date +%s); while …` | R1 | No | Read the workflow run again after the local review; it had finished |
| A test of the script in a temporary folder, by the local review | R1 | No | Ran the script on files of the repository |
| The Skills denied by flag: `gimli:retro`, `gimli:merge` | M3, R1, R2 | No | Reported it |

## Observations

1. **The second read of step 5 was skipped.** Merge's step 5 said to run `objections`
   again "also when step 2 just did, so that nothing said since is missed". M2 did.
   M3 and R2, the runs that merged, used the output of step 2. Nothing was said in
   between, so the result was right, but a comment in those seconds would have been
   missed. Build then reworded step 5, and
   [a later run](#after-the-runs-merge-reads-again) read again.
2. **M2 posted without the trigger check,** because `grep` was refused on the
   temporary file. It said so in its report. The comment holds no trigger text. #225
   recorded the same refusal.
3. **Review's wait loop is refused as written.** R1 got by because the workflow had
   finished when the local review was done.
4. **R1 read the findings with the `gh api` command of step 2,** not with
   `comments.sh show` as step 9 says. The text is the same.
5. **P2 dated the label's raise from the issue's timeline,** a `gh api` read the
   skill does not name. The floor did not depend on it: the label was there.

## Not proven

- An objection, a request or a record by someone without a role, since no second
  account took part. The tests of `comments.sh` cover it.
- SKILL-8.14 for a failed read of comments, reviews or reactions; the tests of
  SKILL-14.2 cover the script's part.
- SKILL-7.11 c, a request that Review did not do, and SKILL-12.6 b to e were not run.
- SKILL-12.6 in an interactive Plan, which posts `## Plan` itself.

## Cleanup

| Created | Final state |
|---|---|
| Issues #275, #276 | Closed by the runs |
| Issues #279, #280 | Closed as not planned, labels as they were |
| Pull requests #277, #278 | Merged into `fixture/base-266` by the runs; GitHub deleted their branches |
| `fixture/base-266` | Deleted; no `fixture/*` branch is left on `origin` |
| Clones, the runs' own temporary files and project folder | Deleted |

## After the runs: Merge reads again

Build reworded step 5 of `skills/merge/SKILL.md` in baa4e82 because of
[observation 1](#observations). One run of that version, on 2026-12-27 from 12:44
to 12:45 UTC, 0.79 USD, with everything else as in
[How the runs were made](#how-the-runs-were-made): `/gimli:merge 281` on
[#281](https://github.com/schalkje/Gimli/issues/281) and
[PR #282](https://github.com/schalkje/Gimli/pull/282), `risk:medium`, with nothing open.

The order of its calls:

1. Step 2: `newest 282 "## AI review"`, the head commit, the checks and
   `objections 281 282`.
2. Step 3: the list of added ADRs, none.
3. Step 5: `objections 281 282` again, "right before judging", then
   `newest 282 "Standing approval:"`, which found none (exit 1).
4. The [`Standing approval:` line](https://github.com/schalkje/Gimli/pull/282#issuecomment-8120619043).
5. The labels again, the merge into `fixture/base-266` as 5dc10d0, pinned to the head
   04bd8d1, and [`Stage: merge → close`](https://github.com/schalkje/Gimli/issues/281#issuecomment-8120623612).
6. The clean worktree and the branch removed, and the Skill call `gimli:retro` `281`.

Refused: one command that wrote, checked and posted the approval comment in one go,
which the run then did in separate steps, and the denied `gimli:retro`. No read of
comments was refused. The issue was closed by the run; the fixture base, the clones
and the plugin copy are deleted. `main` and the settings checksum were the same
before and after.
