# Tasks: Try a rewritten rule on cases before Review sees it again

Part of the [change folder for #530](design.md).

Build starts the tasks `scripts/tasks.sh` names, several at once when they
are in different streams, and sets each task's status in the commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T3, T6, T8 | The cases, the script and its test, the final review |
| B | T2 | The spec |
| C | T4, T7 | The skills and their text checks |
| D | T5, T9 | The other documents |

### T1: Decide the cases

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/530-rule-tried-on-cases/test-design.md`
- **Covers:** SKILL-16.1, SKILL-16.2, SKILL-16.3, SKILL-16.4, SKILL-16.5
- **Status:** done

Decide the cases of `scripts/gap-record.sh` with their exact output and exit status, for
decisions 4 to 8 of `design.md`: the notes as Review writes them (`skills/review/SKILL.md`, step 6),
several returns, a return before the newest move to Test, a note edited or written by someone
without a role (`scripts/comments.sh` decides that), line ends, a list marker or bold type before a
line, an empty or placeholder value, no file, an unreadable file, and a failed read.

Write the exact words for the skills (decisions 1 to 4 and 9) and the rows of the text checks,
`scripts/tests/fixtures/text/SKILL-16.1.txt` and `SKILL-16.3.txt`, and say which rows of
`restate.txt` change. `skills/build/SKILL.md` has 345 lines and stays below 500.

Design the fixture run of the Test stage by hand: an issue returned to Build with a gap in an
earlier fix of a small rule that stands in one or two documents, on a plan without a change folder,
so that the run is short. Say what it must show: the cases, both lines in the deviation comment,
the script's exit 0 before the push, and no question to the owner. Keep the answers out of what the
run can read.

### T2: Apply the spec delta

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-16.1, SKILL-16.2, SKILL-16.3, SKILL-16.4, SKILL-16.5
- **Status:** done

Apply the delta to the stage skills spec. SKILL-16 goes after SKILL-15.

### T3: Write the script and its test

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/gap-record.sh`, `scripts/tests/gap_record_test.sh`, `scripts/lib.sh`
- **Covers:** SKILL-16.2, SKILL-16.3, SKILL-16.4, SKILL-16.5
- **Status:** done

Write `scripts/gap-record.sh` as decisions 5 to 8 say. It reads the records with `comments.sh`,
as `merge-check.sh` does, and never calls `gh` itself. Write the test for the cases of
`test-design.md` first, with a stub for `gh`, in the form of the other script tests: a line per case
that names its scenario, and trial breaks that show that the cases notice a changed rule. It runs in
`sh` on Linux and in Git Bash, without `jq` where the other scripts do without it. In `lib.sh` only
the list of scripts in the header comment changes, when the script loads it. Both new scripts are
executable in git, as the others are.

### T4: Ask for the cases and the check in the skills

- **Stream:** C
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** low
- **Owns:** `skills/_shared/preamble.md`, `skills/build/SKILL.md`, `skills/build/delegating.md`, `scripts/tests/fixtures/text/SKILL-16.1.txt`, `scripts/tests/fixtures/text/SKILL-16.3.txt`, `scripts/tests/fixtures/text/restate.txt`
- **Covers:** SKILL-16.1, SKILL-16.3
- **Status:** done

Put the words and rows of `test-design.md` in place, each action in the step where it is taken
(Principles in `docs/architecture/README.md`).

### T5: Describe the script and list it

- **Stream:** D
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `scripts/README.md`, `CLAUDE.md`, `README.md`
- **Covers:** none
- **Status:** done

As "Where it lands" in `design.md` says: a section `gap-record.sh` in `scripts/README.md` after
`guard.sh`, in the form of that section, with what it reads, when the record is needed, what counts
as the record and the exit statuses; its test under "Tests"; its name in the list of `lib.sh`, and
where `CLAUDE.md` and `README.md` list the helpers.

### T6: Review the whole change

- **Stream:** A
- **Depends on:** T2, T3, T4, T5, T7, T8, T9
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** SKILL-16.1, SKILL-16.2, SKILL-16.3, SKILL-16.4, SKILL-16.5
- **Status:** todo

Read the whole diff against the issue, the design and the spec. Try the rule of decision 6 and the
record of decision 4 on cases of your own, at least twelve, with the script itself: can a return
with a gap pass without the record, and can one without a gap be held up? Check that the skills,
the spec and `scripts/README.md` say the same, and that Build cannot push before the check.

After the return from Test: read what changed since `0780092`, and apply it to a return with and
without a change folder. Are the cases in the deviation comment in both, and only there?

After the return from Review: read what changed since `3a9a4f0` with the same eyes. This is itself
a return with a gap in an earlier fix: try the rule of decision 6 on cases, as the packet asks. Then
apply the changed skill words to a return with and without a change folder, one where a person drops
the finding, and one where the third call still finds a wrong case.

### T7: Put the cases in the deviation comment

- **Stream:** C
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** low
- **Owns:** `skills/_shared/preamble.md`, `skills/build/SKILL.md`, `skills/build/delegating.md`, `scripts/tests/fixtures/text/SKILL-16.1.txt`, `docs/specs/stage-skills/spec.md`, `docs/changes/530-rule-tried-on-cases/specs/stage-skills/delta.md`, `docs/changes/530-rule-tried-on-cases/test-design.md`
- **Covers:** SKILL-16.1
- **Status:** done

After the return from Test: in the fixture run Build wrote `Cases tried: 12.` and the cases nowhere.
Decision 12 of `design.md`: the cases stand in the deviation comment, below that line. The words:

- `preamble.md`, section 8, end of step 5, after the `Cases tried:` line: "Below that line stands
  every case as a list item: `- <case>: <outcome>, right.`, or `right, stricter than needed.`"
- `build/SKILL.md`, step 3: "**Without a change folder:** do it yourself." without the rest of that
  sentence, and then "The deviation list then gets the two lines of step 5 of that section, with
  every case and its outcome below the second."
- `build/SKILL.md`, step 5, item 1: "the two lines of a rule written anew" gets "and its cases".
- `delegating.md`, step 3: the request ends with the `Cases tried:` line "and below it every case as
  a list item, with its outcome and whether that is right".
- SKILL-16.1, spec and delta: a line "**AND** every case stands in the `## Build: deviation` comment,
  with its outcome by the words and whether that is right".
- `SKILL-16.1.txt`: a row for the first two and for the request; change rows whose words changed.
- `test-design.md`: the same words and rows, the number of rows, case a, and the fixture run: the
  cases are expected in the comment, as many as the number says, and not in a message.

`gap-record.sh` stays as it is: it looks for the two lines, as AC2 says.

### T8: State the rule for the mark anew, and fix the other findings of Review

- **Stream:** A
- **Depends on:** T1, T3, T4, T5, T7
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/gap-record.sh`, `scripts/tests/gap_record_test.sh`, `scripts/README.md`, `scripts/tests/fixtures/text/SKILL-16.1.txt`, `scripts/tests/fixtures/text/SKILL-16.3.txt`, `skills/_shared/preamble.md`, `skills/build/SKILL.md`, `skills/build/delegating.md`, `docs/specs/stage-skills/spec.md`, `docs/changes/530-rule-tried-on-cases/specs/stage-skills/delta.md`, `docs/changes/530-rule-tried-on-cases/test-design.md`
- **Covers:** SKILL-16.1, SKILL-16.3, SKILL-16.4
- **Status:** todo

Apply decisions 1, 6, 9, 13, 14 and 15 of `design.md` as they read now.

**A. The rule for the mark** (decision 6) is a gap in the fix 0780092. Restate it as a whole, as steps
3 to 5 of section 8 of `skills/_shared/preamble.md` say, in `has_gap` of the script, in
`scripts/README.md` and in `test-design.md` ("When the record is needed"). It must see, in any case:

- every mark of a real note: `(gap in the fix 31eb457)`, and `(gaps in the fix 1fd2895)` of #439;
- `**Gap In The Fix** 9f8e7d6`, and `a gap in an earlier fix, 1a2b3c4,`;
- `(gap in the setup.sh fix 1a2b3c4)`: a full stop or other punctuation inside it.

It must not see:

- `there is a gap in the test fixture`, `a gap in the prefix check`, `no gap in an earlier fix`;
- `a range can leave out a gap in an earlier fix on an unchanged line`, from a real note on #450;
- `SKILL-7.20 has the same gap; docs/specs/stage-skills/spec.md:150`, from a real note on #483;
- a line that starts with one of the four settled words.

Put each in `gap_record_test.sh` and `test-design.md`, as new cases or in the one it replaces (16.3 r
has no commit: give it one). Put several marks or plain lines in one note where a case stays clear,
as each run of the script takes time on Windows.

**B. The rule line** (decision 13): only the placeholders of the skill are refused, not every `<`.
Cases: `Rule with exceptions: <sha> lines, in ci.sh.` counts; both placeholders do not.

**C. The words of the skills,** with their rows, and the same words in `test-design.md`:

- `preamble.md`, section 8, step 4: back to its words on `origin/main`, then "In Build, new cases are
  tried as well, as step 3 of `/gimli:build` asks: cases that try to break the rule. Apply the words,
  literally, to every case, old and new, as a reader who knows only the words; a stricter outcome is
  right. A case with a wrong outcome: back to 3. Do not add an exception for that case, and try all
  the cases again."
- `build/SKILL.md`, section 5, item 1, exit 1: with the `Cases tried:` line come the cases below it.
  And: "Only when a person says that the finding is dropped, no rule is rewritten: run `stage.sh <n>
  test "Gap dropped: <finding>, by <login>: <why>."` and `stage.sh <n> build "Back in Build after a
  dropped gap."`, with the path of the other calls, and run the check again."
- `build/SKILL.md`, section 3: two lines for each rule that was written anew.
- `delegating.md`, step 7: after the third call with a wrong case, stop as "Stopping" says and name
  the case. After the last call, both lines are about the final words, so the rule line is written
  again when the words changed.

**D. SKILL-16.3,** spec and delta: "**AND** when a person drops the finding, the issue goes to Test and
back to Build with that in the note, after which no record is needed".

### T9: Bring the architecture documents up to date

- **Stream:** D
- **Depends on:** T4
- **Kind:** docs
- **Complexity:** low
- **Owns:** `docs/architecture/agents.md`, `docs/architecture/README.md`
- **Covers:** none
- **Status:** done

After the return from Review. In `agents.md`, the table under "Context packet" gets a row for what the
final review gets on a return for a gap in an earlier fix: the list of cases, the places of the rule
and the request to try it, from `skills/build/delegating.md`, step 3. In `README.md`, the row
"Scripts" names `gap-record.sh`: looking, before Build pushes, for the record of a rewritten rule.
