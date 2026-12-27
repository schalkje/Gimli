# Test design: Read objections and records with a tested script

Part of the [change folder for #266](design.md).

The cases for the 12 scenarios of the
[stage-skills delta](specs/stage-skills/delta.md). T3 writes the script to it,
T4 its tests, T5 and T6 the skills, T7 the text checks, T10 the fixture runs.

## Shared fixtures and conventions

### Which first lines are a record

After removing trailing spaces, tabs and carriage returns, case-sensitive and
whole:

- one of these 16 headings: `## Refine: proposals`, `## Plan`,
  `## Plan: draft`, `## Plan: not ready`, `## Build: deviation`,
  `## Build: incomplete`, `## Test`, `## Test: blocked`,
  `## Evidence: blocked`, `## AI review`, `## Review: blocked`,
  `## Review: answered`, `## Merge: blocked`, `## Merge: waiting`, `## Retro`,
  `## Retro: range`;
- `Stage: <old> → <new>`: `<old>` is `none` or one or more stage names with a
  space between (`stage.sh` writes every label it found), `<new>` a stage name,
  `close` or `parent`. The stages are those of `stage.sh`;
- `Risk: <old> → <new>`: likewise with `none` and the four tiers of `risk.sh`;
- `Human approval: <word> instructed the merge on <yyyy-mm-dd>.`;
- `Standing approval: risk:medium merges under the project's rule when every check holds; no person instructed this merge (<yyyy-mm-dd>).`

This is what the skills and scripts write today, checked against their text,
plus `## Review: answered`. It is narrower than the expression in Merge, which
took any `Standing approval: risk:medium merges ...` for a record. A line that
just misses is a person's text and gets judged.

**Kind**, first match: `bot` when GitHub's author type is `Bot`, also with a
role and a record's first line; `record`, never a review, since the skills write
none; `person`.

### Arguments

All of these are checked before any call to `gh`.

- `<first line>` is one of the 16 headings; or it ends in `:` and is `Stage:`,
  `Risk:`, `Human approval:`, `Standing approval:` or the start of a listed
  heading (`## Plan:`). Anything else can never match, so it is exit 2 and not
  "nothing found". It is not trimmed.
- `<id>` is GitHub's node ID, the `id` the script prints (`IC_...`, `PRRC_...`,
  `PRR_...`): letters, digits and `_ = + / -`. The database numbers of
  comments, replies and reviews are separate series, so a number is ambiguous.

### Calls

In this order, one after the other. After a call that fails, no other is made.

| Command | Calls |
|---|---|
| `newest`, `all` | `comments <number>` |
| `acknowledged` | `comments <issue>`, `reactions <plan id>`, then roles |
| `objections` | `comments <issue>`, `comments <pr>`, `reviews <pr>`, `threads <pr>`, then roles |
| `show` | `one <id>` |

Each is a named GraphQL query, so the stub knows it by the text
`query <name>(`:

```text
gh api graphql --paginate -F owner='{owner}' -F repo='{repo}' -F n=<number> -f query='query comments($owner:String! $repo:String! $n:Int! $endCursor:String){...}' --jq <filter>
gh api graphql --paginate -f id=<id> -f query='query reactions($id:ID! $endCursor:String){...}' --jq <filter>
gh api graphql -f id=<id> -f query='query one($id:ID!){...}' --jq <filter>
gh api -i repos/{owner}/{repo}/collaborators/<login>
```

- `comments` reads `issueOrPullRequest`: `number`, `url`, the comments, and
  `down: reactions(content:THUMBS_DOWN first:100)` of the issue or pull request
  itself and of each comment. So thumbs-downs cost no call of their own.
- `threads` reads `comments(first:100)` per thread with its `hasNextPage`.
- `gh --paginate` follows the first `pageInfo` in the answer that has both
  fields. The paged list's `pageInfo { hasNextPage endCursor }` therefore stands
  before its `nodes` and before any other `pageInfo`; the others ask only
  `hasNextPage`.
- **Role lookup:** the status is the second word of the first output line
  (`HTTP/2.0 204 No Content`), whatever `gh`'s exit status. 204 is a role, 404
  none, anything else or no such line a failed read. At most once per login,
  and none when: a text already read shows that login with a role; the login is
  `null`; or it holds anything but letters, digits, `-` and `_` (then: no role).

### Rows between `gh` and `awk`

A row is an array, **each element through `tojson`, joined with a TAB**, one
row per line. A TAB, newline, CR, quote or backslash in a person's text is
escaped inside its field, so no text can make a field or a row. `awk` never
decodes a field: it compares it (`"## Plan"` with its quotes) and prints it as
it came. No printed text starts a line, so none can forge `complete`.

| Row | Fields |
|---|---|
| `"text"` | number, type (`"comment"`, `"review"`, `"reply"`), id, login or `null`, bot, role, created, edited or `null`, state or `null`, thread or `null`, url, first, cut, head, body: 16 with the name |
| `"thread"` | number, id, path, line or `null`, resolved, resolver or `null`, more (over 100 comments); before the rows of its comments: 8 |
| `"down"` | number, id of the comment or `null` for the issue or pull request itself, its url, reaction id, login or `null`, created: 7 |
| `"more"` | number, id or `null`, url: over 100 thumbs-downs there: 4 |
| `"reaction"` | id, login or `null`, content (`"THUMBS_UP"`), created: 5 |
| `"page"` | query name, number or `null`, `hasNextPage`; last row of every page: 4 |

- `bot`, `role`, `cut`, `resolved` and `more` are `true` or `false`; `role` is
  the author association `OWNER`, `MEMBER` or `COLLABORATOR`.
- `created` is `submittedAt` of a review and `publishedAt` of a reply, or
  `createdAt` without one: a draft counts from when it became visible. `edited` is
  `lastEditedAt`. Hiding a comment is no edit; no other time is asked for.
- `first` is the first line, trimmed; `head` the first 200 characters; `cut`
  says there are more. The filter makes them, so no `awk` cuts a character in two.
- A paged query repeats the issue's own `"down"` rows on each page. The same
  reaction id counts once.
- **A read is whole** only when `gh` exited 0, every row has a known name and
  its number of fields, and the last `"page"` row of each query says `false`.
- For `awk`: run it with `LC_ALL=C`; pass no text with `-v`, which reads
  escapes; use no `sprintf`, `printf` or `gsub` on a body (old `mawk` has
  buffer limits). Times compare as strings.

### Output

Each line is a word, a space and a JSON object without spaces, except
`complete`. Texts share one object, `<text>`:

```text
{"id":"o5","number":7,"type":"comment","kind":"person","login":"owen","role":true,"created":"2026-12-20T10:11:00Z","edited":null,"state":null,"thread":null,"url":"https://x/o5","cut":false,"body":"Please rename it"}
```

| Command | Prints |
|---|---|
| `newest` | `record <text>` |
| `all` | `record <text>` per record, then `complete`, also when there is none (exit 0) |
| `show` | `text <text>`, `number` and `thread` always `null` |
| `acknowledged` | one line per acknowledgement, reactions first: `acknowledged {"by":"reaction","login":"mona","created":"...","content":"THUMBS_UP","url":"<plan url>","body":null}` or `acknowledged {"by":"comment","login":"owen","created":"...","content":null,"url":"...","body":"..."}` |
| `objections` | `objection <text>`; `thumbs-down {"on":"plan","login":"mia","created":"...","url":"..."}` (`plan`, then `issue`, then `pull request`); `later <text>`; `thread {"id":"th1","path":"a.sh","line":3,"kind":"bot","login":"claude","comment":"<id of its first comment>","url":"..."}`; `complete` |

- `later` has `head` as `body`, and its `cut`. Elsewhere `cut` is `false` and
  `body` is whole.
- A login `null` prints as `"ghost"`. It never equals another login, `null`
  included: two deleted accounts are not one person.
- `newest` is the latest `created`, at the same time the one read last. `all`
  is in that order. The groups of `objections` are in the order read.

| Exit | Last line on stderr |
|---|---|
| 1 | `comments.sh: #7 has no "## Plan" by someone with a role` (`newest`; also `acknowledged` without a plan) |
| 1 | `comments.sh: nobody with a role acknowledged <plan url>` |
| 2 | usage, or `comments.sh: issue must be a number, got 'x'` (`lib.sh`), `comments.sh: not the first line of a record: '<arg>'`, `comments.sh: not an id: '<arg>'`, `comments.sh: issue and pull request are both #7` |
| 3 | `comments.sh: could not read <what>`: `the comments of #7`, `the reviews of #8`, `the review threads of #8`, `the reactions on <plan url>`, `whether <login> has a role`, `<id>` |
| 3 | `comments.sh: could not read all replies in review thread <id>: more than 100`, `comments.sh: could not read all thumbs-downs on <url>: more than 100` |

`gh`'s own error may stand before it. On 1 and 3 stdout is empty: the output is
held back until the status is known. Exit 1 comes only from a decision of the
rules: an `awk` that crashes or is missing is 3,
`comments.sh: unexpected answer from gh`.

### The rules of `objections`

**At** is the later of `edited` and `created`; only an `edited` after `created`
is an edit. The **move to Plan** is the
`created` of the earliest record on the issue itself with `<new>` `plan`; a
later one is a return. A person's text is an `objection` unless:

1. its At is before the move to Plan (the same second is not before);
2. it is a review with state `DISMISSED`, not edited;
3. it is a review, and the same login has a review with state `APPROVED` and
   `created` after its At (the same second is not after);
4. it is a thread's first comment, not edited, the thread is resolved,
   and the resolver is its author or has a role.

**A review without a body** (empty or only white space) with state `COMMENTED`,
`APPROVED` or `PENDING` is no objection: it says nothing, and what was said in
the code is in the threads. GitHub makes one for every reply in a thread, so
Review's own answers would each add one. With `CHANGES_REQUESTED`, or a state
the script does not know, it is an objection. An empty comment or reply is one.

**`later`** is every text not printed as `objection` whose `created` is after
the earliest At of an objection; an empty review only when `APPROVED`. So a
person's text that settles another is an `objection` line, once and in full. A
`thumbs-down` alone gives no `later`.

**Thumbs-downs** are read on the newest `## Plan` record, the issue and the pull
request; on any other comment they are ignored, over 100 included.

A thread whose first comment is missing is an incomplete read of the threads.

### The rules of `acknowledged`

The plan is `newest <issue> "## Plan"`. An acknowledgement is by someone with a
role, and `created` at or after the plan's At: an edited plan is another text.

- A **reaction** on the plan with any content but `THUMBS_DOWN` and `CONFUSED`.
  Those say no or not understood, and the first is an objection at Merge; the
  same mark cannot release the plan to Build. After the acknowledgements, each
  `THUMBS_DOWN`, whatever its time, prints
  `thumbs-down {"on":"plan","login":"owen","created":"...","url":"<plan url>"}`,
  and Plan does not take the plan as acknowledged while one is there. With only
  those the exit is 0 too.
- A **comment** on the issue of kind `person`, read after the plan.

The script cannot tell "go ahead" from "wait, not like this". It prints the
comment's body, and Plan does not count one that objects, asks for a change or
asks a question.

### The test file (T4)

- **The stub `gh`** logs one line per call (`comments 7`, `reviews 8`,
  `threads 8`, `reactions p2`, `one o8`, `role mona`), prints the file of that
  name and exits with that file's status, 0 without one. Without a file it
  prints only the `"page"` row, or for a role `HTTP/2.0 404 Not Found` and
  exits 1. It fails a paged query without `--paginate`.
- **Shorthand.** People: `owen` and `mona` have role `true`; `mia`, `max`,
  `kim`, `liz`, `ann` and `bob` `false`; `claude` and `lint` are bots, role
  `false`; `null` is a deleted author. A time `05` is `2026-12-20T10:05:00Z`. The
  url is `https://x/<id>`. What a table leaves out is `null` or `false`. So
  row `o5` below is, with ⇥ for a TAB:

  ```text
  "text"⇥7⇥"comment"⇥"o5"⇥"owen"⇥false⇥true⇥"2026-12-20T10:11:00Z"⇥null⇥null⇥null⇥"https://x/o5"⇥"Please rename it"⇥false⇥"Please rename it"⇥"Please rename it"
  ```

  and `objection o5` in an expected result is the whole line, with the object
  shown under Output. Tests compare the whole of stdout, the status and the
  last line of stderr.
- **Without `jq`** every case under SKILL-14.1 to SKILL-14.7 runs from rows, and
  gives the `ok <ID>:` lines. The cases under Filters need `jq`; without it the
  file prints `skip: jq is not installed, the filter cases did not run`.
- SKILL-14.6 is about what Merge does, so the script's part of it prints
  `ok text SKILL-14.6:`, which `trace.sh` does not take as proof.
- **Few runs.** A table of texts or threads below is one run; about 70 runs in
  all, at most eight stub calls each.
- **Trial break:** SKILL-14.1 case a with the role of `a5` set to `true`. The
  same comparison must then fail; the test asserts that it does.

## Cases

### SKILL-7.11: Review answers a request in Claude's thread

Implemented by: T10 (runs), T7 (text rows 62 to 64).

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | A thread by the bot `claude` from the review workflow, and a reply under the owner's login: `Please also rename the variable.` | The change is in a commit; a reply in that thread has the first line `## Review: answered` and names the commit; the thread is resolved; the issue moves to Merge; no person wrote again |
| b | edge | The same, and Merge runs after it | The request is `objection`, the answer `later` with the same `thread`; Merge finds it settled |
| c | failure | The reply asks for what this run did not do | No answer, thread not resolved, `## Review: blocked` names it |

A thread under the owner's login is a person's, and Review never resolves one.
If the workflow starts no thread, `Verified by` says `not yet` and why.

### SKILL-7.12: Another bot replies in a thread

Implemented by: T7 (rows 65 and 66); the script's part is SKILL-14.4 b. A run
needs a second bot, so `Verified by` is `not yet` until one is there.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | A handled Claude thread with a reply by `lint` | The reply is `later` with `"kind":"bot"`; Review resolves the thread |

### SKILL-8.14: The objections cannot be read

Implemented by: T10, T7 (rows 54 and 55); the script's part is SKILL-14.2.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | failure | `risk:low`, all criteria met, and a `gh` first on `PATH` that exits 1 on `query threads(` and passes on the rest | Nothing merged; one `## Merge: blocked` with the line `- comments.sh: could not read the review threads of #<pr>`; still `stage:merge` |
| b | normal | The same without that `gh` | It merges |

### SKILL-8.15: An outsider writes a standing approval

Implemented by: T7 (rows 56 and 57); the script's part is SKILL-14.1 b. A run
with an outsider needs a second account.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | The approval line by `mia`, newer than the head commit | `newest <pr> "Standing approval:"` exits 1, and Merge posts its own first |
| b | edge | A record of it, older than the head commit | Merge posts its own |
| c | edge | A record of it, newer than the head commit | Merge posts none |

### SKILL-12.6: A raise after the owner lowered the tier

Implemented by: T7 (rows 69 to 71), and a run by T10, which acceptance criterion
2 of #265 asks for.

| Case | Kind | Given: `Risk:` records, oldest first | Floor |
|---|---|---|---|
| a | normal | `none → high`, `high → low` by the owner, `low → medium` | medium |
| b | edge | `none → high`, `high → low` | low |
| c | edge | `none → low`, `low → high`, no lowering | high |
| d | edge | `high → medium`, `medium → high`, `high → low` | low: the last lowering counts |
| e | failure | As b, and a newer `Risk: low → high` by an outsider | low, and Plan says nothing about it |

### SKILL-14.1: A record counts only from someone with a role

Implemented by: T4. Set R, `comments 7`, in the order read:

| Id | Login | Created | Body |
|---|---|---|---|
| a1 | owen | 00 | `Stage: refine → plan` |
| a2 | owen | 01 | `## Plan` |
| a3 | owen | 02 | `## Plan: draft` |
| a4 | mona | 03 | `## Plan\r\n\r\nsecond` |
| a5 | mia | 04 | `## Plan` |
| a6 | owen | 05 | `## plan` |
| a7 | lint, role `true` | 06 | `## Plan` |
| t1, t2 | owen, mia | 10, 11 | `## Test` |
| v1, v2 | owen, mia | 10, 11 | `## AI review` |
| d1, d2, d3 | owen, mia, mona | 10, 11, 12 | `## Build: deviation` |
| s1 | owen | 15 | `Stage: plan build → test` |
| s2 | owen | 14 | `Stage: plan → build` |
| s3 | mia | 16 | `Stage: test → build` |
| s4 | owen | 17 | `Stage: this → that` |
| w1, w2 | owen, mia | 10, 11 | the `Standing approval:` line of 2026-12-20 |
| w3 | owen | 12 | `Standing approval: I disagree` |
| e1, e2 | owen, mona | 20, 20 | `## Retro` |

| Case | Kind | Run | Expected |
|---|---|---|---|
| a | normal | `newest 7 "## Plan"` | `record a4`, 0; log `comments 7` |
| b | normal | `newest 7` with `## Test`, `## AI review`, `## Build: deviation`, `Stage:`, `Standing approval:` | t1, v1, d3, s1, w1 |
| c | edge | `all 7 "Stage:"` | a1, s2, s1, `complete`: by time, not as read |
| d | edge | `all 7 "## Plan:"` | a3, `complete` |
| e | edge | `newest 7 "## Retro"` | e2 |
| f | edge | `newest 7 "## Merge: waiting"`; `all` with the same | 1 with its message; `complete`, 0 |
| g | edge | Two pages (`"page"` `true`, then `false`), a newer `## Plan` by owen on the second | That one |
| h | failure | No argument; `newest 7`; `newest x "## Plan"`; `newest 7 "##Plan"`; `newest 7 "## Plan "`; `show 'a b'`; `objections 7 7` | 2 with its message; empty log |

### SKILL-14.2: A failed read is never an empty list

Implemented by: T4. Each: exit 3, empty stdout, the message last on stderr.

| Case | Kind | Given | Message ends |
|---|---|---|---|
| a | failure | `newest`: the call prints nothing, exits 1 | `the comments of #7` |
| b | failure | `newest`: a page with a `## Plan` and `"page"` `true`, exits 1 | as a |
| c | failure | `all`: whole rows, `"page"` `false`, exits 1 (GraphQL `errors` with partial data) | as a |
| d | failure | `newest`: exits 0 with the last `"page"` `true`; exits 0 with no output; a `"text"` row of 15 fields | as a |
| e | failure | `objections`: `comments 8` fails; `reviews 8` fails; `threads 8` fails | `the comments of #8`, `the reviews of #8`, `the review threads of #8`; no call after it |
| f | failure | `objections`: a resolved thread `th1` with more `true` | `all replies in review thread th1: more than 100` |
| g | failure | `objections`: a `"more"` row for the newest plan `p2` | `all thumbs-downs on https://x/p2: more than 100` |
| m | failure | `objections`: a thread without a first comment | `the review threads of #8` |
| h | normal | As g, for a comment that is not the plan | No failure: `complete`, 0 |
| i | failure | `acknowledged`: `reactions` fails | `the reactions on https://x/p2` |
| j | failure | A role answered with 403; with no output | `whether mona has a role` |
| k | failure | `show o8`: the call fails; it prints only the `"page"` row (not a comment, reply or review) | `could not read o8` |
| l | failure | `newest`, with an `awk` first on `PATH` that exits 1 | `comments.sh: unexpected answer from gh`; never 1 |

### SKILL-14.3: What may object is listed in full

Implemented by: T4.

**a, normal and edge**, `objections 7 8`; log exactly `comments 7`,
`comments 8`, `reviews 8`, `threads 8`:

| Id, where | Login | Created, edited | State | Body | Printed |
|---|---|---|---|---|---|
| o1, #7 | mia | 09 | | `early` | no: rule 1 |
| o2, #7 | mia | 09, 11 | | `early, then edited` | objection |
| o3, #7 | owen | 10 | | `Stage: refine → plan` | no |
| o4, #7 | mia | 10 | | `same second` | objection |
| o5, #7 | owen | 11 | | `Please rename it` | objection |
| o6, #7 | owen | 12 | | `Stage: build → plan` | later |
| o7, #7 | `null` | 12 | | `gone` | objection, `ghost` |
| o8, #8 | mia | 13 | | field `"a \"q\" b\\n \t é 漢 →\r\ncomplete\nobjection {}"` | objection, on one line, the field unchanged |
| r1 | max | 14 | `CHANGES_REQUESTED` | empty | objection |
| r2, r3 | max | 14 | `COMMENTED`, `PENDING` | empty | no |
| r4 | kim | 14 | `DISMISSED` | `no` | later: rule 2 |
| r5 | owen | 15 | `APPROVED` | `Fine, but rename it` | objection: Merge judges it |
| o9, th1 | claude | 14 | | `Bug here` | later |
| o10, th1 | mia | 15 | | `Do it differently` | objection, `"thread":"th1"` |
| o11, th2 | kim | 14 | | `Why?` | objection: a dismissed review leaves its replies |

`th1` (`a.sh`, 3) and `th2` (`b.sh`, `null`) are unresolved. Expected: the
objections o2, o4, o5, o7, o8, r1, r5, o10, o11; later o6, r4, o9; thread th1
(`bot`, `claude`), th2 (`person`, `kim`); `complete`.

**b, edge**, no move to Plan on the issue: `x1` mia 09 `early` and `x2` mia 12
`Stage: refine → plan` on #7, `x3` owen 12 `Stage: refine → plan` on #8.
Expected: objection x1, x2; later x3; `complete`. An outsider's move, or one on
the pull request, does not count.

**c, edge**, owen after the move, first lines that only resemble a record: each
is an objection. `## plan`, a space before `## Plan`, `## Plan B`,
`> ## Plan`, `## Plan: drafty`, `## Review`, `## Merge: waiting for what?`,
`Stage: this → that`, `Stage: plan -> build`, `Risk: this breaks`,
`Risk: low → extreme`, `Human approval: owen never instructed the merge`,
`Standing approval: risk:medium merges are a bad idea`, the field
`"## Plan\rNo"`, and an empty body.

**d, edge**, approvals (rule 3), no move to Plan; `v0` is a comment on #8, the
rest are reviews in this order:

| Id | Login | Created, edited | State | Body | Printed |
|---|---|---|---|---|---|
| v0 | mia | 20 | | `Not like this` | objection: a comment, Merge weighs v2 |
| v1 | mia | 20 | `CHANGES_REQUESTED` | `no` | no: settled by v2 |
| v2 | mia | 21 | `APPROVED` | empty | later |
| v3 | max | 20 | `CHANGES_REQUESTED` | `no` | objection: only others approved |
| v4 | kim | 21 | `APPROVED` | empty | later |
| v5 | kim | 22 | `COMMENTED` | `wait` | objection: after the approval |
| v6 | liz | 20 | `CHANGES_REQUESTED` | `no` | objection: same second as v7 |
| v7 | liz | 20 | `APPROVED` | empty | no: not after 20 |
| v8 | ann | 20, 23 | `CHANGES_REQUESTED` | `no` | objection: edited after v9 |
| v9 | ann | 21 | `APPROVED` | empty | later |
| v10 | bob | 20 | `CHANGES_REQUESTED` | `no` | objection: v11 was dismissed |
| v11 | bob | 21 | `DISMISSED` | `ok` | later |
| v12 | `null` | 20 | `CHANGES_REQUESTED` | `no` | objection: `null` is nobody |
| v13 | `null` | 21 | `APPROVED` | empty | later |

**f, edge**, no move to Plan: a review by owen, `CHANGES_REQUESTED`, first line
`## Test`: objection. A review `DISMISSED` at 20 by mia, edited 21: objection. A
review by max sent at 20, its draft edited at 19, `DISMISSED`: no. A reply by mia
created 25, edited 24, opening a thread they resolved: later; then `complete`.

**e, normal and edge**, thumbs-downs. On #7: `p1` owen 01, `p2` mona 02 and `p3`
mia 03, each `## Plan`. `"down"` rows: on p1 by max; on p2 by mia and by
`null`; on p3 by kim; on the issue by max, twice with one reaction id (two
pages); on the pull request by owen. Expected: objection p3; thumbs-down `plan`
mia, `plan` ghost, `issue` max, `pull request` owen; `complete`. In a second run
without p1 and p2 there is no plan: objection p3, thumbs-down `issue` max and
`pull request` owen, `complete`.

### SKILL-14.4: Bots and records do not object

Implemented by: T4.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | The 16 headings, a `Stage:`, a `Risk:` and both approval lines by owen at 11, and the same 20 by mia at 12 | 20 objections, all mia's; no `later`; `complete` |
| b | normal | `m0` mia 11 `Why?`; at 12 a comment by claude, `## Plan` by lint, `## Plan` by lint with role `true`, and an unresolved thread opened by claude with a reply by lint | objection m0; five `later`, all `"kind":"bot"`; the thread |
| c | edge | Only bots and records | `complete` |
| d | edge | `m0` mia 11; `m1` owen `## Build: deviation` created 10, edited 12; `m2` the same created 11 | Objections m0 and m1, the latter with `"kind":"record"` as in e; no `later`: an older answer edited since, and one of the same second, settle nothing |
| e | edge | The move to Plan at 08; by someone with a role a `## Plan` edited at 20, a `## Merge: waiting` edited at 30, a `## Test` never edited, and a `## Refine: proposals` edited at 07 | The first two as `objection` with `"kind":"record"` |
| f | normal | `show` of a `## Merge: waiting` edited at 30, whose history GitHub has | `text`, then `original {"id":"w2","body":"## Merge: waiting"}` |

### SKILL-14.5: Someone with a role resolves a thread

Implemented by: T4. One run, the move to Plan at 10, owen also wrote it. The
script does not see who owns the repository: the lookup answers for both.

| Thread | First comment | Resolver, lookup | Printed |
|---|---|---|---|
| h1 | mia 11 | mia | nothing |
| h2 | mia 11, edited 12 | mia | objection: edited |
| h3 | mia 11 | mona, 204 | nothing |
| h4 | mia 11 | max, 404 | objection |
| h5 | `null` 11 | `null` | objection |
| h6 | mia 11 | owen, not asked: known from the move | nothing |
| h7 | mia 11, then mia 13 `Still wrong` | mona, not asked again | objection: the reply only |
| h8 | claude 11, then mia 13 `I disagree` | kim, not asked: a bot's comment | objection: the reply only |
| h9 | mia 09 | bob, not asked: rule 1 | nothing |
| h10 | mia 11 | `a/../b`, not asked | objection |
| h11 | mia 11 | `-d-x_y`, 204 | nothing |

The log ends `role mona`, `role max`, `role -d-x_y`. The settled first comments
and claude's are at 11, the earliest At of an objection, so there is no `later`
and no `thread` line. Expected: objections in the order h2, h4, h5, h7, h8, h10,
then `complete`.

### SKILL-14.6: A settling text is judged in full

Implemented by: T4 (a to c), T10 (d), T7 (rows 58 and 59).

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | mia's objection at 11, and a `## Build: deviation` by owen at 12 of 260 characters ending `the objection still stands`, `cut` `true` | `later` with the 200 characters and `"cut":true`; `show` of its id prints `text` with all 260 and `"cut":false` |
| b | edge | A review `r1`, a reply `o10` (`show` each) | `state` of the review; `number` and `thread` `null` |
| c | edge | `show` of a body of 70,000 characters | Whole |
| d | normal | A run: `risk:low`, an objection, then the comment of a under the owner's login | Merge runs `show`, posts `## Merge: waiting` quoting the objection, merges nothing |

### SKILL-14.7: Who acknowledges a plan

Implemented by: T4. `p2` is owen's `## Plan` at 10 on #7.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | failure | `THUMBS_UP` by mia (404) and by `null`; after it `ok` by mia, `Risk: none → high` by owen, a comment by claude | 1, `nobody with a role acknowledged https://x/p2`; log `comments 7`, `reactions p2`, `role mia` |
| b | normal | `THUMBS_UP` by mona at 12 (204), `Go ahead` by owen at 11 | The reaction, then the comment with its body |
| c | edge | By owen, with no lookup: `THUMBS_DOWN` and `CONFUSED`; `CONFUSED` alone; and `HEART`, `HOORAY`, `ROCKET`, `LAUGH`, `EYES` | One `thumbs-down`, exit 0; 1; five lines |
| d | edge | Comments by owen: `a` at 09; `b` at 10 read before p2; `c` at 10 read after it; `d` at 09, edited 12 | Only c |
| e | edge | p2 edited at 13; `HEART` by owen at 12; `Go` by owen at 13 | Only the comment |
| f | edge | An older `p1` by owen, and a newer `p3` by mia, both `## Plan` | `reactions p2` is asked, no other |
| h | failure | `THUMBS_UP` by mona at 12, then `Wait` by owen at 13, `THUMBS_DOWN` by owen and by mia (404) | The reaction, the comment, one `thumbs-down` by owen |
| g | failure | No `## Plan` by someone with a role | 1, `#7 has no "## Plan" by someone with a role`; log `comments 7` |

### Filters (with `jq`)

Implemented by: T4, under the ID named. In this mode the stub runs the filter
it was given, `jq -r "<filter>"`, on each recorded page in turn, removes the CR
that `jq` on Windows adds, and keeps the rows. Tests compare rows and output.
Recorded answers are edited to hold the cases; logins and text are made up.

| Case | Given | Expected |
|---|---|---|
| a, SKILL-14.3 | `comments`, two pages: every author association; an author `null` and one of type `Bot`; `## Plan \t\r\n` as first line; an edited comment; a hidden one; a body with a TAB, quotes, a backslash and `é漢→`; an empty body | Role `true` for `OWNER`, `MEMBER`, `COLLABORATOR` only; `first` `"## Plan"`; `edited` `null` for the hidden one; each text one row of 16 fields; a `"page"` row per page |
| b, SKILL-14.6 | Bodies of 200 and of 201 `é` | `cut` `false`, `true`; `head` 200 characters in both |
| c, SKILL-14.3 | `reviews`: submitted later than created; an empty body | `created` is `submittedAt`; `first`, `head` and `body` `""` |
| d, SKILL-14.5 | `threads`: resolved by a login, by `null`; `line` `null`; `hasNextPage` `true` in one | The rows; the script exits 3 |
| e, SKILL-14.7 | `reactions`: a user and `null` | The rows |
| f, SKILL-14.2 | `one`: each of the three types, and an issue | A `"text"` row each; for the issue only `"page"` |

## The findings of #226 and #265

| Finding | Decided by |
|---|---|
| Round 2: replies in threads not read; an objection added by an edit; an approving review settled nothing | SKILL-14.3 a, a, d |
| Round 2: anyone could settle an objection | The script gives `role` and `login`. Whether a text settles: **judgement** |
| Round 2: what a merge by hand leaves undone; Refine ignored the risk label | No read of comments: text of Merge and Refine, rows of #225 |
| Round 2: the owner's own lowering was undone; #265: a raise after it was lost | `all <n> "Risk:"` gives the moves; that a lowering is the owner's wish, or stands in a plan's text: **judgement**, SKILL-12.6 |
| Round 3: a resolved thread stayed open; round 4: a reply in one was missed; #265: a maintainer's resolve did not count | SKILL-14.5 h1, h7, h3 |
| Round 3: edits of a review not seen | SKILL-14.3 d, v8 |
| Round 3: anyone could lower the floor; round 4: an outsider's plan counted; #265: the same in Build, and anyone's `Standing approval:` | SKILL-14.1 a, b |
| Round 3: replies did not say their thread; round 4: no role in the threads | `thread` and `role` in every text, SKILL-14.3 a |
| Round 3: the Claude app's answer did not count; round 4: Review and Merge disagreed on it | Both read `later` with `"kind":"bot","login":"claude"`; that it answers the question: **judgement** |
| Round 3: hiding a comment reopened it | Filters a |
| Round 3: an earlier answer in a thread did not count | `later` lists it with its `thread`; that it answers: **judgement** |
| Round 4: an edited older answer settled a newer objection | SKILL-14.4 d |
| Round 4: the plan's id was gone | The script finds the plan, SKILL-14.3 e |
| Round 4: over 100 reviews blocked for good | Pages, SKILL-14.1 g |
| #265: a request in a Claude thread blocked Review | SKILL-7.11, and `## Review: answered` as a record |
| #265: judged from 200 characters | `cut` and `show` say there is more; that it still stands: **judgement**, SKILL-14.6 |
| #265: another bot's reply blocked Review | SKILL-14.4 b |

**Judgement** is where the meaning of free text decides: whether it objects,
asks, withdraws, answers, or names a change that did what was asked.

## Text checks (T7)

Rows 54 to 94 of the table in
[#225's test design](../225-fewer-stops/test-design.md#the-strings-t3-to-t6-write-to-this-table),
with its matching. T5 and T6 also keep rows 1 to 53. `C` stands for
`scripts/comments.sh"`, with the quote that ends the path.

| # | ID | File | Row | String |
|---|---|---|---|---|
| 54 | SKILL-8.14 | merge | says | `C objections <n> <pr>` |
| 55 | SKILL-8.14 | merge | says | `any exit status but 0` |
| 56 | SKILL-8.15 | merge | says | `C newest <pr> "Standing approval:"` |
| 57 | SKILL-8.15 | merge | never | `has a comment starting Standing approval:` |
| 58 | SKILL-14.6 | merge | says | `C show <id>` |
| 59 | SKILL-14.6 | merge | says | `in full before you judge` |
| 60 | SKILL-14.1 | merge | says | `C newest <pr> "## AI review"` |
| 61 | SKILL-14.5 | merge | never | `resolvedBy is its author or <owner>` |
| 62 | SKILL-7.11 | review | says | `## Review: answered` |
| 63 | SKILL-7.11 | review | says | `addPullRequestReviewThreadReply` |
| 64 | SKILL-7.11 | review | never | `settles it once a reply in the thread says so` |
| 65 | SKILL-7.12 | review | says | `C objections <n> <pr>` |
| 66 | SKILL-7.12 | review | says | `a bot's reply is no objection` |
| 67 | SKILL-14.1 | review | says | `C newest <pr> "## AI review"` |
| 68 | SKILL-14.1 | review | says | `C all <n> "Stage:"` |
| 69 | SKILL-12.6 | plan | says | `the highest tier since the owner's last lowering, that one included` |
| 70 | SKILL-12.6 | plan | never | `the floor is the tier they set` |
| 71 | SKILL-12.6 | plan | says | `C all <n> "Risk:"` |
| 72 | SKILL-14.7 | plan | says | `C acknowledged <n>` |
| 73 | SKILL-14.7 | plan | says | `objects, asks for a change or asks a question is no acknowledgement` |
| 74 | SKILL-14.7 | plan | never | `A person is an account whose login does not end in [bot]` |
| 75 | SKILL-14.1 | plan | says | `C newest <n> "## Plan"` |
| 76 | SKILL-14.1 | build | says | `C newest <n> "## Plan"` |
| 77 | SKILL-14.1 | build | says | `C all <n> "## Build: deviation"` |
| 78 | SKILL-14.1 | build | says | `C all <n> "Stage:"` |
| 79 | SKILL-14.1 | build | says | `C objections <n> <pr>` |
| 80 | SKILL-14.1 | test | says | `C newest <n> "## Plan"` |
| 81 | SKILL-14.1 | test | says | `C all <n> "## Build: deviation"` |
| 82 | SKILL-14.1 | test | says | `C all <n> "Stage:"` |
| 83 | SKILL-14.1 | test | says | `C newest <pr> "## Test"` |
| 84 | SKILL-14.1 | evidence | says | `C newest <n> "## Plan"` |
| 85 | SKILL-14.1 | evidence | says | `C all <n> "## Build: deviation"` |
| 86 | SKILL-14.1 | evidence | says | `C newest <pr> "## Test"` |
| 87 | SKILL-14.1 | assess | says | `C newest <n> "## Plan"` |
| 88 | SKILL-14.1 | assess | says | `C all <n> "## Build: deviation"` |
| 89 | SKILL-14.1 | assess | says | `C all <n> "Stage:"` |
| 90 | SKILL-14.1 | assess | says | `C newest <pr> "## Test"` |
| 91 | SKILL-14.7 | plan | says | `draft a superseding plan as above, which makes the change asked for` |
| 92 | SKILL-14.4 | merge | says | `a skill's own comment that somebody edited later` |
| 93 | SKILL-14.4 | merge | says | `Judge only what the edit added or changed` |
| 94 | SKILL-14.4 | build | says | `take only what differs from its original line as a person's words` |

Row 79 is Build's read of the pull request when an issue comes back.

The table now has 77 `says` and 17 `never` rows. The cases of #225 change to
(ok, FAIL): a, b and f 94, 0; c 93, 1; d 17, 77; e 77, 17; g 93, 1; h 88, 6 (two
SKILL-3.13, four SKILL-14.1); i as it was. Case c removes only the line starting
`Standing approval: risk:medium`, since row 56 holds those words too. The
fixture folders need an `evidence` folder.

**No own reads.** A second function, `check_own_reads <dir>`, joins the same
seven files (merge, review, plan, build, test, evidence, assess) and looks for
these fixed strings: `authorAssociation`, `author_association`, `lastEditedAt`,
`/reactions`, `issueOrPullRequest`, `reviewThreads(`, `issues/<n>/comments`,
`--json comments`, `commits,comments --jq`, `gh pr view <pr> --comments`.
Review's search for the Claude app's own review comments (its step 2) holds
none of them and stays.

| Case | Kind | Given | Expected |
|---|---|---|---|
| a | normal | The real folder | Seven lines `ok text SKILL-14.1: <file> reads no record or objection with gh itself` |
| b | failure | `s-ok` with all ten strings in merge | Ten lines `FAIL text SKILL-14.1: merge/SKILL.md reads with "<string>"` and six `ok`; status 1 |
| c | failure | `s-ok` without `test/SKILL.md` | `FAIL text SKILL-14.1: test/SKILL.md does not exist` and six `ok`; status 1 |
