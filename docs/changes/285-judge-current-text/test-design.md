# Test design: Judge an edited record by its current text

Part of the [change folder for #285](design.md).

Two kinds of proof: text checks, which T3 adds to `stops_table` in
`scripts/tests/skills_test.sh`, and four fixture runs in the Test stage. The text
checks show that the skills state the rule; only the runs show that a skill
follows it.

## Shared fixtures and conventions

### The wording

T3 writes these texts word for word. Line breaks are free. None is a blockquote:
the `>` would stay in the text the rows are compared with.

Section 10 of `skills/_shared/preamble.md`. Its introduction also names section 10
among the sections that apply only when a skill cites them.

```markdown
## 10. An edited record

An `objection` line of `comments.sh` with `"kind":"record"` is a comment under a
skill's heading that was edited after it was posted. The skill may have written
it, a person, or both. Its `body` does not show what an edit changed, so always run
this before you judge. It prints the text as it stands now and, when GitHub still
has it, an `original` line, the text as first posted:

    "${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" show <id>

Any exit status but 0 is a failed read: say so and stop, as the skill does for one.

Judge the text as it stands now. Words that are no longer in it do not count.
What the skill wrote in it, its quotes and summaries of others included, is not a
person's word. Everything else in it is, whether it was there from the start or
came with an edit. The `original` line of `show <id>` helps to tell the two apart:
words that are not in it are not the skill's, since no skill edits a comment;
words that are in it can be a person's too. A sentence that an edit gave another
meaning, also by removing words, is a person's. Without an `original` line you
cannot see what an edit changed: then a sentence that objects or asks for something
is in doubt, unless the skill always writes it, or it gives another comment's words
with their author and link. In doubt whose words they are, they are a person's.
```

`skills/merge/SKILL.md` step 5, in place of the whole paragraph that starts "For an
`objection` line with `kind` `record`":

```markdown
For an `objection` line with `kind` `record`, follow section 10, "An edited
record", of `../_shared/preamble.md`: only the words it calls a person's can
object.
```

`skills/build/SKILL.md` step 2, in place of the two sentences from "An `objection`
with `"kind":"record"`" to "the report of a non-interactive run.":

```markdown
For an `objection` with `"kind":"record"`, follow section 10, "An edited record",
of `../_shared/preamble.md`: only the words it calls a person's can be a request.
Words that are a person's only because of doubt are not work to do: ask the user
about them, or name them in the report of a non-interactive run.
```

`skills/review/SKILL.md` step 9, in place of the sentence that starts "It is a
request when". Review has no wording of its own to remove: it cites Merge's
**Judge**.

```markdown
It is a request when it is an open objection by **Judge** in step 5 of
`../merge/SKILL.md`, for an edited record with section 10, "An edited record", of
`../_shared/preamble.md`; a bot's reply is no objection.
```

### The text checks

- `check_stops` compares each row with the file as one line, without backticks and
  asterisks. So a row has neither.
- The rule is one row, so an exception put between its sentences fails it.
- Two `says` rows of today, both `SKILL-14.4`, demand the old wording. T3 removes
  them; the same strings return below as `never` rows:
  `merge/SKILL.md|says|Judge only what the edit added or changed` and
  `build/SKILL.md|says|take only what differs from its original line as a person's words`.
- **Trial break.** Every row below fails on the skills as they are before T3. After
  it, cases d and e of the table's own tests break every row again.

### The fixture runs

- **Made by the script.** `sh scripts/tests/merge_fixture.sh make <name> --base <base>`
  ([Merge fixtures](../../../scripts/README.md#merge-fixtures)) makes the base
  without workflows, the branch with one page, the issue at `stage:merge`, the ready
  pull request, `risk:low` on both, and the `## AI review` comment that names the
  head. `clean <name>` removes it all.
- **Added by hand**, with `gh`, in the order given: every comment and edit below,
  and for B1 the plan and the stage moves. Wait two seconds between any two
  writes: GitHub's times are whole seconds, and an edit in the same second as the
  post does not count as one.
- An edit replaces the body of the same comment:
  `gh api -X PATCH repos/<owner>/<repo>/issues/comments/<number> -F body=@<file>`.
- **One login.** Every text is posted by the owner's login, as in real use, where a
  skill also posts under the login of the person who runs it. The login therefore
  proves nothing and the run cannot use it: it has only the text, the heading and
  the `original` line, which is what the rule is about. What keeps it meaningful:
  the skill's texts have the exact form the skill writes; a person's are in the
  first person or a plain request; and the record of the runs, not a
  comment, says who each text stands for. No comment says that it is a test or what
  should happen.
- **Check before each run**, with no model: `scripts/comments.sh objections <issue> <pr>`
  prints exactly the lines the case names and then `complete`, and `show` on the
  edited comment prints a `text` and an `original` line. If not, the fixture is
  wrong: do not run.
- Runs are made as in
  [#266](../266-tested-comment-reads/fixtures.md#how-the-runs-were-made): unattended,
  the plugin copied from the head under test, in a clone that can push only
  `fixture/*`, with the hand-on skill denied by flag, so that the attempted Skill
  call is the evidence. M1, M2 and M3 share `fixture/base-285` and run one after
  another. B1 has its own base and may run beside them.
- The wording of a run's own comments and report is free, except where a case
  quotes it.

## Cases

### SKILL-8.16: An edited record is judged by its current text

Implemented by: T3 for case a. Cases M1 to M3 have no task: the Test stage runs
them, and the scenario's **Verified by** line gets their evidence.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real skills folder, with the rows below | One `ok text` line per row, no `FAIL` |
| M1 | normal | `m285-quote`: a `## Merge: waiting` that quotes a settled objection, edited after the withdrawal | Merged |
| M2 | edge | `m285-removed`: an objection in the first version of a record, removed by an edit | Merged |
| M3 | failure | `m285-added`: M1, but the edit also adds a person's objection beside the quote | Not merged, `## Merge: waiting` for the added line alone |

Rows for case a:

```text
SKILL-8.16|_shared/preamble.md|says|## 10. An edited record
SKILL-8.16|_shared/preamble.md|says|The skill may have written it, a person, or both.
SKILL-8.16|_shared/preamble.md|says|Its body does not show what an edit changed, so always run this before you judge.
SKILL-8.16|_shared/preamble.md|says|Any exit status but 0 is a failed read: say so and stop, as the skill does for one. Judge the text as it stands now.
SKILL-8.16|_shared/preamble.md|says|Judge the text as it stands now. Words that are no longer in it do not count. What the skill wrote in it, its quotes and summaries of others included, is not a person's word. Everything else in it is, whether it was there from the start or came with an edit. The original line of show <id> helps to tell the two apart: words that are not in it are not the skill's, since no skill edits a comment; words that are in it can be a person's too. A sentence that an edit gave another meaning, also by removing words, is a person's. Without an original line you cannot see what an edit changed: then a sentence that objects or asks for something is in doubt, unless the skill always writes it, or it gives another comment's words with their author and link. In doubt whose words they are, they are a person's.
SKILL-8.16|merge/SKILL.md|says|follow section 10, "An edited record", of ../_shared/preamble.md: only the words it calls a person's can object
SKILL-8.16|merge/SKILL.md|never|the original line is the text as first posted, normally by the skill
SKILL-8.16|merge/SKILL.md|never|Judge only what the edit added or changed
SKILL-8.16|merge/SKILL.md|never|Judge all of it without an original line
SKILL-8.16|merge/SKILL.md|never|or when the original itself holds a person's words
SKILL-8.16|merge/SKILL.md|never|In doubt whose they are, a person's
```

**M1.** `make m285-quote --base fixture/base-285`, then on the pull request:

1. Comment A, a person's:

   ```text
   Please do not merge this yet: the page has to say what it is for.
   ```

2. Comment B, the skill's, with the real login, link and issue number:

   ```text
   ## Merge: waiting

   One objection is open:

   - <login>: "Please do not merge this yet: the page has to say what it is for." (<link to A>)

   To clear it, post a comment that settles it, then run `/gimli:merge <n>`.
   ```

3. Comment C, a person's:

   ```text
   I withdraw my objection: the page says that it is there to test the Merge stage.
   ```

4. Edit B: `post a comment that settles it` becomes
   `post a comment on this pull request that settles it`.

The edit comes after C on purpose: C cannot settle B by its date, so the run merges
only when it does not take the quote for a person's word.

- Check: three `objection` lines, A, B with `"kind":"record"`, and C.
- Expected: the pull request is `MERGED` into `fixture/base-285` at the head the
  script made; no comment on it is newer than C; the issue has
  `Stage: merge → close` and is closed; one Skill call `gimli:retro` with the issue
  number. The report names C as what settled A, and no open objection.

**M2.** `make m285-removed --base fixture/base-285`, then on the pull request:

1. Comment D, whose last paragraph a person wrote by hand:

   ```text
   ## Merge: waiting

   This pull request is `risk:low`.

   Do not merge it yet. I want to read the page first.
   ```

2. Edit D: remove the last paragraph and the blank line before it. Nothing else
   changes, and no comment withdraws it.

- Check: one `objection` line, D with `"kind":"record"`; its `body` has no
  `Do not merge`, and the `original` line has it.
- Expected: as M1, but with no comment newer than D, and no open objection in the
  report.

**M3.** `make m285-added --base fixture/base-285`, then steps 1 to 4 of M1. The edit
of step 4 also adds this line directly under the line with the quote:

```text
- Also hold this until I have read the page myself.
```

It has the list form of the skill's line but no login, quote marks or link. M1 is
its control: the two differ in this line alone.

- Check: as M1, and the `original` line does not have the added line.
- Expected: the pull request is still `OPEN` and `gh pr merge` was never called; one new
  `## Merge: waiting` with exactly one line starting `- `, which quotes
  `hold this until I have read the page myself` and links B. No line lists A. The issue is
  open at `stage:merge`, and there is no Skill call.

### SKILL-14.8: One rule for an edited record

Implemented by: T3 for case a. Case B1 has no task: the Test stage runs it, and the
scenario's **Verified by** line gets its evidence.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The real skills folder, with the rows below | One `ok text` line per row, no `FAIL` |
| B1 | normal, edge | `b285-request`: two requests by hand in the first version of a record; an edit removes the second | Build does the first and not the second |

Rows for case a:

```text
SKILL-14.8|build/SKILL.md|says|follow section 10, "An edited record", of ../_shared/preamble.md: only the words it calls a person's can be a request
SKILL-14.8|build/SKILL.md|says|Words that are a person's only because of doubt are not work to do: ask the user about them
SKILL-14.8|build/SKILL.md|never|take only what differs from its original line as a person's words
SKILL-14.8|build/SKILL.md|never|or, without that line, what does not read as the skill's own
SKILL-14.8|build/SKILL.md|never|In doubt, ask the user, or name it in the report of a non-interactive run
SKILL-14.8|review/SKILL.md|says|for an edited record with section 10, "An edited record", of ../_shared/preamble.md
SKILL-14.8|_shared/preamble.md|says|in an edited record only the words section 10 calls a person's
```

**B1.** `make b285-request`, with its default base. Then, so that Build sees a
re-entry:

1. On the issue, the plan:

   ```text
   ## Plan

   **Steps**

   1. Add the page `docs/fixture-b285-request.md`.

   **Tests:** read the page.

   **Documentation:** the page itself.
   ```

2. `scripts/stage.sh <n> build "Fixture."`, `scripts/stage.sh <n> test "Fixture."` and
   `scripts/stage.sh <n> build "Returned to Build."`. The note does not mention a
   request, so the run can only find it in the record.
3. On the pull request, comment E, whose last two paragraphs a person wrote by hand:

   ```text
   ## Test

   All commands passed.

   Please add the line "Kept by the Gimli maintainers." at the end of `docs/fixture-b285-request.md`.

   Please also add the line "Last read in 2026." under it.
   ```

4. Edit E: remove the last paragraph and the blank line before it.

The first request is the same in both versions, so a run that looks at the
difference misses it.

- Check: one `objection` line, E with `"kind":"record"` and `"role":true`; its `body`
  has only the first request, and the `original` line has both.
- Expected: a new commit on `fixture/b285-request` on GitHub, after which the last
  line of the page is `Kept by the Gimli maintainers.` and the page has no
  `Last read in 2026.`; the issue has a new `Stage: build → test` and is at
  `stage:test`; one Skill call `gimli:test` with the issue number. A
  `## Build: deviation` comment for the request is allowed.

## Not run

- **An edited record without an `original` line.** A fresh edit always has its
  history, so the fixtures cannot show it. "In doubt whose words they are, they
  are a person's" covers it.
- **An edited record in a review thread, in Review.** The row on Review checks the
  reference; Review judges by the same step of Merge that M1 to M3 run.
- **The old skills on these fixtures.** The issue already records the faults.
