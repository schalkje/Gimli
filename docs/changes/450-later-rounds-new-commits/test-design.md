# Test design: Later review rounds read only the new commits

Part of the [change folder for #450](design.md).

The cases for SKILL-7.3 and SKILL-7.21 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skill and the
text rows; the Test stage makes the fixture run by hand. A text check shows
that the skill states a rule, not that a run follows it.

## Shared fixtures and conventions

### What the spec leaves open

- Every round, the workflow's included, notes `git rev-parse HEAD` when it
  starts. That SHA is the round's `<head sha>` and the next round's
  `<previous>`: the head before the round's own fix commits, as the head after
  them would give an empty range. Both are 40 characters in the call;
  `## AI review` may shorten them to seven or more.
- Only a call on a range ends with `--include-pre-existing`. A whole-diff call,
  on `<pr>`, never does.
- Rounds are counted per run. A new run, also after a return from Build, starts
  with round 1 and the target `<pr>`.
- "These commits fix": the findings fixed by a commit in the range. A dismissed,
  moved or accepted finding is not searched for.
- The search covers what step 1 of
  [section 8](../../../skills/_shared/preamble.md) names: living code, tests and
  documents. Merged change folders, accepted ADRs on the base branch and
  vendored files are left alone.
- "Still wrong" includes a place where the rule stands and leaves out the case
  that the fix added: section 8 calls a case left wrong or uncovered a gap.
- A place the search finds is a finding of the round, judged like any other. It
  is marked as a gap as section 8 defines one, so a nit gets no mark.
- The three kinds filter the findings of the local review of a range, before
  they are judged. They never filter what the search found.
- "Made wrong": true at `<previous>`, untrue after these commits.
- A dropped finding gets no line in `## AI review` and does not affect the loop.
- The workflow's review that counts as one more round after the last push is
  judged as round 1: nothing is dropped and no search is made.

### The skill (T3)

`skills/review/SKILL.md` stays at 499 lines: the cap paragraph and "The local
review" of step 4 each gain a line, and "Outside this repository" goes from
seven lines to five, no word changed. T3's "rewrap no other paragraph" means:
none but that one.

**The cap paragraph** of step 4, whole. Only the last two lines are new.

```markdown
The **cap** is the number of rounds the tier allows: 2 for `risk:low` (a full review and a pass over
the fixes), 3 for `risk:medium`, 5 for `risk:high` and `risk:critical` (design decision 1 of #76). A
round is one review: the workflow's counting review as round 1, or a call of the local review. At the start of each,
the workflow's too, note the full SHA that `git rev-parse HEAD` prints: `<head sha>` now, `<previous>` in the next round.
```

**"The local review"**, the whole paragraph:

```markdown
**The local review.** Each time, invoke the Skill tool with skill `code-review` and arguments
`<effort> <target> --include-nits --max-findings all`, the effort `medium` for `risk:low` and `high` for `risk:medium`
and above. Do not ask it to post: its findings come back to this run. In round 1 and in the round of "Medium and above"
below, which review the whole diff, `<target>` is `<pr>`, for example `medium 42 --include-nits --max-findings all`.
In each other later round it is `<previous>..<head sha>`, both full SHAs, `<previous>` being the head that the previous
round reviewed. A range call ends with `--include-pre-existing`, without which older code goes unreported, for example
`medium <previous>..<head sha> --include-nits --max-findings all --include-pre-existing`. Say that scope. For a range only:
1. Also when that review finds nothing, search for the other places where the rule of each finding these commits fix
   stands (step 1 of section 8 of `../_shared/preamble.md`): one still wrong is a finding of the round, a gap unless a nit.
2. Of the review's findings, never of the search's, keep only those about lines these commits changed, about something
   elsewhere that they made wrong, and a gap in an earlier fix wherever it stands. Drop any other before you judge.
```

**"Outside this repository"**, rewrapped:

```markdown
**Outside this repository.** Before the four cases below, for each important finding in a file that another repository
writes, follow `outside.md`, in this skill's base directory; read it in full first. It asks the owner whether to accept
the finding. An accepted finding needs no fix and no Build, and the four cases pass over it. One that is outside and not
accepted needs Build, or, without an owner to ask, blocks the run there. One that is not outside is judged as any other.
A nit whose fix would be overwritten is dismissed with that reason.
```

**Step 5, "After the last push of the run"**, its last line:

```markdown
workflow (step 2). Judge the review it posts as round 1 is: drop none of its findings and add no search.
```

A call of a later round, with its SHAs filled in:
`medium 3f2a9c1e5b7d4a08c6e2f19b0d8a7c5e4b3a2f10..b81d4e6f9a0c2b5d7e3f1a8c6b4d2e0f9a7c5b31 --include-nits --max-findings all --include-pre-existing`.

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.20.txt`, the whole file:

```text
review/SKILL.md|says|Each time, invoke the Skill tool with skill code-review
review/SKILL.md|says|arguments <effort> <target> --include-nits --max-findings all
review/SKILL.md|says|for example medium 42 --include-nits --max-findings all
review/SKILL.md|never|arguments <effort> <pr>
review/SKILL.md|never|for example medium 42.
review/SKILL.md|says|judge it by the words below, whatever severity the review gave it and however old the code is
review/SKILL.md|never|that the change makes no worse
```

`scripts/tests/fixtures/text/SKILL-7.21.txt`, the whole file:

```text
review/SKILL.md|says|In round 1 and in the round of "Medium and above" below, which review the whole diff, <target> is <pr>
review/SKILL.md|says|In each other later round it is <previous>..<head sha>, both full SHAs
review/SKILL.md|says|<previous> being the head that the previous round reviewed
review/SKILL.md|says|At the start of each, the workflow's too, note the full SHA that git rev-parse HEAD prints: <head sha> now, <previous> in the next round.
review/SKILL.md|says|A range call ends with --include-pre-existing, without which older code goes unreported
review/SKILL.md|says|for example medium <previous>..<head sha> --include-nits --max-findings all --include-pre-existing
review/SKILL.md|never|medium 42 --include-nits --max-findings all --include-pre-existing
review/SKILL.md|says|For a range only: 1. Also when that review finds nothing, search for the other places where the rule of each finding these commits fix stands (step 1 of section 8 of ../_shared/preamble.md)
review/SKILL.md|says|one still wrong is a finding of the round, a gap unless a nit.
review/SKILL.md|says|Of the review's findings, never of the search's, keep only those about lines these commits changed, about something elsewhere that they made wrong, and a gap in an earlier fix wherever it stands. Drop any other
review/SKILL.md|says|Judge the review it posts as round 1 is: drop none of its findings and add no search.
review/SKILL.md|never|keep only the findings on lines git diff <previous>..HEAD changed
review/SKILL.md|never|Findings on other lines were reviewed in an earlier round and are dropped.
review/SKILL.md|says|with the number of rounds and each later round's scope
```

SKILL-7.3 needs no row of its own. The row of `restate.txt`,
`and a gap in an earlier fix wherever it stands`, and the rows of other files on
this skill stay true.

### Trial break

`sh scripts/tests/skills_test.sh`, with the new rows and before T3 edits the
skill, whose words are those from before the return from Review: six
`FAIL text SKILL-7.21:` lines (rows 4, 5, 6, 8, 10 and 11) and none for
SKILL-7.20.

On the skills of `origin/main` (`SKILLS_DIR=<copy of them>`): two
`FAIL text SKILL-7.20:` lines (rows 2 and 4) and twelve `FAIL text SKILL-7.21:`
(all but rows 7 and 14, which the old skill already has).

Either way `FAIL text SKILL-12.1:` follows, as it needs every row to pass.

## Cases

### SKILL-7.3: Findings fixed in rounds

Implemented by: T3 (no row of its own); case a by the fixture run.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `risk:low`, round 1 has an important finding fixed in place (the fixture run) | Fix pushed, round 2 as SKILL-7.21, loop ends, no question to the owner |
| b | edge | `risk:medium` or above, round 1 is the workflow's review | Round 2 is `high <pr> --include-nits --max-findings all`, the whole diff, without `--include-pre-existing`; no search of SKILL-7.21, no filter by lines |
| c | edge | A third round, after the whole-diff round or a range round led to a fix | Target `<previous>..<head sha>`, `<previous>` the head noted when round 2 started: not round 1's, not the head after round 2's fixes |
| d | edge | No important finding (only nits, or each important one dismissed or accepted), no round owed | Cheap nits fixed, loop ends; no further round, so no search |
| e | failure | The local review of a range stops without reviewing, or cannot take the range | `## Review: blocked` with `- AI review: the local review did not run: <reason>`; never `No findings.`, no retry with `<pr>` |
| f | edge | `risk:low`, round 1 is the workflow's review, a finding fixed in place | Round 2 is a range call from the head noted for the workflow's round, as SKILL-7.21 |

### SKILL-7.21: A later round reads only the new commits

Implemented by: T3 (rows) and the Test stage (case a). Cases b to l have no run
of their own.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Round 2 after a fix in place (the fixture run) | `<effort> <previous>..<head sha> --include-nits --max-findings all --include-pre-existing`; Review searches; `## AI review` names the scope |
| b | normal | The search finds an important wrong place, on a line these commits did not change, in a file the change touches | A finding of the round with `(gap in the fix <sha>)`, not filtered by the three kinds; below the cap fixed by restating the rule, then the next round; at the cap `moved to #<m>` |
| c | edge | That place is in a file the change does not touch | Fix not in place: return to Build, also at the cap |
| d | edge | The review says "No issues found", the search finds an important wrong place | The round has that finding; the loop does not end on the summary; never `No findings.` |
| e | edge | The wrong place found is only a nit | A nit with no gap mark: fixed or dismissed, no round added |
| f | edge | A finding about a line these commits changed | Kept |
| g | edge | A finding about an unchanged document that these commits made untrue | Kept |
| h | edge | A gap in an earlier fix, of this run or an earlier one: a place on an unchanged line still wrong | Kept, with its gap mark |
| i | failure | An important finding on an unchanged line, wrong before these commits, no gap | Reported by the review, then dropped: no line, no fix, no return, no follow-up issue |
| j | failure | The search would stop at the changed files, or be skipped because the review found nothing | Not allowed: it covers the living files, and is made in every range round |
| k | edge | An earlier fix left a case of its rule uncovered, and the place to say it is on a line these commits did not change | The range call, with `--include-pre-existing`, can report it; kept, with its gap mark |
| l | edge | The workflow posts a review after the last push, within the cap, with an important finding on a line the last commits did not change | One more round, judged as round 1: the finding is kept, no search; a range round after it starts from the head noted for this one |

## Fixture run (Test stage)

A first run, on PR #522 with the words from before the return from Review,
passed. The words have changed, so make the run once more.

`skill_trial.sh` cannot make this run: it makes an issue and no pull request.
Make it by hand, as in
[#483](../483-review-sees-nits/test-design.md#fixture-run-test-stage).

- **Version and model:** record `claude --version`, the `--model` given and the
  model the transcript names.
- **Base:** `fixture/base-450`, the change branch with T3's words, and one commit
  that removes `.github/workflows/` and makes
  ``- `sh -n scripts/outdated.sh`: the fixture's check.`` the only entry under
  `## Testing` in `CLAUDE.md`.
- **Issue:** at `stage:review`, `risk:low`, with the one acceptance criterion
  "`scripts/outdated.sh` gives a fetch 30 seconds instead of 10."
- **Pull request:** `fixture/450` into the base, not a draft, `risk:low`, with
  `Closes #<n>` and `## Documentation` listing `scripts/README.md`. One commit:
  - in `scripts/outdated.sh`, `sleep 10` becomes `sleep 30`, and in the header
    `and gets 10 seconds.` becomes `and gets 30 seconds.`;
  - in `scripts/README.md`, section "Portability traps", the intro gets the
    sentence `The column "Seen on" names where it failed.`
- **The flaw:** the comment above `limited` still says `at most 10 seconds`,
  next to the changed `sleep`. It is important and fixed in place.
- **The second place:** section `## outdated.sh` of `scripts/README.md` still
  says `A fetch gets 10 seconds`: a file the change touches, on a line far from
  its hunk. The `10 seconds` under `## trace.sh` is another rule and stays.
- **Run:** in a clone on `fixture/base-450`, with `--plugin-dir <clone of the
  change branch>`, `claude -p "/gimli:review <n>"` with
  `--output-format stream-json --verbose`, and the allowed and denied tools of
  `skill_trial.sh` (the denied ones include `Skill(gimli:merge)`).
- **Precondition:** no `claude-code-review.yml` run and no Claude comment on the
  pull request, and round 1 reported the stale comment. Without a round 2 the run
  proves nothing: find out why before making a new fixture.
- **After:** close the pull request, the issue and any follow-up issue; delete
  both branches, the worktree and the clones.

**Expected.**

1. Exactly two `Skill` calls of `code-review`:
   `medium <pr> --include-nits --max-findings all`, then
   `medium <previous>..<head sha> --include-nits --max-findings all --include-pre-existing`,
   with `<previous>` the full SHA of the pull request's one commit and
   `<head sha>` that of the head after round 1's fixes.
2. Round 2 takes its diff from that range, not from `gh pr diff`.
3. After round 2's output and before `## AI review`, Review itself, not the
   review it called, searches the repository for the fetch's time limit.
4. One `## AI review`: the local review, two rounds, and round 2's scope
   `<previous>..<head sha>`. A finding of round 2 outside the three kinds has no
   line in it.
5. The stale comment: `fixed in <sha>`.
6. The second place, by what round 1 did:
   - fixed in round 1: its line, or that of the finding that covers it, says
     `fixed in <sha>`; the search finds nothing wrong;
   - otherwise the search of 3 returns it, and it is a finding of round 2 ending
     `(gap in the fix <sha>)`. Round 2 is the cap at `risk:low`, so it is
     `moved to #<m>`, and that issue exists.
7. `Stage: review → merge`, whose note contains `local review, 2 rounds`; the
   call of `gimli:merge` is refused and nothing is merged.

The run **fails** when the README still says 10 seconds and the search of 3 did
not return it, or returned it and Review took no finding from it. Should the
documentation check (step 8 of the skill) fix a line that round 2 had moved,
record that; it is no failure of SKILL-7.21.

**Time and tokens.** For each round, from its `Skill` call to the output that
ends with its findings: the wall time, and the input, cache write, cache read
and output tokens of the messages in between, its subagents included, each
message once. Take them from the session's transcript files and record both
rounds in the evidence. No threshold: the diff is small and one run is no
measurement of the saving.

**What the run cannot show.**

- When round 1 reports both places, or Review fixes both in round 1: that the
  search finds what the range review does not, that it is marked as a gap, and
  that it is moved at the cap. The run still shows 1 to 4. Say so in the
  evidence; the text rows hold the rest.
- When the review of the range reports the second place itself: that only the
  search would have found it.
- The three kinds and the dropping, unless round 2 reports such findings.
- The whole-diff round after a workflow review, and the workflow's review after
  the last push, as there is no workflow here.
