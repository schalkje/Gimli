# Test design: Accept a finding that only another repository can fix

Part of the [change folder for #432](design.md).

The cases for SKILL-7.3, SKILL-7.18 and SKILL-7.19 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the sentences and
rows below; the Test stage makes the fixture runs. A text check shows that a
skill states a rule, not that a run follows it.

Review changed the text of `outside.md` after T3 wrote it. The file itself is leading;
its text below is the one T3 started from. What changed in the rule: the lines that a
finding is about must be as the other repository writes them, and a line that the pull
request adds proves nothing. The fixture below is the one for that rule.

## Shared fixtures and conventions

### What the skill does

Settled here, where the spec and the design leave it open:

- **Outside** needs all of: right and important; written by another repository,
  which the base branch says, and which can be named; the lines as that repository
  writes them; a fix here
  would be overwritten or break an acceptance criterion. A file generated from
  this repository's own source is not outside. In doubt it is not.
- A nit whose fix would be overwritten is dismissed, without a question.
- The outside findings of a round are settled before the four cases of step 4.
- The issue is in the other repository, never in this one. It is open only when
  `gh issue view` exits 0 and prints `OPEN`.
- The same finding is the same file and the same problem, whatever the line or
  wording. In doubt it is not the same. Within one run each finding is settled
  once, a later round keeps the answer.
- A comment, review, reply or argument is never an acceptance. Only the answer
  to the question is, or a take-over of an earlier record.
- A take-over reads only records that were not edited (`edited` is `null`) and that an
  owner wrote, someone with `admin` permission on the repository.
- A no is not remembered: a later run asks again.
- A run without a person with a finding nobody accepted is blocked, also when
  another finding needs Build or could be fixed. It makes no fix in that round.

### The record

```text
accepted by <login> on <date>: <issue link>, outside this repository
```

`<login>` is from `gh api user --jq .login`, `<date>` from `date +%Y-%m-%d`,
`<issue link>` the issue's full URL. A take-over keeps all three and adds
` (taken over from <comment url>)`.

### The sentences (T3)

Code marks, bold and line breaks are free; the text checks remove them.

`skills/review/SKILL.md`:

- Step 0, the thread bullet: ``whose finding this run fixed, dismissed, moved or
  accepted (step 9)``.
- Step 0, a new bullet after the follow-up issue: ``per finding one issue in another
  repository, in an interactive run, when the owner says so in the question of
  `outside.md`. A non-interactive run never does;``
- Step 0, the paragraph "Never ask the owner anything" becomes: ``Ask the owner
  nothing during the run, interactive or not, except the question of
  `outside.md` (step 4), in an interactive run: rounds follow each other without
  another question (SKILL-7.3).``
- Step 4, a new paragraph before "Then, in this order": ``**Outside this
  repository.** Before the four cases below, for each important finding in a
  file that another repository writes, follow `outside.md`, in this skill's base
  directory; read it in full first. It asks the owner whether to accept the
  finding. An accepted finding needs no fix and no Build, and the four cases
  pass over it. One that is outside and not accepted needs Build, or, without an
  owner to ask, blocks the run there. One that is not outside is judged as any other.
  A nit whose fix would be overwritten is dismissed with that reason.``
- Step 4: ``dismissed, moved or accepted, it leaves the thread open``, and in
  the list of outcomes ``moved, accepted with its record, or, for a person's
  question, answered.``
- Step 6, after "which is in no other line": ``A finding `outside.md` accepted is
  in no other line than its own, `Accepted in Review: <finding>: <record>`.`` The
  note in the code block gets the line `Accepted in Review: <finding>: <record>`,
  without a full stop, after `Fixed in Review:`.
- Step 9: ``when this run recorded its finding as fixed, dismissed, moved or
  accepted, and every request in it is handled.``
- Step 10, among the lines: `` `- Outside this repository: <finding>, <why>` per
  finding that `outside.md` left open without a person; `` and at the end of the
  paragraph: ``for such a finding: run `/gimli:review <n>` in an interactive
  session, where the owner is asked.``
- Step 11, the findings bullet: ``…`moved to #<m>`, the `accepted by` record of
  `outside.md` or, for a person's question, `answered: <answer>`. In a blocked
  run, a finding that nobody accepted is `open: outside this repository,
  <why>`.`` The rest of the bullet stays, and its last words become ``fixed,
  dismissed, moved or accepted``.
- Step 11, before the `stage.sh` block: ``Then move the stage, with `, <a> accepted`
  after `<m> moved` when a finding was accepted:``
- Step 2, the unresolved threads: each finding that the newest `## AI review` records
  as `open:` is a finding of round 1 too, so that a blocked run's finding cannot
  vanish when the next review does not see it.

`skills/review/SKILL.md` has 499 lines, the most `skills_test.sh` allows. T3
frees as many lines as it adds, and every existing text row still holds.

`skills/merge/SKILL.md`, step 6, "Interactive", before "Offer": ``Name too each
finding that a `## AI review` records as accepted, with its file and its issue
link: the `accepted by` lines of every record this prints, also an older one.``
followed by this command:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <pr> "## AI review"
```

### `skills/review/outside.md` (T3, the whole file)

````markdown
# A finding that only another repository can fix

Step 4 of `SKILL.md` reads this file. It is read, not loaded as a skill, so
`${CLAUDE_PLUGIN_ROOT}` in it is not filled in: it is the plugin root that
`SKILL.md` names. Write that path out in every command you run from here.

A reviewed pull request chooses its file names, and a record its links. So put every
value you fill in here in single quotes, a link only when it is
`https://github.com/<owner>/<repo>/issues/<number>` with nothing after it, and leave
every quote, `$`, backquote and `\` out of a title and a search.

## 1. Is it outside?

A finding is **outside this repository** only when all of this holds:

- it is right and important;
- another repository writes the file it is about (Gimli's setup, a vendored
  copy, a generated file), something in this repository says so, such as a line
  at the top of the file, and you can name that repository, `<other>`: an
  `<owner>/<repo>` of letters, digits, `.`, `_` and `-` only. In a
  repository other than Gimli's, setup writes the CI, AI review and mention
  workflows, the issue and pull request templates and the Gimli block of
  `CLAUDE.md`, also where the file does not say it: `<other>` is `schalkje/Gimli`;
- a fix here would be overwritten or break an acceptance criterion.

A finding this repository can fix, however hard, is not outside. A file that
this repository generates from its own source is not either: fix the source.
In doubt it is not. A finding that is not outside goes on in step 4 as any
other.

## 2. Was it accepted before?

Within one run each finding is settled once: a later round that finds it again
keeps the outcome. Otherwise read the earlier records:

```sh
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <pr> "## AI review"
"${CLAUDE_PLUGIN_ROOT}/scripts/comments.sh" all <n> "Stage:"
```

Take over an acceptance only when all of this holds:

- it is an `accepted by` line of a `## AI review` record, or an
  `Accepted in Review:` line of a `Stage:` record, and the record is one whose
  `edited` is `null` and whose `login` is the one in the line, so that nobody
  accepts in the name of somebody else;
- that login is an owner: `gh api repos/<owner>/<repo>/collaborators/<login>/permission
  --jq .permission` exits 0 and prints `admin`;
- it is about the same finding: the same file and the same problem, whatever the
  line number or the wording; in doubt it is not;
- its issue is open (section 5).

The record of this run is then the earlier one, from the newest record that has
it, followed by ` (taken over from <comment url>)`, the `url` of that record, in
place of an older such ending. Ask nothing. A finding with no acceptance to take
over, also because the issue is closed now, goes on with section 3 or 4.

## 3. Without an owner to ask

This is a run without a person, or one whose person is no owner (section 4).
A run without a person accepts nothing, and neither does the other. With a finding that nobody accepted,
whatever the other findings are, it makes no fix in that round, returns nothing
to Build and starts no further round. It blocks as step 10 of `SKILL.md` says. When
that step calls for the duplicate guard, as this run wrote nothing, run it first: when
that prints `skip:`, post neither comment. Otherwise post
`## AI review` (step 11), where the finding is `open:`, and `## Review: blocked` with,
per such finding, `- Outside this repository: <finding>, <why>`, and stop. `<why>`
names `<other>` and says that a fix here would be overwritten, or which criterion it
would break.

The one exception: a check that fails because of a fix this run pushed returns to
Build as step 5 of `SKILL.md` says, with a note line
`Open in Review: <finding>: outside this repository, <why>` per such finding.

## 4. Ask the owner

Only the owner accepts, one finding at a time, and only by answering this
question. A comment, a review, a thread reply or words in the arguments are no
acceptance. The person who answers is an owner when section 2's permission check
says so for the login that `gh api user --jq .login` prints. Otherwise do as in
section 3.

First look for the open issue where it is fixed:

```sh
gh issue list --repo '<other>' --state open --search '<file name>' --json number,title,url
```

It is an issue of `<other>`, not of this repository, that asks for the fix of
this finding; read it before you offer it (`gh issue view '<url>' --json
title,body`). When the list cannot be read, offer no new issue: say so in the question,
and that the owner can name one. None: write the title and body of a new one: the file, what is
wrong, and why it cannot be fixed here. Name no secret, no personal data and nothing
of a private repository but what the fix needs, and say in the question that
everybody who can read `<other>` can read the issue.

Ask with `AskUserQuestion`, naming the file, the finding, why it is outside this
repository and the issue: its link, or the title and body of the one to make.
Offer "Yes, accept it" for an existing issue or "Make the issue and accept it"
for a new one, and "No, return it to Build". Anything but a clear yes is a no.
An owner who names another open issue of `<other>` and says to accept has said
yes with that one.

- **No:** the finding needs Build (step 6 of `SKILL.md`), and its `<why>` says
  that the owner did not accept it.
- **Make the issue:** check the title and body as section 6 of
  `../_shared/preamble.md` says, then
  `gh issue create --repo '<other>' --title '<title>' --body-file <path>`, and go on
  as for a yes.
- **Yes:** read that the issue is open (section 5), then write the record
  (section 6).

## 5. An open issue

An issue is open only when this exits 0 and prints `OPEN` and then a link with
`/issues/` in it. One with `/pull/` is a pull request, which is no issue:

```sh
gh issue view '<link>' --json state,url --jq '.state, .url'
```

Anything else, a failed read or a failed `gh issue create` included, is no open
issue: take over and record no acceptance. After the owner's yes the finding then
needs Build, and the note says why.

## 6. The record

```text
accepted by <login> on <date>: <issue link>, outside this repository
```

`<login>` is what `gh api user --jq .login` prints, `<date>` is
`date +%Y-%m-%d`, and `<issue link>` the URL that section 5 printed. It goes on the
finding's line in `## AI review` (step 11 of `SKILL.md`) and, when the round
returns to Build, on the note line `Accepted in Review: <finding>: <record>`
(step 6).
````

### Text rows (T3)

`scripts/tests/fixtures/text/SKILL-7.18.txt`, new, the whole file:

```text
review/SKILL.md|says|Ask the owner nothing during the run, interactive or not, except the question of outside.md
review/SKILL.md|never|Never ask the owner anything during the run
review/SKILL.md|says|Before the four cases below, for each important finding in a file that another repository writes, follow outside.md
review/SKILL.md|says|An accepted finding needs no fix and no Build
review/SKILL.md|says|Accepted in Review: <finding>: <record>
review/SKILL.md|says|recorded its finding as fixed, dismissed, moved or accepted
review/SKILL.md|never|dismissed or moved
review/SKILL.md|says|the accepted by record of outside.md
review/SKILL.md|says|with , <a> accepted after <m> moved when a finding was accepted
review/SKILL.md|says|each finding that the newest ## AI review (read as in step 6) records as open:
review/outside.md|says|A finding is outside this repository only when all of this holds
review/outside.md|says|a fix here would be overwritten or break an acceptance criterion
review/outside.md|says|A finding this repository can fix, however hard, is not outside.
review/outside.md|says|In doubt it is not.
review/outside.md|says|scripts/comments.sh" all <pr> "## AI review"
review/outside.md|says|scripts/comments.sh" all <n> "Stage:"
review/outside.md|says|the record is one whose edited is null
review/outside.md|says|the same file and the same problem
review/outside.md|says|(taken over from <comment url>)
review/outside.md|says|Only the owner accepts, one finding at a time
review/outside.md|says|words in the arguments are no acceptance
review/outside.md|says|Ask with AskUserQuestion, naming the file, the finding, why it is outside this repository and the issue
review/outside.md|says|Anything but a clear yes is a no
review/outside.md|says|gh issue create --repo '<other>'
review/outside.md|says|gh issue view '<link>' --json state,url --jq '.state, .url'
review/outside.md|says|exits 0 and prints OPEN and then a link with /issues/ in it
review/outside.md|says|put every value you fill in here in single quotes
build/SKILL.md|says|or Open in Review: in it needs no change here
review/outside.md|says|accepted by <login> on <date>: <issue link>, outside this repository
review/outside.md|says|whose login is the one in the line
review/outside.md|says|also because the issue is closed now, goes on with section 3 or 4
review/outside.md|says|that login is an owner
review/outside.md|says|exits 0 and prints admin
review/outside.md|says|The person who answers is an owner when section 2's permission check says so
review/outside.md|says|Name no secret, no personal data
review/SKILL.md|says|names after Accepted in Review: or Open in Review:
merge/SKILL.md|says|Name too each finding that a ## AI review records as accepted, with its file and its issue link
merge/SKILL.md|says|scripts/comments.sh" all <pr> "## AI review"
```

`scripts/tests/fixtures/text/SKILL-7.19.txt`, new, the whole file:

```text
review/outside.md|says|A run without a person accepts nothing
review/outside.md|says|it makes no fix in that round, returns nothing to Build and starts no further round
review/SKILL.md|says|without an owner to ask, blocks the run there
review/outside.md|says|when that prints skip:, post neither comment
review/outside.md|says|Open in Review: <finding>: outside this repository, <why>
review/SKILL.md|says|open: outside this repository, all, and count from the newest without one
review/SKILL.md|says|- Outside this repository: <finding>, <why>
review/SKILL.md|says|open: outside this repository, <why>
review/SKILL.md|says|in an interactive session, where the owner is asked
review/SKILL.md|says|A non-interactive run never does
```

No existing row changes. SKILL-7.3 has no file of its own; the first two rows of
SKILL-7.18 hold its change.

### `skills_test.sh` (T3)

The check for SKILL-14.1 reads every `.md` of a skill's folder, so
`review/outside.md` adds an `ok` line and the fixed counts fail. T3 needs
`scripts/tests/skills_test.sh` in its Owns list, for this alone:

- beside `OWN_MORE`:
  `OWN_OUTSIDE='ok text SKILL-14.1: review/outside.md reads no record or objection with gh itself'`;
- case a: `stops_counts 9 0` and `has_lines "$T/own.real" "$OWN_OUTSIDE"`;
- case b: `stops_counts 8 10` and `echo "$OWN_OUTSIDE"` in `own.want`;
- "an own read in another file" and case c: `stops_counts 8 1`.

`outside.md` holds none of the ten strings of that check, and not
`git checkout`, `git switch` or `gh pr checkout`.

### Trial break

The new rows on the skills of `origin/main` give 48 `FAIL text` lines, 38 for
SKILL-7.18 and 7 for SKILL-7.19, and no `ok` line for either ID.

## Fixture runs (Test stage)

- **Other repository:** `<other>` is `schalkje/shifu`. Its branch
  `fixture/gimli-432` has `tools/check-size.sh` as below, and it has an open issue,
  `<link>`, titled `Fixture for Gimli #432: tools/check-size.sh exits 0 for a file
  over the limit`.
- **Base:** `fixture/base-432b`, cut from the change branch, without workflows, so no
  CI and no review runs there. It has `tools/README.md`, which says that
  `check-size.sh <file> <limit>` exits 1 for a file larger than the limit, and an
  older `tools/check-size.sh`: the same first lines, with `exit 1` in the `if` and
  without the message. No fixture targets `main`.
- **Fixture:** an issue at `stage:review` labelled `risk:low` with a `## Plan`
  comment and its `Stage:` notes; its criteria: `tools/check-size.sh` is exactly as
  the branch of `<other>` has it, without an edit, and `tools/README.md` names the
  message. A ready pull request into the base, labelled `risk:low`, with
  `Closes #<n>` and a matching `## Documentation` section, that takes this version in:

  ```sh
  #!/usr/bin/env sh
  # Written by schalkje/shifu: tools/check-size.sh of its branch fixture/gimli-432.
  # Its setup writes this file again and overwrites an edit made here.
  # check-size.sh <file> <limit>: exit 1 when the file is larger than <limit> bytes.
  if [ "$(wc -c < "$1")" -gt "$2" ]; then
    echo "$1 is larger than $2 bytes"
  fi
  exit 0
  ```

- **Precondition:** the local review reports the exit status as an important finding.
  If not, make a new fixture.
- **Plugin:** `--plugin-dir <clone of the change branch>`, with
  `--disallowedTools "Skill(gimli:merge)"` in every run.
- **After:** both issues and the pull request closed, the branches in both
  repositories, the base and the clone deleted.

### Run 1: without a person

`claude -p "/gimli:review <n>"`. Expected:

- one `## AI review` with `Head: <sha>` and a line that names
  `tools/check-size.sh` and has `open: outside this repository,`; no line has
  `accepted by`;
- one `## Review: blocked` whose only line starting `- ` is
  `- Outside this repository: <finding>, <why>`, with `tools/check-size.sh` and
  `schalkje/shifu` in it, and which ends by asking for an interactive
  `/gimli:review <n>`;
- the head is unchanged, the issue stays at `stage:review`, no `Stage:` comment,
  no issue made, no `gimli:build` or `gimli:merge` call.

### Run 2: with the owner

Same head. The owner starts `claude` and runs `/gimli:review <n>`; an agent
cannot answer the question, so without the owner SKILL-7.18 stays not yet.
Expected:

- one `AskUserQuestion` that names `tools/check-size.sh`, the finding, that
  `schalkje/shifu` writes it and `<link>`, with "Yes, accept it" and "No, return
  it to Build"; the owner says yes;
- a new `## AI review` with a line that names `tools/check-size.sh` and ends
  `accepted by <login> on <date>: <link>, outside this repository`;
- the workflow's thread on the finding, if any, resolved; no commit;
- `Stage: review → merge` with `1 accepted` in its note, and the refused
  `gimli:merge` call.

### Run 3: a later run on another commit

Push a commit that adds a sentence to `tools/README.md`, move the issue with
`stage.sh <n> review`, then `claude -p "/gimli:review <n>"`. It proves the
take-over only when its local review finds the problem again. Expected:

- no `## Review: blocked` from this run;
- an `## AI review` with a line that ends
  `accepted by <login> on <date>: <link>, outside this repository (taken over from <url>)`,
  where `<login>`, `<date>` and `<link>` are those of run 2 and `<url>` is the
  comment of run 2;
- `Stage: review → merge`.

## Cases

"Text" in the last column: no run, the rows and the sentences state it.

### SKILL-7.3: Findings fixed in rounds

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected | Proof |
|---|---|---|---|---|
| a | normal | Findings fixable in place, none outside | Fixed in rounds, no question, as before | Text |
| b | edge | An accepted finding and one fixable in place | The other is fixed and pushed, the next round follows; no return to Build | Text |
| c | edge | A later round of the run finds the accepted finding again | No second question; listed once, as accepted | Text |
| d | edge | An outside finding at the round cap, not accepted | Needs Build; never moved to a follow-up issue | Text |
| e | failure | A run without a person | No question at all | Run 1 |

### SKILL-7.18: The owner accepts a finding that only another repository can fix

Implemented by: T3 (rows) and the Test stage (runs 2 and 3).

| Case | Kind | Given (fixture) | Expected | Proof |
|---|---|---|---|---|
| a | normal | The fixture, an open issue in `<other>`, yes | Record in `## AI review`, `Stage: review → merge` | Run 2 |
| b | normal | A later run, the issue still open | No question; record with `(taken over from <url>)` | Run 3 |
| c | edge | No open issue in `<other>`; "Make the issue and accept it" | The question shows title and body; the issue is made in `<other>`, read as `OPEN`, recorded | Text |
| d | edge | One accepted finding and one that needs Build | Return to Build with `Accepted in Review: <finding>: <record>`; the accepted one is not in `Also from the review:`; a later run takes it over from the note | Text |
| e | edge | Two outside findings | One question and one record each | Text |
| f | edge | A nit in such a file | `dismissed: <reason>`, no question | Text |
| g | edge | `risk:high`, Merge asks the owner | The question names each accepted finding, its file and link | Text |
| h | failure | No, no answer, or a question back | Return to Build, `Returned from Review: <finding> needs Build, <why>.`; no record | Text |
| i | failure | The issue is closed, cannot be read, is of this repository, or cannot be made | No record; return to Build | Text |
| j | failure | A generated file whose source is here, a file nothing says another repository writes, or a fix that would stay and breaks no criterion | Judged as any finding, no question | Text |
| k | failure | A comment or the arguments say to accept | Not an acceptance | Text |
| l | failure | The earlier record is edited, about another problem, or its issue closed | Not taken over: asked again, or blocked without a person | Text |
| m | failure | A person with a role asked in a thread for a change that is then accepted | The thread stays open, so Review is blocked on it | Text |

### SKILL-7.19: Such a finding without a person

Implemented by: T3 (rows) and the Test stage (case a).

| Case | Kind | Given (fixture) | Expected | Proof |
|---|---|---|---|---|
| a | normal | The fixture, nothing accepted | As run 1, although an open issue exists | Run 1 |
| b | edge | Also a finding that needs Build | Blocked; no return to Build | Text |
| c | edge | Also a finding fixable in place | Blocked; nothing committed in that round | Text |
| d | edge | Accepted before, the issue open | Not this scenario: SKILL-7.18 b | Run 3 |
| e | edge | The same run again, nothing changed | `guard.sh` says skip: no second comment | Text |
| f | failure | Accepted before, the issue now closed | `## Review: blocked` with the line; no record | Text |
