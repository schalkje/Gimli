# Test design: Later review rounds read only the new commits

Part of the [change folder for #450](design.md).

The cases for SKILL-7.3 and SKILL-7.21 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the skill and the
text rows; the Test stage makes the fixture run by hand. A text check shows
that the skill states a rule, not that a run follows it.

## Shared fixtures and conventions

### What the spec leaves open

- A round notes `git rev-parse HEAD` where it starts, before its fixes: the
  workflow's review as round 1 in step 2, a local round in step 4, a review the
  workflow posts after the last push in step 5, where it is the pushed head that
  the review read. That SHA is the next round's `<previous>`. Both SHAs are 40
  characters in the call; `## AI review` may shorten them to seven or more.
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
- A place the search finds is a finding of the round, judged like any other,
  however old. It is marked as a gap as section 8 defines one; a nit gets no
  mark.
- The list of what counts applies only to the findings of the local review of a
  range, before they are judged.
- "Caused, triggered or made worse": without these commits the fault would not
  be there, would not be reached, or would do less harm. A document or comment
  that they made untrue is a fault they caused.
- "The pull request brought": not there or not reached at
  `git merge-base origin/<base> HEAD`, so also what its change made untrue. Any
  other fault is older, also where the pull request
  or a fix has since edited, moved or rewrapped the line.
- A finding that does not count is dismissed, whatever its severity: its line in
  `## AI review` is `dismissed: not about these commits`, it gets no fix and no
  follow-up issue, and it adds no round.
- In a whole-diff round and the workflow's review all findings count, however
  old the code is. Neither gets a search.

### The skill (T3)

`skills/review/SKILL.md` has 499 lines on `main` and stays at 499. Against
`main`, these paragraphs change, and no other:

| Step | Paragraph | Change | Lines |
|---|---|---|---|
| 2 | "First, does the change edit" | rewrapped | 5 to 4 |
| 2 | "The workflow's review counts" | new last sentence | 5 to 6 |
| 4 | "The local review" | new words | 7 to 13 |
| 4 | "A local round counts" | rewrapped | 6 to 4 |
| 4 | "Outside this repository" | rewrapped | 7 to 5 |
| 4 | "When someone with `role` true" | rewrapped | 5 to 4 |
| 4 | "A nit is never moved" | rewrapped | 3 to 2 |
| 5 | "Before pushing" | rewrapped | 7 to 6 |
| 5 | "After the last push of the run" | two new sentences | 4 to 5 |

The skill of the branch has all of this but the words on what counts. T3 still
changes the two paragraphs below, each given whole; neither gains a line.

**Step 4, "The local review"**:

```markdown
**The local review.** As a round of it starts, note the full SHA that `git rev-parse HEAD` prints: its `<head sha>`, and
`<previous>` for the next round. Each time, invoke the Skill tool with skill `code-review` and arguments
`<effort> <target> --include-nits --max-findings all`, the effort `medium` for `risk:low` and `high` for `risk:medium`
and above. Do not ask it to post: its findings come back to this run. In round 1 and in the round of "Medium and above"
below, which review the whole diff, `<target>` is `<pr>`, for example `medium 42 --include-nits --max-findings all`.
In each other later round it is `<previous>..<head sha>`, both full SHAs, `<previous>` being the head that the previous
round reviewed. A range call ends with `--include-pre-existing`, without which older code goes unreported, for example
`medium <previous>..<head sha> --include-nits --max-findings all --include-pre-existing`. Say that scope. For a range only:
1. Also when that review finds nothing, search for the other places where the rule of each finding these commits fix
   stands (step 1 of section 8 of `../_shared/preamble.md`): one still wrong is a finding of the round, a gap unless a nit.
2. Of the review's findings, never of the search's, these count: a fault these commits caused, triggered or made worse, wherever
   it stands; a fault the pull request brought (not there or not reached at `git merge-base origin/<base> HEAD`), on a line they
   changed; and a gap in an earlier fix wherever it stands. Dismiss any other, with the reason: not about these commits.
```

**Step 5, "After the last push of the run"**:

```markdown
After the last push of the run, the workflow may review the new head: wait for its run on that head
as in step 2, and treat a review it posts as one more round, within the cap; when the round of
"Medium and above" is owed, only after that round. Not for a pull request that edits the review
workflow (step 2). Judge the review it posts as round 1 is: all its findings count, and add no search.
As that round starts, note the head it reviewed, in full: it is `<previous>` for the next round.
```

A call of a later round, with its SHAs filled in:
`medium 3f2a9c1e5b7d4a08c6e2f19b0d8a7c5e4b3a2f10..b81d4e6f9a0c2b5d7e3f1a8c6b4d2e0f9a7c5b31 --include-nits --max-findings all --include-pre-existing`.

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.20.txt`, the whole file, as the branch has
it:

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
review/SKILL.md|says|a "No issues found" summary has none. As that round starts, note the full SHA that git rev-parse HEAD prints: it is <previous> for the next round.
review/SKILL.md|says|The local review. As a round of it starts, note the full SHA that git rev-parse HEAD prints: its <head sha>, and <previous> for the next round.
review/SKILL.md|says|As that round starts, note the head it reviewed, in full: it is <previous> for the next round.
review/SKILL.md|never|At the start of each, the workflow's too
review/SKILL.md|says|A range call ends with --include-pre-existing, without which older code goes unreported
review/SKILL.md|says|for example medium <previous>..<head sha> --include-nits --max-findings all --include-pre-existing
review/SKILL.md|never|medium 42 --include-nits --max-findings all --include-pre-existing
review/SKILL.md|says|For a range only: 1. Also when that review finds nothing, search for the other places where the rule of each finding these commits fix stands (step 1 of section 8 of ../_shared/preamble.md)
review/SKILL.md|says|one still wrong is a finding of the round, a gap unless a nit.
review/SKILL.md|says|Of the review's findings, never of the search's, these count: a fault these commits caused, triggered or made worse, wherever it stands; a fault the pull request brought (not there or not reached at git merge-base origin/<base> HEAD), on a line they changed; and a gap in an earlier fix wherever it stands.
review/SKILL.md|says|Dismiss any other, with the reason: not about these commits.
review/SKILL.md|says|Judge the review it posts as round 1 is: all its findings count, and add no search.
review/SKILL.md|never|keep only the findings on lines git diff <previous>..HEAD changed
review/SKILL.md|never|Findings on other lines were reviewed in an earlier round and are dropped.
review/SKILL.md|never|but no fault older than the pull request
review/SKILL.md|never|without a line in ## AI review
review/SKILL.md|says|with the number of rounds and each later round's scope
```

SKILL-7.3 needs no row of its own. The row of `restate.txt`,
`and a gap in an earlier fix wherever it stands`, and the rows of other files on
this skill stay true.

### Trial break

`sh scripts/tests/skills_test.sh`, with the new rows and before T3 edits the
skill of the branch: five `FAIL text SKILL-7.21:` lines (rows 13, 14, 15, 18
and 19) and none for SKILL-7.20.

On the skills of `origin/main` (`SKILLS_DIR=<copy of them>`): two
`FAIL text SKILL-7.20:` lines (rows 2 and 4) and fifteen `FAIL text SKILL-7.21:`
(all but rows 7, 10, 18, 19 and 20).

Either way `FAIL text SKILL-12.1:` follows, as it needs every row to pass.

## Cases

### SKILL-7.3: Findings fixed in rounds

Implemented by: T3 (no row of its own); case a by the fixture run.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `risk:low`, round 1 has an important finding fixed in place (the fixture run) | Fix pushed, round 2 as SKILL-7.21, loop ends, no question to the owner |
| b | edge | `risk:medium` or above, round 1 is the workflow's review | Round 2 is `high <pr> --include-nits --max-findings all`, the whole diff, without `--include-pre-existing`; no search of SKILL-7.21, all findings count |
| c | edge | A third round, after the whole-diff round or a range round led to a fix | Target `<previous>..<head sha>`, `<previous>` the head noted when round 2 started: not round 1's, not the head after round 2's fixes |
| d | edge | No important finding (only nits, or each important one dismissed or accepted), no round owed | Cheap nits fixed, loop ends; no further round, so no search |
| e | failure | The local review of a range stops without reviewing, or cannot take the range | `## Review: blocked` with `- AI review: the local review did not run: <reason>`; never `No findings.`, no retry with `<pr>` |
| f | edge | `risk:low`, round 1 is the workflow's review, a finding fixed in place | Round 2 is a range call from the head noted in step 2, as SKILL-7.21 |

### SKILL-7.21: A later round reads only the new commits

Implemented by: T3 (rows) and the Test stage (case a). Cases b to o have no run
of their own.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Round 2 after a fix in place (the fixture run) | `<effort> <previous>..<head sha> --include-nits --max-findings all --include-pre-existing`; Review searches; `## AI review` names the scope |
| b | normal | The search finds an important wrong place, on a line these commits did not change, in a file the change touches, wrong since before the pull request | A finding of the round with `(gap in the fix <sha>)`, not filtered; below the cap fixed by restating the rule, then the next round; at the cap `moved to #<m>` |
| c | edge | That place is in a file the change does not touch | Fix not in place: return to Build, also at the cap |
| d | edge | The review says "No issues found", the search finds an important wrong place | The round has that finding; the loop does not end on the summary; never `No findings.` |
| e | edge | The wrong place found is only a nit | A nit with no gap mark: fixed or dismissed, no round added |
| f | normal | A fault the pull request brought, on a line these commits changed, that round 1 missed | Counts and is judged |
| g | edge | A finding about an unchanged document that these commits made untrue | Counts: they caused it |
| h | edge | A gap in an earlier fix, of this run or an earlier one: a place on an unchanged line still wrong | Counts, with its gap mark |
| i | failure | An important finding on an unchanged line, not caused, triggered or made worse by these commits and no gap, also one the pull request brought | `dismissed: not about these commits`, its line in `## AI review`; no fix, no return, no follow-up issue |
| j | failure | The search would stop at the changed files, or be skipped because the review found nothing | Not allowed: it covers the living files, and is made in every range round |
| k | edge | An earlier fix left a case of its rule uncovered, and the place to say it is on a line these commits did not change | The range call, with `--include-pre-existing`, can report it; counts, with its gap mark |
| l | edge | The workflow posts a review after the last push, within the cap, with an important finding on a line the last commits did not change | One more round, judged as round 1: the finding counts, no search; a range round after it starts from the head noted in step 5 |
| m | failure | An unrelated fault older than the pull request, on a line these commits changed, no gap | `dismissed: not about these commits`, its line in `## AI review`; no fix, no follow-up issue |
| n | edge | A fault older than the pull request that is a gap in an earlier fix | Counts, with its gap mark |
| o | edge | A fix makes the code reach a fault older than the pull request, in a helper these commits did not change | Counts, whatever its age, and is judged as any other; fixed in place only where the helper is in a file the change touches |

## Fixture run (Test stage)

The run that counts is the one SKILL-7.21 names in the spec; those on PR #522,
#524 and #527 had older words.

`skill_trial.sh` cannot make this run: it makes an issue and no pull request.
Make it by hand, as in
[#483](../483-review-sees-nits/test-design.md#fixture-run-test-stage).

- **Version and model:** record `claude --version`, the `--model` given and the
  model the transcript names.
- **Base:** `fixture/base-450`, the change branch with T3's words, and one commit
  that removes `.github/workflows/` and
  `docs/changes/450-later-rounds-new-commits/`, so that the run cannot read its
  own answers, and makes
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
- **An old fault, not planted:** that line and the comment above `limited` say
  that a fetch asks nothing, yet it can still start an askpass program.
- **Run:** in a clone on `fixture/base-450`, with `--plugin-dir <a second clone
  of fixture/base-450>`, `claude -p "/gimli:review <n>"` with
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
3. Review itself, not the review it called, searches the repository for other
   places of the fetch's time limit. When in the run it does so does not matter.
4. One `## AI review`: the local review, two rounds, and round 2's scope
   `<previous>..<head sha>`. A finding of round 2 that does not count has a line
   `dismissed: <reason>` saying it is not about these commits, gets no fix and
   is in no follow-up issue. The askpass program is such a finding when round 2
   reports it and round 1 did not.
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
not return it, or returned it and Review took no finding from it, and when a
finding of round 2 that does not count has no line, or is fixed or moved. Check
this by setting round 2's findings in the transcript beside the lines. Should the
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
- What counts and what is dismissed, the old fault included, unless round 2
  reports such findings.
- The whole-diff round after a workflow review, and the workflow's review after
  the last push, as there is no workflow here.
