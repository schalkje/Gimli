# Test design: Check Merge's criteria with one tested script

Part of the [change folder for #376](design.md).

The cases for SKILL-8.18 and SKILL-8.19 of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes
`scripts/merge-check.sh` to what is below, T4 `scripts/tests/merge-check_test.sh`,
and T5 the Merge skill and its rows in `scripts/tests/skills_test.sh`.

The rule behind every choice here: what is unclear is not met or exit 3, never
met.

## Shared fixtures and conventions

### The command

`merge-check.sh <issue> <pr>`. Below, 5 is the issue and 7 the pull request.

| Exit | Standard output | Standard error |
|---|---|---|
| 0, 1 | The whole answer, `complete` last | What `comments.sh` or `gh` said, if anything; no part of the answer |
| 2 | Nothing | Not exactly two arguments: the script's header. Not a number: `merge-check.sh: issue must be a number, got 'x'` (`require_number`, for either). The same number twice: `merge-check.sh: issue and pull request are both #7`. No `gh` call |
| 3 | Nothing | Its last line says which read failed |

The answer is kept until everything is read and judged, and printed at once. The
first read that fails or is not whole ends the script: nothing is asked after it.

### The answer

The lines in this order. A criterion has its `met:` line or its `- ` lines, never
both and never neither. Exit 0 when there is no `- ` line, else 1.

1. `head: <sha>`
2. `tier: <tier>`: the highest of the four known tiers on the pull request and the
   issue, or `none`.
3. One `adr:` line per ADR the pull request adds, in the order of the files:
   `adr: <path> free` or `adr: <path> taken by docs/adr/<name>`. They never change
   the exit status.
4. The criteria:

| Criterion | Met | Not met: every line that holds, in this order |
|---|---|---|
| Draft | `met: Draft` | `- Draft: the pull request is a draft` |
| Risk | `met: Risk` | `- Risk: the pull request has no risk:* label` |
| | | `- Risk: unknown label <label>`, per label, once each, the pull request's first |
| AI review | `met: AI review` | `- AI review: no ## AI review comment newer than and naming the head commit <sha>` |
| | | `- AI review: no local review of the whole diff, which <tier> needs`, `<tier>` being `risk:high` or `risk:critical` |
| CI | `met: CI` | `- CI: no run on <sha> since the pull request was marked ready`, then the detail `  <the line of ci.sh>` |
| | | `- CI: <check> <state>, <link>`, without `, <link>` when the link is empty; per check, in the order `gh` lists them |
| Review threads | `met: Review threads` | `- Unresolved review thread: <path>:<line>, started by <login>`, without `:<line>` when the line is null; per thread, in the order of `comments.sh` |
| Mergeable | `met: Mergeable` | `- Mergeable: the pull request is not open` |
| | | `- Mergeable: the pull request conflicts with <base>` |

5. `complete`

`UNKNOWN` mergeability is `met: Mergeable` with the detail
`  GitHub has not worked out yet whether it conflicts`. These two details, of CI and
Mergeable, are the only ones. `<sha>` is always the whole head sha.

The lines go into a comment, so in everything printed an at-sign that stands before
`claude`, in any case, also with more at-signs between, is printed as `?`. All other
text stays as it is.

### The reads

In this order. Rows are tab-separated (`@tsv`), made with `gh`'s `--jq`; the rules
work on the rows in shell or `awk`. A CR at the end of a row is dropped. `REPO` is
`repos/{owner}/{repo}`; the GraphQL calls pass `-F owner='{owner}' -F repo='{repo}'`.

| Read | Call | Rows | Whole when |
|---|---|---|---|
| `merge 5 7` | `gh api graphql -F n=5 -F pr=7`, `query merge(...)`: `pullRequest(number:$pr) { state isDraft headRefOid baseRefName mergeable changedFiles commits(last:1) { nodes { commit { oid committedDate } } } labels(first:100) { pageInfo { hasNextPage } nodes { name } } } issue(number:$n) { labels(first:100) { pageInfo { hasNextPage } nodes { name } } }` | `pr` `<state>` `<isDraft>` `<head>` `<base>` `<mergeable>` `<changedFiles>` `<commit oid>` `<committedDate>`; `label` `pr` or `issue` `<name>` per label; `more` `pr` or `issue` when there is a next page; last `end`, only when neither object is null | Exactly one `pr` row, first; no `more`; `end` last; state `OPEN`, `CLOSED` or `MERGED`; draft `true` or `false`; mergeable `MERGEABLE`, `CONFLICTING` or `UNKNOWN`; a full sha; the commit oid is the head; a time as `2026-12-28T10:00:00Z`; a number of files; a base that is not empty |
| `newest 7` | `sh <folder>/comments.sh newest 7 "## AI review"` | | See below |
| `since-ready 7` | `sh <folder>/ci.sh since-ready 7` | | See below |
| `checks 7` | `gh pr checks 7 --json name,bucket,state,link` | `check` `<bucket>` `<state>` `<link>` `<name>` per check; last `end` | `end` last; bucket `pass`, `skipping`, `fail`, `cancel` or `pending`; state and name not empty. Then the exit status does not count. A status other than 0, no row, and `no checks reported` on standard error is whole too: there is no check |
| `objections 5 7` | `sh <folder>/comments.sh objections 5 7` | | See below |
| `files 7` | `gh api --paginate "REPO/pulls/7/files?per_page=100"` | `file` `<status>` `<filename>` `<previous filename, or empty>` per file | As many rows as `changedFiles`; status one of `added`, `removed`, `modified`, `renamed`, `copied`, `changed`, `unchanged` |
| `adrs`, only when the pull request adds an ADR | `gh api graphql`, `query adrs(...)`: `main: object(expression:"refs/heads/main") { __typename } dir: object(expression:"refs/heads/main:docs/adr") { ... on Tree { entries { name } } }` | `name` `<entry>` per entry; last `end`, only when `main` is a `Commit` | `end` last. A null `dir` is a `main` without ADRs |
| `head 7` | `gh api graphql -F pr=7`, `query head(...)`: `pullRequest(number:$pr) { headRefOid }` | one: `<head>` | One full sha |

A read of its own is whole only when `gh` also exits 0 (except `checks`) and every
row has the form given. If not, the last line is
`merge-check.sh: could not read <what>`:

| Read | `<what>` |
|---|---|
| `merge 5 7` | `pull request #7 and issue #5` |
| `checks 7` | `the checks of #7` |
| `files 7` | `the files of #7` |
| `adrs` | `the ADRs on main` |
| `head 7` | `the head of #7` |

**One head.** `head:` is the one of `merge`, and the sibling scripts and the checks are
asked between it and `head`. When `head` gives another sha:
`merge-check.sh: the head of #7 moved from <old> to <new>`, exit 3.

**The sibling scripts** are called from the script's own folder, with `sh`. Their
standard error is passed on, so their own line stays the last one.

| Answer | Then |
|---|---|
| Status 3 | Exit 3, no line added |
| Any status not in this table | Exit 3, `merge-check.sh: <ci.sh since-ready, comments.sh newest or comments.sh objections> ended with status <status>` |
| `newest` 0 | One line, `record {...}` with a `created` time and a `body` |
| `newest` 1 | There is no such comment |
| `since-ready` 0 | One line that starts `yes: ` or `not applicable: ` |
| `since-ready` 1 | One line that starts `no: `: the detail |
| `objections` 0 | Only lines that start `objection `, `thumbs-down `, `later ` or `thread `, then `complete`. Only `thread` is used |

Another output at these statuses: exit 3,
`merge-check.sh: unexpected answer from <the same name>`. A failing `awk` is exit 3
too, with any line.

### How it decides

- **Labels.** Every label whose name starts with `risk:`, in any case, counts. It is
  known only as exactly `risk:low`, `risk:medium`, `risk:high` or `risk:critical`;
  `Risk:High` is unknown. A pull request with only an unknown one has a label.
- **AI review, the first line.** It is printed unless the newest comment was
  `created` after `committedDate` (the same second is not after) **and** its body has
  a line that, without backticks, `*`, a `- ` before it and spaces around it, starts
  with `Head: ` and the whole `<sha>`, with no letter or digit after it. The `edited`
  time does not count. Review writes that line; nothing else names the head, so a
  comment in other words blocks until Review runs again.
- **AI review, the second line.** Only at tier high and critical, judged by itself:
  printed unless the newest comment, whatever its age, has a line that is exactly
  `Round <digits>: local review, whole diff.`, without backticks, `*`, a `- ` before
  it and spaces around it. Without any comment both lines are printed.
- **The body is JSON.** `\n` and `\r` end a line, `\t` is a space, `\\` is one
  backslash: the text `\\nHead` is no new line. `created` is the field, not the
  same words in the body.
- **CI.** `since-ready` and the checks are judged by themselves; the checks are read
  also after a no. The check named exactly `review` is left out, whatever its bucket.
  `fail`, `cancel` and `pending` are not green. No check at all is green.
- **Draft.** The rest is checked as for any other, so a draft also has the CI line:
  `ci.sh` answers `no: the pull request is a draft`.
- **Threads.** In path and login only `\"` and `\\` are decoded.
- **An added ADR** is a file whose path matches `^docs/adr/[0-9]{4}-[^/]+[.]md$`, with
  status `added`, or `renamed` or `copied` from another path. It is taken when `main`
  has an entry in `docs/adr` that starts with the same four digits and has another
  name; the first one in the list is printed.
- **More than 3000 files:** GitHub lists no more, so the count differs: exit 3.

### The script test (T4)

- **A folder with copies.** `merge-check.sh` and `lib.sh` are copied once into
  `$T/fake` beside a stub `ci.sh` and `comments.sh`, and once into `$T/real` beside the
  real two. Only the R cases use `$T/real`.
- **Stubs.** `gh`, first on `PATH`, prints the recorded rows of a call and its status
  and standard error, as in `ci_test.sh`; the sibling stubs do the same. Each logs its
  call by the name in the "Read" column. Any other call or argument, and `files`
  without `--paginate`, exits 97. The stubs start no process: `read` and `printf` only.
- **Cheap cases.** Each case has its own folder with its answers, log, output and
  status, given to the stubs in `STUB_DIR`. It holds only the files that differ from a
  base folder, where the stub looks next. Cases run in the background, at most 8 at a
  time, then `wait`. After the last, one loop in the test's own shell compares and
  reports them in order, without a process per case.
- **Compared:** the whole standard output and the status; at status 2 the whole
  standard error, at 3 its last line; the calls where a case gives them.
- Lines start `ok text <ID>:` or `FAIL text <ID>:` with the case: only the runs prove
  the scenarios. Last `merge-check_test: <p> passed, <f> failed`, exit 1 if any failed.
- With `jq` the filter cases run the script's own filters on JSON; without it
  `skip: jq is not installed, the filter cases did not run`.
- `H` is 40 times `a`, `O` 40 times `c`. Times are `2026-12-28T<hh:mm>:00Z`, below only
  `hh:mm`.

**The base fixture:** open, no draft, head `H` committed `10:00`, base `main`,
`MERGEABLE`, 1 changed file, `risk:low` on the pull request and the issue, each with
another label too. `newest`: created `11:00`, body
`## AI review\n\nHead: H.\n\nNo findings.` `since-ready`: `yes: x`. Checks: `pass`
`trace`. `objections`: `complete`. Files: `modified README.md`. `head`: `H`. Its
output, exit 0, is **OK**:

```text
head: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
tier: low
met: Draft
met: Risk
met: AI review
met: CI
met: Review threads
met: Mergeable
complete
```

Below, a line that is given replaces the `met:` line of its criterion, or the `head:`
or `tier:` line; `adr:` lines come after `tier:`. All other lines are those of OK. The
status is 1 when a `- ` line is given and 0 when not, unless the case says otherwise.
`REVIEW` is `- AI review: no ## AI review comment newer than and naming the head commit H`,
`LOCAL(t)` is `- AI review: no local review of the whole diff, which risk:t needs` and
`RUN` is `- CI: no run on H since the pull request was marked ready`, all with `H` in
full. `ROUND` adds `\nRound 2: local review, whole diff.` to the body of the comment.

**Trial break.** Case a with OK without its `met: CI` line must not hold.

## Cases

### SKILL-8.18: One script reads the criteria of Merge

Implemented by: T4 (the cases), T5 (the rows) and the fixture runs.

**Met, and the tier**

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | Base | OK; calls `merge 5 7`, `newest 7`, `since-ready 7`, `checks 7`, `objections 5 7`, `files 7`, `head 7`; no `adrs` |
| b | normal | `risk:medium` on both | `tier: medium` |
| c | normal | `risk:high` on both, ROUND; the same with `risk:critical` | `tier: high`; `tier: critical` |
| d | edge | `risk:low` on the pull request, `risk:high` on the issue, ROUND; the other way round | each `tier: high` |
| e | edge | `risk:low` and `risk:medium` on the pull request, none on the issue | `tier: medium` |

**One criterion not met**

| Case | Kind | Given | Expected |
|---|---|---|---|
| f | failure | A draft, `since-ready` 1 with `no: the pull request is a draft` | `- Draft: the pull request is a draft`; RUN and `  no: the pull request is a draft` |
| g | failure | No `risk:` label on the pull request, `risk:medium` on the issue | `tier: medium`; `- Risk: the pull request has no risk:* label` |
| h | failure | No `risk:` label on either | `tier: none`; the line of g |
| i | failure | `risk:low` and `risk:huge` on the pull request, `risk:huge` and `Risk:High` on the issue | `tier: low`; `- Risk: unknown label risk:huge`, `- Risk: unknown label Risk:High` |
| j | failure | Only `risk:huge` on the pull request, none on the issue | `tier: none`; only `- Risk: unknown label risk:huge` |
| k | failure | `newest` 1 | REVIEW |
| l | failure | The comment created `10:00`; created `09:00` and edited `11:00` | each REVIEW |
| m | failure | Bodies that do not name it, one case each: `Head: O.`; `Head: aaaaaaa` (7); `Head: ` and 41 times `a`; `Commit: H`; `Ahead: H`; `The Head: H`; `Head:\nH`; `- x.sh:1: fixed in H` | each REVIEW |
| n | edge | Bodies that name it: ``**Head:** `H` ``; `- Head: H. Round 1: x.` after `\r\n` | each OK |
| o | edge | The body `x \\nHead: H` (a backslash and an n in the text); a `created` `09:00` with `\"created\":\"2026-12-28T11:00:00Z\"` in the body | each REVIEW |
| p | failure | `risk:high`, no ROUND; `risk:critical` on the issue alone, no ROUND | `tier: high`, LOCAL(high); `tier: critical`, LOCAL(critical) |
| q | failure | `risk:high`, the body with `Round 1: the workflow's review, x.`, `Round 2: local review of the fixes.` and `Round 3: no local review, whole diff.` | `tier: high`; LOCAL(high) |
| r | edge | `risk:high`, the body with `` - `Round 1: local review, whole diff.` `` | `tier: high` |
| s | failure | `risk:high`, `newest` 1; ROUND, but the comment created `09:00` | `tier: high`; REVIEW and LOCAL(high); then only REVIEW |
| t | failure | `since-ready` 1 with `no: no run of x on H`; the same and a check `fail` `FAILURE` `https://ci/1` `trace` | RUN and `  no: no run of x on H`; then also `- CI: trace FAILURE, https://ci/1` |
| u | failure | Checks `fail` `FAILURE` `https://ci/1` `a`, `pass`, `cancel` `CANCELLED` `https://ci/2` `b`, `pending` `IN_PROGRESS` and no link `c d`; `gh` exits 1 | `- CI: a FAILURE, https://ci/1`, `- CI: b CANCELLED, https://ci/2`, `- CI: c d IN_PROGRESS` |
| v | edge | Checks `fail`, `cancel` and `pending` named `review`, and `skipping` `x`, `gh` exits 8; no row, `gh` exits 1 with `no checks reported on the 'x' branch`; `end` alone; `since-ready` 0 with `not applicable: x` | each OK |
| w | failure | A check `fail` named `review / x` | `- CI: review / x FAILURE, <link>` |
| x | failure | `thread` with path `a "b".md`, line 3, login `mona`; one with line null, login `ghost`; around them an `objection` whose body holds `thread {`, a `thumbs-down` and a `later` | `- Unresolved review thread: a "b".md:3, started by mona`, `- Unresolved review thread: <path>, started by ghost` |
| y | edge | Only an `objection`, a `thumbs-down` and a `later` | OK: they are for the skill to judge |
| z | failure | `CONFLICTING`, base `release/1`; state `CLOSED`; state `MERGED` with `UNKNOWN` | `- Mergeable: the pull request conflicts with release/1`; `- Mergeable: the pull request is not open` (twice) |
| aa | edge | `UNKNOWN` | `met: Mergeable` and `  GitHub has not worked out yet whether it conflicts` |
| ab | failure | All at once: a draft, no label, `newest` 1, `since-ready` 1, a failed check, a thread, `CONFLICTING` | The lines of f, h, k, t (both), x (the first) and z (the first), in the order of the criteria; no `met:` line |
| ac | edge | A failed check whose name is an at-sign and `Claude x` (the test joins the two, as `lib.sh` does) | `- CI: ?Claude x FAILURE, <link>` |

**ADRs.** `main` has `0001-a.md`, `0015-x.md`, `README.md` and `template.md`.

| Case | Kind | Given | Expected |
|---|---|---|---|
| ad | normal | `added docs/adr/0016-new.md`; again without `docs/adr` on `main` (`end` alone) | `adr: docs/adr/0016-new.md free`; `adrs` between `files 7` and `head 7` |
| ae | normal | `added docs/adr/0015-new.md` | `adr: docs/adr/0015-new.md taken by docs/adr/0015-x.md`; exit 0 |
| af | edge | `renamed` from `docs/adr/0014-b.md` and `copied` from `docs/x.md`, to `0016-b.md` and `0015-c.md` | free, then taken by `docs/adr/0015-x.md` |
| ag | edge | `modified`, `changed`, `removed` of `docs/adr/0015-x.md`; `added` of `docs/adr/README.md`, `docs/adr/template.md`, `docs/adr/16-x.md`, `docs/adr/0016-x/y.md`, `x/docs/adr/0016-x.md`; `renamed` from the same path | OK, no `adr:` line, no `adrs` |
| ah | edge | `added docs/adr/0015-x.md` | free: `main` has no other file with that number |
| ai | edge | ae and a failed check | the `adr:` line of ae and the `- CI:` line; exit 1 |

**Failed reads.** Exit 3, no standard output, no call after the read named.

| Case | Kind | Given | Last line of standard error |
|---|---|---|---|
| aj | failure | `merge`: `gh` exits 1 after whole rows; no output; no `end`; no `pr` row; two; a row with a field less; a `more` `pr` and a `more` `issue`; draft `null`; mergeable `NEW`; state `NEW`; a head that is no sha; commit oid `O`; an empty time | `merge-check.sh: could not read pull request #7 and issue #5` |
| ak | failure | `newest` 3 with `comments.sh: could not read the comments of #7`; `objections` 3 with `comments.sh: could not read the reviews of #7`; `since-ready` 3 with `ci.sh: could not read the runs on H` | That line |
| al | failure | `newest` 2; `objections` 1; `since-ready` 127, each silent | `merge-check.sh: comments.sh newest ended with status 2`; `… comments.sh objections ended with status 1`; `… ci.sh since-ready ended with status 127` |
| am | failure | `newest` 0 with no output, two records, or `created` null; `since-ready` 0 with no output or `no: x`, 1 with no output or `yes: x`; `objections` 0 with no output, a `thread` without `complete`, or a line `new {}` | `merge-check.sh: unexpected answer from <name>` |
| an | failure | `checks`: rows without `end` and status 0; no output and status 1 with another message; bucket `new`; an empty state; a `check` row, status 1 and `no checks reported`, no `end` | `merge-check.sh: could not read the checks of #7` |
| ao | failure | `files`: `gh` exits 1 after all rows; 1 row of 2; 2 of 1; status `new` | `merge-check.sh: could not read the files of #7` |
| ap | failure | ad, with `adrs`: `gh` exits 1; no `end` (no `main`) | `merge-check.sh: could not read the ADRs on main` |
| aq | failure | `head`: `gh` exits 1; no output; no sha | `merge-check.sh: could not read the head of #7` |
| ar | failure | A criterion not met (u) and `head` fails | As aq, no standard output: a failed read goes before a line |
| as | failure | An `awk` first on `PATH` that exits 1; no `lib.sh` beside the script | exit 3; for the second `merge-check.sh: lib.sh not found next to the script` |
| at | failure | No argument; `5`; `5 7 8`; `x 7`; `5 x`; `7 7` | exit 2, as in "The command"; no call |

**With the real `ci.sh` and `comments.sh`,** on one `gh` stub that also answers their
reads (`ready`, `workflows`, `runs`, `count`, `comments`, `reviews`, `threads`):

| Case | Kind | Given | Expected |
|---|---|---|---|
| R1 | normal | The base fixture in their rows, with a run since ready | OK |
| R2 | failure | Only a run from before ready, no `## AI review`, an unresolved thread on `a.md` line 3 by `mona` | REVIEW; RUN and the detail that starts `  no: run `; `- Unresolved review thread: a.md:3, started by mona` |
| R3 | failure | `runs` exits 1 | exit 3, `ci.sh: could not read the runs on H` |

**Filter cases (with `jq`),** each giving the rows of "The reads": `merge` whole, with
`hasNextPage` true, and with a null issue (no `end`); `checks` with an empty link;
`files` with and without `previous_filename`; `adrs` with a null `dir` (`end` alone) and
a null `main` (no `end`).

### SKILL-8.19: The criteria are checked again right before the merge

Implemented by: T4 (the cases), T5 (the rows) and a fixture run.

The script keeps nothing between two runs. Each case runs the base fixture, changes
one answer and runs again in the same folder; the second result is compared.

| Case | Kind | Given, for the second run | Expected |
|---|---|---|---|
| a | normal | Nothing changed | OK, the same as the first |
| b | edge | `risk:high` on the issue | exit 1, `tier: high`; LOCAL(high) |
| c | edge | Head `O` in `merge` and `head`; the same and a comment that names `O` | `head: O`; REVIEW with `O`; then OK with `head: O`, exit 0 |
| d | edge | With `added docs/adr/0016-new.md` in both runs: `main` now has `0016-y.md` | exit 0, `adr: docs/adr/0016-new.md taken by docs/adr/0016-y.md` |
| e | failure | A check is pending | exit 1, its `- CI:` line |
| f | failure | One run: `merge` gives `H`, `head` gives `O` | exit 3, nothing on standard output, `merge-check.sh: the head of #7 moved from H to O`, both in full |

Case b with ROUND, case c's last part and case d exit 0, so the exit status alone does
not let the skill merge: it compares the lines, as below.

## The skill (T5)

- **Step 1** finds the pull request, `<base>` and `<head>` as now. `<sha>` is the
  script's `head:`, the tier its `tier:`.
- **Steps 1 to 3** run the script once. Exit 0: go on. Exit 1: `## Merge: blocked` with each
  `- ` line and the detail lines below it, as printed. Exit 3, any other status, or
  output whose last line is not `complete`: `## Merge: blocked` with
  `- <the last line of its error output>`. The criteria come before a taken number, as now.
- **A draft** gets `## Merge: blocked` with its line, as SKILL-8.18 says. Today Merge only
  says so and stops. It merges nothing either way.
- **Review** starts its `## AI review` comment, below the heading, with the line
  `Head: <sha>`, the whole sha (`skills/review/SKILL.md`, step 11; under 500 lines).
- **The ways out stay** in the skill, for REVIEW and LOCAL (back to Review) and for RUN (a draft and
  ready again, or a push; else by hand).
- **What the script does not print, the skill still reads:** in step 5 the
  `committedDate` for the standing approval, with the command it has now; in step 6 the
  objections for the owner's question, with the command of step 5. A failed one, or a
  `thread` line, blocks as in step 5.
- **Step 7** runs the script again, right before `gh pr merge`. Exit 0 with the same
  `head:`, `tier:` and `adr:` lines, none of them taken: merge. Exit 0 with another one: go
  back to step 3 with the new output; a yes of the owner for the old one does not count.
  Any other status: as in step 2.

### Rows of `stops_table`

Remove these four rows of `merge/SKILL.md`:

```text
SKILL-14.1|merge/SKILL.md|says|scripts/comments.sh" newest <pr> "## AI review"
SKILL-8.17|merge/SKILL.md|says|scripts/ci.sh" since-ready <pr>
SKILL-8.17|merge/SKILL.md|says|before you read the checks
SKILL-8.17|merge/SKILL.md|says|below the list, without a - , the line the script printed
```

Change none. All others stay and must hold, among them SKILL-7.14
`no local review of the whole diff, which <tier> needs`, SKILL-8.14, SKILL-8.15, and of
SKILL-8.17 `- CI: no run on <sha> since the pull request was marked ready`,
`Exit 3 is a failed read` and never `gh run rerun`. Add at the end, in this order:

```text
SKILL-8.18|merge/SKILL.md|says|scripts/merge-check.sh" <n> <pr>
SKILL-8.18|merge/SKILL.md|says|Exit 0: every criterion is met
SKILL-8.18|merge/SKILL.md|says|with the lines below it that start with two spaces, as printed
SKILL-8.18|merge/SKILL.md|says|Exit 3 is a failed read, as is any other status and output whose last line is not complete
SKILL-8.18|merge/SKILL.md|says|- <the last line of its error output>
SKILL-8.18|merge/SKILL.md|never|isDraft
SKILL-8.18|merge/SKILL.md|never|scripts/comments.sh" newest <pr> "## AI review"
SKILL-8.18|merge/SKILL.md|never|scripts/ci.sh" since-ready <pr>
SKILL-8.18|merge/SKILL.md|never|gh pr checks <pr>
SKILL-8.18|merge/SKILL.md|never|--json mergeable
SKILL-8.18|merge/SKILL.md|never|/pulls/<pr>/files
SKILL-8.18|merge/SKILL.md|never|contents/docs/adr
SKILL-8.18|review/SKILL.md|says|Head: <sha>, the whole sha of the head commit, on a line of its own
SKILL-8.3|merge/SKILL.md|says|An adr: line with taken by: step 4, before anything else
SKILL-8.4|merge/SKILL.md|says|Before you ask, read the objections with the command of step 5
SKILL-8.19|merge/SKILL.md|says|Right before the merge, run the script of step 2 again
SKILL-8.19|merge/SKILL.md|says|the same head:, tier: and adr: lines
SKILL-8.19|merge/SKILL.md|says|go back to step 3 with the new output
SKILL-8.19|merge/SKILL.md|says|A yes for the old output does not count
SKILL-8.19|merge/SKILL.md|never|labels of the pull request and the issue again
SKILL-8.19|merge/SKILL.md|never|read the ADRs on main again
```

Code marks and bold are free, the words are not. No number in the cases of
`skills_test.sh` changes: they count the rows themselves, and the fixed counts are of
`test/SKILL.md`.
