# Tasks: Later review rounds read only the new commits

Part of the [change folder for #450](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T5 | The cases, the skill and its text checks, the final review |
| B | T2 | The spec |
| C | T4 | The document |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/450-later-rounds-new-commits/test-design.md`
- **Covers:** SKILL-7.3, SKILL-7.21
- **Status:** done

Write the exact words that the paragraph "The local review" in step 4 of the Review skill
gets, for decisions 1 to 4 of `design.md`. `SKILL.md` has 499 lines and must stay below
500, so the paragraph keeps its number of lines or the file loses some elsewhere in step 4.
Write the exact rows of the new file `scripts/tests/fixtures/text/SKILL-7.21.txt`, and the
changed rows of `SKILL-7.20.txt`, whose call and example name `<pr>`. Say which rows fail on
the skill of `origin/main`.

Design the fixture run of the Test stage by hand, as in
`docs/changes/483-review-sees-nits/test-design.md`, "Fixture run (Test stage)": a pull
request at `risk:low` without workflows, so that round 1 is the local review of the whole
diff. Plant one important flaw that a review at effort `medium` surely finds and that is
fixed in place, so that round 2 follows. Also plant a second place, in a file the change
touches, where the same rule is wrong, in such a way that it is worth seeing whether
Review looks for it. Say what the run must show: the arguments of both `code-review`
calls, the search for the other places, the scope in `## AI review`, and the time and
tokens of both rounds; and what it cannot show when round 1 already reports both places.

After the return from Review: decisions 7, 8 and 9 of `design.md` are new and 1 and 4 changed.
Put them in the words of the skill, the rows, the cases and the fixture run: the call of round 2
then ends with `--include-pre-existing`. Still 499 lines at most.

After the second return from Review: decisions 10 to 12 of `design.md`, in the words of the skill,
the rows and the cases. The rule on what counts is restated as a whole, in every place. Describe
the change of the skill against `main`, with every rewrapped paragraph. The base of the fixture
also removes this change folder, so that the run cannot read its own answers. Its expected result
on Review's search says no order, as the skill asks for none.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-7.3, SKILL-7.21
- **Status:** done

Apply the delta to the stage skills spec. SKILL-7.21 goes after SKILL-7.20.

After the return from Review: apply the changed delta to SKILL-7.3 and SKILL-7.21, its Verified by
line included, as the run on PR #522 was made with the old words.

After the second return from Review: apply the changed delta to SKILL-7.3 and SKILL-7.21, both
Verified by lines included.

### T3: Give a later round the new commits in the Review skill

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `skills/review/SKILL.md`, `scripts/tests/fixtures/text/SKILL-7.20.txt`, `scripts/tests/fixtures/text/SKILL-7.21.txt`
- **Covers:** SKILL-7.3, SKILL-7.21
- **Status:** done

In step 4, write the words of `test-design.md`, and write the text rows. `SKILL.md` stays
below 500 lines; rewrap no other paragraph. Run `sh scripts/tests/skills_test.sh`.

After the return from Review: the new words and rows of `test-design.md`. Still 499 lines at most.

After the second return from Review: the new words and rows of `test-design.md`. Still 499 lines at most.

### T4: Update the document on the AI review

- **Stream:** C
- **Depends on:** none
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/ai-review.md`
- **Covers:** none
- **Status:** done

In "Behaviour worth knowing", the bullet "Local review", replace the sentence that starts
"A later round looks only at the fixes" by what decisions 1, 3 and 4 of `design.md` say, in
two or three sentences: a later round reads only the commits since the previous round,
Review itself looks for the other places of a fixed rule, and which findings count. Keep
what it says about the whole-diff round of `risk:medium` and above, with its links. Link to
`specs/stage-skills/spec.md#scenario-skill-721-a-later-round-reads-only-the-new-commits`.

After the return from Review: in the same bullet, decisions 7 and 9 of `design.md`. The sentence
that starts "It does not ask for findings on code from before the change" is true of a whole-diff
round only, and the three kinds are of the local review's findings, not of Review's own search.

After the second return from Review: in the same bullet, decisions 10 and 11 of `design.md`.

### T5: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4
- **Kind:** review
- **Complexity:** low
- **Owns:** none
- **Covers:** SKILL-7.3, SKILL-7.21
- **Status:** todo

Read the whole diff against the criteria of the issue, the delta and `design.md`. Search
`skills/` and `docs/`, merged change folders aside, for another place that says what a
later round reads or which of its findings count.

After the return from Review: read the whole diff again, with decisions 7, 8 and 9.

After the second return from Review: read the whole diff again, with decisions 10 to 12.
