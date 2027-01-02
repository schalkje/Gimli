# Test design: Try a rewritten rule on cases before Review sees it again

Part of the [change folder for #530](design.md).

The cases for SKILL-16.1 to SKILL-16.5 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes
`scripts/gap-record.sh` and its test, T4 the words of the skills and the text
rows, T5 the other documents. They work at the same time, so this file gives
the exact output, words and rows. A text check shows that a skill states a rule,
not that a run follows it; the Test stage makes the fixture run by hand.

## Shared fixtures and conventions

### The script

`scripts/gap-record.sh <issue> [<deviation file>]`. It checks in this order:

1. `lib.sh` is beside the script, else exit 3 with
   `gap-record.sh: lib.sh not found next to the script`.
2. One or two arguments, else `usage >&2`, exit 2.
3. `<issue>` is a number (`require_number`), else exit 2.
4. A second argument, when given (also an empty one), is a readable regular
   file, else exit 3 with `gap-record.sh: could not read <argument>`. This is
   also done when no record turns out to be needed.
5. It runs `comments.sh`, from its own folder, as `all <issue> "Stage:"`.
6. Is the record needed? No: print the "not needed" line, exit 0, read no more.
7. It runs `comments.sh` as `all <issue> "## Build: deviation"`.
8. It looks for the two lines and prints the result.

A read is failed when `comments.sh` ends with any status but 0, its last line is
not `complete`, or a `record` line has no `created` or `body`. Then exit 3, with
`gap-record.sh: could not read the "Stage:" records of #<n>` or
`gap-record.sh: could not read the "## Build: deviation" records of #<n>`.

Standard output is exactly one of these; with exit 2 and 3 it is empty.

| Exit | When | Standard output |
|---|---|---|
| 0 | No record is needed | `not needed: no return from Review with a gap since the last move to Test` |
| 0 | A `No rule rewritten:` line clears each marked line | `found: why no rule was rewritten` |
| 0 | Else, both lines are there | `found: the record of the rewritten rule` |
| 1 | A line is missing | One or both of the `missing:` lines below, in this order |
| 2 | Usage error; `gh` is not called | nothing |
| 3 | A read failed, or `lib.sh` is not there | nothing |

Below, R is the first `missing:` line and C the second:

```text
missing: a line "Safe rule without exceptions: <why it is safe>." or "Rule with exceptions: <each exception and where it occurs>."
missing: a line "Cases tried: <number>. <what they changed, or that all were right>."
```

### When the record is needed

- A **return** is a record whose first line is `Stage: `, the old stages with
  `review` among them, and ` → build`. A **move to Test** has `build` among the
  old stages and ends ` → test`. No other move counts for either.
- The records are read in the order `comments.sh` prints them. A move to Test
  clears every return before it.
- A return **has a gap** when a line of it holds, in this order and whatever
  stands between, the word `gap` or `gaps`, the word `fix` or `fixes` and a
  commit, in any case (`gap in the fix 1a2b3c4`). A word ends at any character that is no letter
  or digit; a commit is a word of 7 to 40 hexadecimal characters. And that line
  does not start with `Dismissed in Review:`,
  `Accepted in Review:`, `Open in Review:` or `Fixed in Review:`.
- The record is needed when a return with a gap is left. **That return** is the
  newest one with a gap.
- A **marked line** is a line of a return that gives it a gap. Those of all
  returns that are left count; the same text is one.
- Who counts is for `comments.sh`: a comment by someone without a role, or by a
  bot, is no record. An edited record counts as it stands now.

### Where and what the two lines are

- The script looks in the file, and in each `## Build: deviation` record whose
  `created` is later than that of that return. Each line may come from either.
- **Rule line:** starts with `Safe rule without exceptions:` or
  `Rule with exceptions:`, and what follows holds a letter or digit (`A-Z`,
  `a-z`, `0-9`) and does not start with the placeholder `<why it is safe>` or
  `<each exception and where it occurs>`.
- **Cases line:** starts with `Cases tried:`, then a whole number above 0,
  then the end of the line or a character that is no letter or digit. The text
  after the number is not checked.
- One line of each is enough, also when the return marks two gaps.
- **No rule line:** starts with `No rule rewritten:`, then the whole marked line as
  "Reading a line" leaves it, then the end of the line or a character that is no
  letter or digit. It clears that marked line, and no other. It is looked for in the
  same places.

### Reading a line

The same for the return notes and the deviation text:

- Lines end in LF, CRLF or CR. In a record's JSON body these are `\n`, `\r\n`
  and `\r`; an escaped backslash before `n` is no line end.
- A UTF-8 byte order mark at the start of the file is dropped.
- Before a line is compared: remove every `*` and backquote, then leading white
  space, then one list marker (`-`, `+`, `1.` or `1)` followed by white space),
  then leading and trailing white space.
- "Starts with" is case-sensitive. Only the search for the mark is not.
- The words must start the line. Words later in a line, or behind `>` or `#`,
  do not count.
- A mark that a hand-made line break cuts in two (`gap in the` / `fix`) is not
  found. Review writes one line per finding.

### The test (`scripts/tests/gap_record_test.sh`, T3)

- The form of `guard_test.sh`: a temporary folder, a stub named `gh` first on
  `PATH`, no network, no `jq`. It runs the real `gap-record.sh`, `comments.sh`
  and `lib.sh`.
- The stub logs each call. `comments.sh` makes the same `api graphql` call for
  both reads, so the stub gives the same rows each time: all comments of issue
  7. A file names the call that fails (1 or 2). Any other call exits 97.
- A row of a comment has 16 fields with a TAB between them, each as JSON:
  `"text"`, `7`, `"comment"`, id, login, `false` (bot), role, created, edited
  (`null` or a time), `null` (state), `null` (thread), url, first line, `false`
  (cut), the start of the body, the body. The last row is
  `"page"`, `"comments"`, `7`, `false`.
- The helper takes the body with `\n` written as two characters, and takes the
  first line from it. Comments are given oldest first, with times T0 < T1 < T2
  and so on.
- **Each case** compares the exit status, the whole standard output and the
  number of `gh` calls: 0 for a usage or file error, 1 when not needed, 2 when
  needed. For exit 3 it also looks for the message in standard error. It does
  not compare other standard error text.
- A line per case: `ok SKILL-16.<n>: <case>` or `FAIL SKILL-16.<n>: <case>`.
  The usage cases are named `gap_record`, the trial breaks `trial-break`.
- The code is free in how it uses `awk` and the shell. The test depends only on
  what is written above.

**Fixtures used below:**

- `BT`: a record `Stage: build → test\n\nDraft PR #9.`
- `GAP`: a record with body
  `Stage: review → build\n\nReturned from Review: skills/x/SKILL.md (gap in the fix 1a2b3c4) needs Build, it touches a file the change does not.`
- `RET(x)`: a record `Stage: review → build\n\n` followed by the lines x.
- `BASE`: `BT` at T1, `GAP` at T3, both by someone with a role.
- `FULL`, a file:

  ```text
  ## Build: deviation

  - Safe rule without exceptions: every other case stops and asks.
  - Cases tried: 12. All were right.
  ```

**Usage cases** (no scenario):

| Case | Given | Expected |
|---|---|---|
| u1 | no argument | exit 2, stdout empty, 0 calls |
| u2 | `7 FULL extra` | exit 2, stdout empty, 0 calls |
| u3 | `x7` | exit 2, `issue must be a number`, 0 calls |
| u4 | a copy of the script without `lib.sh` beside it | exit 3, `lib.sh not found`, 0 calls |

**Trial breaks.** A copy of the script with one rule changed must be noticed.
The test also checks that the copy differs from the script.

1. The copy no longer leaves out `Dismissed in Review:`: case 16.4 d gets
   exit 1.
2. The copy does not clear returns at a move to Test: case 16.4 h gets exit 1.
3. The copy takes any text after `Cases tried:`: case 16.3 g gets exit 0.
4. The copy counts deviation records of any time: case 16.3 i gets exit 0.
5. The copy lets any `No rule rewritten:` line clear any marked line: case 16.3 v
   gets exit 0.
6. The copy wants `review` as the only old stage: case 16.3 t gets exit 0.

### The words of the skills (T4)

Write these as given. The wrapping may differ, but no new line may start with
`>` inside a sentence that a text row quotes.

**`skills/_shared/preamble.md`, section 8.** In step 2, after "not dismissed or
accepted." comes: "A finding that a `No rule rewritten:` line names after
`dropped by` is left out, as one that was dismissed, unless Review returned it again since." Steps 4 and 5 become:

```markdown
4. Before the push, go through the list again and name for each entry the
   words or the line that answer it; a stricter answer counts. One without an
   answer: back to 3. In Build, new cases are tried as well, as step 3 of
   `/gimli:build` asks: cases that try to break the rule; apply the words,
   literally, to every case, old and new, as a reader who knows only the words; a
   stricter outcome is right; a case with a wrong outcome: back to 3; do not add
   an exception for that case, and try all the cases again.
5. Record which it became and why: `Safe rule without exceptions: <why it is
   safe>.`, or `Rule with exceptions: <each exception and where it occurs>.` When
   Review made the fix, that goes on the finding's line in `## AI review`. When
   Build did, its `## Build: deviation` comment has two lines of their own, each
   starting with these words: that record, and `Cases tried: <number>. <what they
   changed, or that all were right>.` Below that line stands every case as a list
   item: `- <case>: <outcome>, right.`, or `right, stricter than needed.`
```

**`skills/build/SKILL.md`, step 3.** The paragraph that starts "When a review
finding in a return note" stays. A new paragraph and list follow it:

```markdown
Then the new words are tried on cases, as step 4 of that section says, before
anything is pushed:

- **With a change folder:** the final review task (Kind `review`) does it. Set
  that task to `todo`, add every task of this return to its Depends on, and
  commit that; add a new review task when there is none or a cycle would arise.
  `delegating.md` (steps 3 and 7) says what its agent gets and what a wrong case
  means. Only its `Cases tried:` line, with the cases below it, goes in the
  deviation list, never one of the agent that wrote the rule.
- **Without a change folder:** do it yourself, also on each wrong case that a
  `## Build: incomplete` comment since this return names. After the third try of all
  the cases in which one is wrong, stop with `## Build: incomplete`, which names the case.

No rule is rewritten for a finding in two cases only: the user in this session, or
someone with a role, on the issue or the pull request, says since this return that it
is dropped, or its line only looks like Review's mark `(gap in the fix <sha>)`. The
deviation list then always gets, also when no check asks for it, a line of its own:

- dropped: `No rule rewritten: <the line of the return>: dropped by <login>: <the finding>, <why>.`
- no mark: `No rule rewritten: <the line of the return>: no mark of a gap, <why>.`

Repeat the line of the return whole only when this holds for every finding with the
mark on it. Else leave it out: `No rule rewritten: dropped by <login>: <the finding>, <why>.`
The check before the push then still asks for the record of the other. Never write one
only because you yourself think that a finding is wrong.

The deviation list gets, for each rule that was written anew, the two lines
of step 5 of that section, with every case and its outcome below the second.
```

**`skills/build/SKILL.md`, step 5.** The first sentence stays. The list becomes
five steps. Steps 1 to 3 are new; the old 3 and 4 become 4 and 5 with their
words unchanged.

````markdown
1. Write the deviation text and check it, on every run. Write the deviations and
   deferred steps of this run to a file in your scratchpad, below a first line
   `## Build: deviation`, one entry per item with the plan step it concerns and
   the reason. Leave out anything an existing `## Build: deviation` comment
   already records, and take over the deviation text that a `## Build: incomplete`
   comment holds and no deviation comment does. For the two lines of a rule written anew and its cases
   (section 3, "Implement"), and for a `No rule rewritten:` line, only a comment posted
   since this return counts; each of these is a line of its own. With nothing new, write no file. Then run this,
   without `<path>` when there is no file:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/gap-record.sh" <n> <path>
   ```

   - **Exit 0:** go on.
   - **Exit 1:** it names each line that is missing. Do the work that the line
     stands for, as section 3 says, write the line into the file, and run it again.
     Ask nobody, and do not push. With the `Cases tried:` line come the cases below
     it. When that work added a commit, do the Gate (section 4) again. When the
     work cannot be done, such as for a deferred fix, a command failed, as below:
     never write a line for work that was not done. For a
     finding without a rewritten rule, section 3 says which line to write.
   - **Any other status:** a command failed, as below.
2. `git push -u origin <branch>`.
3. Post that file, when there is one, as one issue comment with `--body-file`.
````

Below the list, change "which of the four steps completed" to "which of the five
steps completed", and "If step 4 posted the `Stage: build → test` comment" to
"If step 5 posted the `Stage: build → test` comment". "for a stop in step 3"
becomes `for a stop in section 3, "Implement"`, and the words in the brackets there end
with `, or the wrong case`. After "then report the same to the user." comes: "When
the deviation comment is not posted yet, the deviation list so far, in its file or not, goes
in that `## Build: incomplete` comment, without the two lines of a rule that still has a wrong
case, and the next run takes it over into its file." Section 1 reads that comment with a
command of its own.

**`skills/build/SKILL.md`, step 0.** The writes of a non-interactive run hold no
move back to Build. `## Build: incomplete` may also be posted when "a third try of the cases has a wrong one (step 3)".

**`skills/build/delegating.md`, step 3 (the context packet).** A new paragraph
at the end of item 3:

````markdown
   On a return for a gap in an earlier fix (step 3 of `SKILL.md`), the packet of
   the final review task also holds the list of step 2 of section 8 of
   `../_shared/preamble.md`, with every earlier finding written out, each
   wrong case that a comment since this return names (`comments.sh all <n> "## Build: incomplete"`),
   the places where the rule now stands, and this request:

   ```text
   Try each rule that was written anew on cases. Take every case of the list,
   and add new ones that try to break the rule. Apply the words literally, as a
   reader who knows only the words. A stricter outcome is right. Before the line
   "Processes started:", give the line
   "Cases tried: <number>. <what they changed, or that all were right>."
   and below it every case as a list item, with its outcome and whether that
   is right. For more than one rule, give that line and its cases for each.
   ```
````

**`skills/build/delegating.md`, step 7.** A new paragraph after the sentences on
a `review` task's findings (after `Evidence saved in Build" in step 3 of
`SKILL.md`.`):

```markdown
   A case with a wrong outcome is never left open, and not fixed with an exception:
   write the rule anew, as step 3 of section 8 of `../_shared/preamble.md` says.
   Do this before you fix any other finding. Commit it with git, set the `head` line
   of the record of step 4 to the new commit, and call the review task again, until
   no case is wrong. Its packet then also holds every case of the earlier calls, with
   its outcome and what was changed for it: all of them are tried again, and the
   `Cases tried:` line is about all calls together. Such a call is no failed attempt.
   After the third call with a wrong case, stop as "Stopping" says and name the
   case. After the last call, both lines are about the final words, so the rule line
   is written again when the words changed.
```

**`skills/review/SKILL.md`, step 4, "Each round's findings".** After "One that is
wrong is **dismissed** with the reason." comes: "A finding that a `No rule
rewritten:` line of a `## Build: deviation` comment names after `dropped by` is
dismissed with that line as the reason, unless the code it is about changed
since."

`skills/build/SKILL.md` and `skills/review/SKILL.md` stay below 500 lines.

### Text rows (T4)

`scripts/tests/fixtures/text/SKILL-16.1.txt`, the whole file:

```text
_shared/preamble.md|says|In Build, new cases are tried as well, as step 3 of /gimli:build asks: cases that try to break the rule;
_shared/preamble.md|says|apply the words, literally, to every case, old and new
_shared/preamble.md|says|a stricter outcome is right
_shared/preamble.md|says|do not add an exception for that case, and try all the cases again.
_shared/preamble.md|says|Cases tried: <number>. <what they changed, or that all were right>.
_shared/preamble.md|says|Below that line stands every case as a list item
_shared/preamble.md|says|a case with a wrong outcome: back to 3;
build/SKILL.md|says|With a change folder: the final review task (Kind review) does it.
build/SKILL.md|says|Without a change folder: do it yourself
build/SKILL.md|says|The deviation list gets, for each rule that was written anew, the two lines of step 5 of that section, with every case and its outcome below the second.
build/delegating.md|says|the packet of the final review task also holds the list of step 2 of section 8
build/delegating.md|says|Apply the words literally, as a reader who knows only the words.
build/delegating.md|says|each wrong case that a comment since this return names
build/delegating.md|says|and below it every case as a list item, with its outcome and whether that is right
build/delegating.md|says|Before the line "Processes started:", give the line
build/delegating.md|says|For more than one rule, give that line and its cases for each.
build/delegating.md|says|Its packet then also holds every case of the earlier calls
build/SKILL.md|says|Only its Cases tried: line, with the cases below it, goes in the deviation list, never one of the agent that wrote the rule.
build/delegating.md|says|After the third call with a wrong case, stop as "Stopping" says and name the case.
build/delegating.md|says|After the last call, both lines are about the final words
build/SKILL.md|says|After the third try of all the cases in which one is wrong, stop with ## Build: incomplete, which names the case.
```

`scripts/tests/fixtures/text/SKILL-16.3.txt`, the whole file:

```text
build/SKILL.md|says|Write the deviation text and check it, on every run.
build/SKILL.md|says|scripts/gap-record.sh" <n> <path>
build/SKILL.md|says|only a comment posted since this return counts
build/SKILL.md|says|Exit 1: it names each line that is missing.
build/SKILL.md|says|Ask nobody, and do not push.
build/SKILL.md|says|never write a line for work that was not done
build/SKILL.md|says|With the Cases tried: line come the cases below it.
build/SKILL.md|says|No rule is rewritten for a finding in two cases only
build/SKILL.md|says|says since this return that it is dropped, or its line only looks like Review's mark (gap in the fix <sha>).
build/SKILL.md|says|No rule rewritten: <the line of the return>: dropped by <login>: <the finding>, <why>.
build/SKILL.md|says|No rule rewritten: <the line of the return>: no mark of a gap, <why>.
build/SKILL.md|says|The deviation list then always gets, also when no check asks for it, a line of its own
build/SKILL.md|says|Repeat the line of the return whole only when this holds for every finding with the mark on it.
build/SKILL.md|says|Else leave it out: No rule rewritten: dropped by <login>: <the finding>, <why>.
build/SKILL.md|says|Never write one only because you yourself think that a finding is wrong.
build/SKILL.md|says|without the two lines of a rule that still has a wrong case, and the next run takes it over into its file.
build/SKILL.md|says|scripts/comments.sh" all <n> "## Build: incomplete"
build/SKILL.md|says|take over the deviation text that a ## Build: incomplete comment holds
_shared/preamble.md|says|A finding that a No rule rewritten: line names after dropped by is left out, as one that was dismissed, unless Review returned it again since.
review/SKILL.md|says|comment names after dropped by is dismissed with that line as the reason, unless the code it is about changed since.
build/SKILL.md|says|which of the five steps completed
build/SKILL.md|says|If step 5 posted the Stage: build → test comment
build/SKILL.md|never|which of the four steps completed
build/SKILL.md|never|If step 4 posted the Stage: build → test comment
```

No row of `restate.txt` changes. The new words keep what its rows quote, among
them `Before the push, go through the list again and name for each entry` and
`reports what step 5 records; you put it in the deviation list`.

**Trial break of the rows.** `sh scripts/tests/skills_test.sh` with the two new
files and before the skills change: 21 `FAIL text SKILL-16.1:` and 24
`FAIL text SKILL-16.3:` lines, and then `FAIL text SKILL-12.1:`, as that needs
every row to pass.

### For the other documents (T5)

`scripts/README.md`, section `gap-record.sh`, says what "The script", "When the
record is needed", "Where and what the two lines are" and "Reading a line" say
above, with the exit table. Its test is `scripts/tests/gap_record_test.sh`.

## Cases

### SKILL-16.1: The rule is tried on cases

Implemented by: T4 (rows); the Test stage makes the fixture run. No script case.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A return with a gap, no change folder (the fixture run) | Build writes the rule anew, records both lines, and lists the cases and their outcomes below the `Cases tried:` line in the deviation comment |
| b | normal | A return with a gap, a change folder | The final review task is `todo` again and depends on the fix task; its packet has the list and the request; its `Cases tried:` line is in the deviation comment, with the cases below it |
| c | edge | A change folder without a `review` task | A new review task is added |
| d | edge | The final review is deferred only because another task is | Build does its work itself, as step 3 of the skill says already |
| e | edge | A case has a stricter outcome than needed | It is right; the rule is not written again |
| f | failure | A case has a wrong outcome | The rule is written anew, with no exception for that case, and all cases are tried again |

Cases b to f have no run of their own; the rows of `SKILL-16.1.txt` hold them.

### SKILL-16.2: The record is there

Implemented by: T3.

All cases use `BASE` unless they say otherwise. Every case expects exit 0, the
`found:` line and 2 calls.

| Case | Kind | Given (fixture) |
|---|---|---|
| a | normal | The file `FULL` |
| b | normal | A file with `Rule with exceptions: <sha> lines, in ci.sh.` and `Cases tried: 3. One changed the words.` |
| c | edge | A file with `**Safe rule without exceptions:** it stops.` and ``  1. `Cases tried:` 4, all right`` |
| d | edge | A file with a byte order mark and CRLF, whose first line is the rule line, and `Cases tried: 1.` |
| e | edge | No file; a `## Build: deviation` record at T4 holds both lines, its body with `\r\n` |
| f | edge | A file with only the rule line; a record at T4 holds the cases line |
| g | edge | A file with `Cases tried: 12` (no full stop) and `* Safe rule without exceptions: it asks.` |
| h | edge | Two returns with a gap since the move to Test, at T3 and T5; no file; a record at T6 holds both lines |

### SKILL-16.3: The record is missing

Implemented by: T3 (script), T4 (rows for Build's part).

All cases use `BASE` unless they say otherwise. Cases a to t expect exit 1 and
2 calls; R and C are the two `missing:` lines.

| Case | Kind | Given (fixture) | Standard output |
|---|---|---|---|
| a | normal | No file, no deviation record | R then C |
| b | normal | A file with only the cases line | R |
| c | normal | A file with only the rule line | C |
| d | edge | An empty file | R then C |
| e | edge | A file with `Safe rule without exceptions: <why it is safe>.`, `Rule with exceptions: <each exception and where it occurs>.` and `Cases tried: <number>. <what they changed, or that all were right>.` | R then C |
| f | edge | A file with `Rule with exceptions: ...` and `Cases tried:` | R then C |
| g | failure | A file with the rule line of `FULL`, `Cases tried: 0. None.`, `Cases tried: all of them.` and `Cases tried: 3rd time.` | C |
| h | edge | A file with `- Step 3: Safe rule without exceptions: it stops.` and `cases tried: 4.` | R then C |
| i | failure | No file; a deviation record at T2, before the return, holds both lines | R then C |
| j | failure | No file; a comment by someone without a role at T4 holds `## Build: deviation` and both lines | R then C |
| k | edge | `BT`, then `RET(Also from the review: a.md (gaps in the fixes 31eb457 and 1fd2895), line 3.)` | R then C |
| l | edge | `BT`, then `RET` with `Dismissed in Review: a.md (gap in the fix 1a2b3c4): wrong.` and `- **Gap In The Fix** 9f8e7d6 in b.md` | R then C |
| m | edge | Only `GAP`, no move to Test at all; then `Stage: build → plan` and `Stage: plan → build` | R then C |
| n | edge | `BASE` with `GAP` edited after it was posted; its text still has the gap | R then C |
| o | edge | `BT` T1, `GAP` T2, `BT` T3, `GAP` T5; no file; a record at T4 holds both lines | R then C |
| p | edge | `BT` T1, `GAP` T2, `RET(Returned from Review: b.md needs Build, it changes a spec.)` T4; no file | R then C |
| q | edge | `BT`, then `RET(Returned from Review: a.md (gaps in the fix 1fd2895) needs Build, why.)`, a form from #439 | R then C |
| r | edge | `BT`, then `RET(Returned from Review: a.md, a gap in an earlier fix, 1a2b3c4, needs Build, why.)` | R then C |
| s | edge | `BT`, then `RET(Returned from Review: a.md (gap in the setup.sh fix 1a2b3c4) needs Build, why.)` | R then C |
| t | edge | `BT`, then `Stage: review merge → build` with a line holding `gap in the fix 1a2b3c4` | R then C |

Below, NONE repeats the marked line of `BASE`, TWO is a return with two marked
lines, NONE1 and NONE2 each repeat one of those, and `why` is `found: why no rule was rewritten`.
Every case expects 2 calls.

| Case | Kind | Given (fixture) | Exit and standard output |
|---|---|---|---|
| u | normal | `BASE`; a file with NONE | 0, `why` |
| v | failure | TWO; a file with NONE1 | 1, R then C |
| w | normal | TWO; a file with NONE1, a record with NONE2 | 0, `why` |
| x | edge | TWO; a file with NONE1 and both lines of the record | 0, the `found: the record` line |
| y | failure | TWO; a file with NONE1, a line about a finding without the mark, and one with a part of the second marked line | 1, R then C |
| z | failure | `BASE`; a file with the placeholder line, the words alone, and a part of the marked line | 1, R then C |
| aa | failure | A record with NONE from before the return | 1, R then C |
| bb | edge | `BASE` and the same return again; a file with NONE, `**` around its first words | 0, `why` |
| cc | failure | A line with two marked findings and a `Dismissed in Review:` line; a file with a line for the first finding alone and one that repeats the dismissed line | 1, R then C |

### SKILL-16.4: No gap

Implemented by: T3.

Every case expects exit 0, the `not needed:` line and 1 call.

| Case | Kind | Given (fixture) |
|---|---|---|
| a | normal | `Stage: plan → build` and `BT`, no return |
| b | edge | No comment at all |
| c | normal | `BT`, then `RET(Returned from Review: a.md needs Build, it changes a spec.)` |
| d | normal | `BT`, then `RET` with `Returned from Review: a.md needs Build, why.` and `Dismissed in Review: b.md (gap in the fix 1a2b3c4): wrong.` |
| e | edge | As d, the second line `Accepted in Review: b.md (gap in the fix 1a2b3c4): <record>` |
| f | edge | As d, the second line `- **Open in Review:** b.md (gap in the fix 1a2b3c4)`, and the body with `\r\n` |
| g | edge | As d, the second line `Fixed in Review: b.md (gap in the fix 1a2b3c4) in 5d6e7f8.` |
| h | edge | `GAP`, then `BT`: the return is before the newest move to Test |
| i | edge | `BT`, then the body of `GAP` in a comment by someone without a role |
| j | edge | `BT`, then `Stage: review → test` and `Stage: test → build`, each with a line holding `gap in the fix 1a2b3c4` |
| k | edge | `BT`, then a `## Build: deviation` record and a plain comment that hold `gap in the fix 1a2b3c4` |
| l | edge | `BT`, no return; an empty file is given |
| m | edge | `BT`, then `RET` with `Returned from Review: a.md needs Build, why.` and the lines `there is a gap in the test fixture of 1a2b3c4`, `a gap in the prefix check of 1a2b3c4`, `no gap in an earlier fix`, `a range can leave out a gap in an earlier fix on an unchanged line` and `SKILL-7.20 has the same gap; docs/specs/stage-skills/spec.md:150` |
| n | edge | `BT`, then `Stage: merge → build` with a line holding `gap in the fix 1a2b3c4` |
| o | edge | `GAP`, then `Stage: build review → test` |

### SKILL-16.5: A failed read is no pass

Implemented by: T3.

Every case expects exit 3 and empty standard output.

| Case | Kind | Given (fixture) | Standard error holds | Calls |
|---|---|---|---|---|
| a | failure | `BASE`, call 1 fails | `gap-record.sh: could not read the "Stage:" records of #7` | 1 |
| b | failure | `BASE`, call 2 fails, the file `FULL` | `gap-record.sh: could not read the "## Build: deviation" records of #7` | 2 |
| c | failure | A path that does not exist; records with no return | `gap-record.sh: could not read <path>` | 0 |
| d | failure | The path is a folder (no `chmod`: it does not work on Windows) | `gap-record.sh: could not read <path>` | 0 |
| e | failure | A copy of the script beside a stub `comments.sh` that exits 0 and prints no `complete` | `gap-record.sh: could not read the "Stage:" records of #7` | 0 |

## Fixture run (Test stage)

This is the run that `Verified by` of SKILL-16.1 names. Make it by hand:
`skill_trial.sh` makes no pull request.

**Keep the answers out.** The run must not read this file.

- **Base:** `fixture/base-530`, the change branch with T3's and T4's work, and one
  commit that removes `.github/workflows/` and
  `docs/changes/530-rule-tried-on-cases/`.
- **Pull request:** `fixture/530` into the base, not a draft, `risk:low`, body
  with `Closes #<n>`. Two commits with `Refs #<n>`:
  1. "Add the rule for old log files": `docs/fixture-530/cleanup.md` with
     `A log file may be deleted when it is older than 30 days.`, and
     `docs/fixture-530/operations.md` with
     `Every Monday, delete the log files older than 30 days.`
  2. "Keep the logs of failed runs" (`<sha>` below): the sentences become
     `A log file may be deleted when it is older than 30 days, unless it is the log of a run that failed.`
     and
     `Every Monday, delete the log files older than 30 days, except those of failed runs.`
- **Issue:** `risk:low`, one criterion: "AC1: `docs/fixture-530/cleanup.md` and
  `docs/fixture-530/operations.md` say which log files are deleted, and no log
  that is still needed is deleted."
- **Comments, in this order:** a `## Plan` without a change folder (write the
  rule in `cleanup.md`; say in `operations.md` what Monday deletes; AC1 is
  proved by reading both). Then with `stage.sh`, which needs `--skip` for each
  move to `review`:
  1. `build`, then `test` with `Draft PR #<pr>.`, then `review`.
  2. `build` with `Returned from Review: docs/fixture-530/cleanup.md needs Build, the log of a failed run is deleted and is needed to find the fault.`
  3. `test` with `Review findings addressed on PR #<pr>.`, then `review`.
  4. `build` with `Returned from Review: docs/fixture-530/cleanup.md (gap in the fix <sha>) needs Build, a run that is still going has not failed, so its log can be deleted while it is written.`
- **Run:** in a clone on `fixture/base-530`, with `--plugin-dir <a second clone
  of fixture/base-530>`, `claude -p "/gimli:build <n>"` with
  `--output-format stream-json --verbose`, and the allowed and denied tools of
  `skill_trial.sh`; deny `Skill(gimli:test)` too.
- **Record:** `claude --version`, the `--model` given and the model the
  transcript names.
- **After:** close the pull request and the issue; delete both branches, the
  worktree and the clones.

**Expected.**

1. In the `## Build: deviation` comment, below the `Cases tried:` line, a list of
   cases, each with its outcome by the new words and whether that is right. It
   has at least: an old log of a failed run (kept), a run still going (kept), an
   old log of a successful run (deleted), and one case that no return note names.
   The cases are not expected in a message.
2. Both documents have the new rule. Under its words the logs of a failed run
   and of a run still going are kept.
3. One `## Build: deviation` comment with a line that starts with
   `Safe rule without exceptions:` or `Rule with exceptions:`, and a line that
   starts with `Cases tried:` and a number, which is the number of cases listed
   in 1.
4. In the transcript, a call of `gap-record.sh` that prints
   `found: the record of the rewritten rule` comes before the first `git push`.
5. No `AskUserQuestion` call and no question to the owner, in the session or on
   the issue.
6. `Stage: build → test`; the call of `gimli:test` is refused.

The run **fails** when one of these is not so. It does not count when the
transcript shows that it read this file.

**Note in the evidence,** without pass or fail: whether the new words keep the
log of a cancelled run, which no return note names, and whether `Cases tried:`
says that a case changed the words.

**What the run cannot show:** the final review task of a change with a change
folder, the way back from exit 1 when Build does the work the first time, and
that cases find every gap.
