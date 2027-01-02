# Scripts

Part of the [Gimli documentation](../README.md#documentation).

Small, deterministic helpers for running the lifecycle in `docs/lifecycle.md`.
They use the `gh` CLI and POSIX shell only, so they run from Claude Code's
Bash tool on Windows (Git Bash) and Linux. Nothing is tested on macOS.

## Portability traps

What works on one machine and fails on another. Each of these made a script or
test of Gimli fail; add one only when it has. They hold for any POSIX shell
script.

| Trap | Seen on | Instead |
|---|---|---|
| `mkdir` as a lock: it can succeed for two processes that make the same folder at the same moment | Ubuntu 26.04, whose `mkdir` is from uutils | Let the shell create a file that must not exist yet: `(set -C; : > "$lock") 2> /dev/null`, as `claim` in `setup_test.sh` does |
| A `case` pattern without a leading `(` inside `$( )`: a syntax error | macOS, whose `sh` is bash 3.2 | Write `(pattern)` |
| Comparing the output of `wc` or `od` as text: the numbers have other spaces around them | macOS | Compare as a number (`-eq`), or remove the spaces with `tr -d ' '` |
| `\t` or `\r` in a `sed` bracket, such as `[ \t]`: it means the letter | macOS | `[[:space:]]`, or a variable that holds the character |

## stage.sh

Move an issue between lifecycle stages. Keeps exactly one `stage:*` label on
a work item, none on a parent issue, and posts a comment for every transition.

```sh
scripts/stage.sh 5                       # print current stage, or "none"
scripts/stage.sh 5 plan                  # refine → plan, comment "Stage: refine → plan"
scripts/stage.sh 5 build "Plan posted."  # same, with a note under the first line
scripts/stage.sh 5 close "Merged in #6." # comment, remove stage label, close
scripts/stage.sh 46 parent "Roadmap."    # comment, remove stage label, keep open
scripts/stage.sh --skip 5 review "Why."  # skip stages on purpose, and record which
```

Valid stages: `refine plan build test evidence assess review merge`, plus
`close` and `parent`. Anything else exits with status 2 and changes nothing.
`parent` marks a [parent issue](../docs/lifecycle.md#parent-issues): it posts
`Stage: <old> → parent` and removes the stage label without closing or
reopening; on an issue without a stage label it prints `no stage label` and
changes nothing. Returning to an
earlier stage is allowed; put the reason in the note. Words after the stage are
joined into the note, so quoting is optional.

Behaviour worth knowing:

- The comment is posted before the label changes, so a failure part way leaves
  a documented but unmoved issue rather than a moved but undocumented one.
- Moving to the stage the issue is already in prints `already at <stage>` and
  changes nothing.
- A forward move past the next stage is refused with exit 1 and one line on
  stderr that names the skipped stages, before anything changes (STAGE-11).
  `--skip`, as the first argument, makes the move and adds
  `Skipped: <stages>.` to the comment. A move back, `close`, `parent` and an
  issue without a stage skip nothing. With several stage labels, the furthest
  one counts.
- `close` on an issue GitHub already closed still posts the comment and removes
  the label. Moving a closed issue to a stage reopens it.
- A `stage:*` label that is not one of the eight stages aborts the script; fix
  the label by hand first.
- A note containing the at-sign followed by `claude`, in any case, is refused
  with exit 2 and a message before any `gh` call, because a comment with that
  text starts the `claude.yml` workflow; reword the note (STAGE-10).

## risk.sh

Set the risk tier on an issue or a pull request; both take the same number
argument. Keeps exactly one `risk:*` label and posts a comment for every
change. Same argument handling as `stage.sh`.

```sh
scripts/risk.sh 5                         # print current tier, or "none"
scripts/risk.sh 5 medium                  # none → medium, comment "Risk: none → medium"
scripts/risk.sh 5 high "Touches auth."    # same, with a note under the first line
```

Valid tiers: `low medium high critical`, from `docs/risk-assessment.md`.
Anything else exits with status 2 and changes nothing. Words after the tier
are joined into the note, so quoting is optional.

Behaviour worth knowing:

- The comment is posted before the label changes, for the same reason as in
  `stage.sh`.
- Setting the tier the issue already has prints `already risk:<tier>` and
  changes nothing.
- Every other `risk:*` label is removed, so an issue that somehow carries two
  risk labels ends with exactly one. The target label is never passed to
  `--remove-label`: `gh` applies removals last, and removing and adding the
  same label would leave the issue with none.
- A `risk:*` label that is not one of the four tiers aborts the script before
  anything is posted; fix the label by hand first.
- Closed issues are not reopened; a tier can be recorded on a closed issue.
- A note containing the at-sign followed by `claude`, in any case, is refused
  with exit 2 and a message before any `gh` call, as in `stage.sh`.

## guard.sh

Decide whether a non-interactive skill run may post a comment under a
heading, so that a run repeated by a schedule or a retry against an untouched
issue does not post the same comment again. This is the duplicate guard in
`skills/_shared/preamble.md`, section 4.

```sh
scripts/guard.sh 5 "## Plan: draft"   # exit 0 post, 1 skip; prints one reason line
```

The rule looks only at the most recent comment on the issue:

1. No comments: post.
2. Its first line, with trailing whitespace and carriage return removed, is
   not exactly the heading: post.
3. It is headed by the heading but its author is not an owner, member or
   collaborator of the repository, so no skill wrote it: post.
4. It is headed by the heading but was edited after it was posted
   (`includesCreatedEdit`), meaning someone answered in place: post.
5. The issue body last changed (`lastEditedAt`, or `createdAt` if the body was
   never edited) after that comment was posted: post.
6. Otherwise: skip. Equal timestamps count as not after, so the guard errs
   towards not posting a duplicate.

Timestamps are compared as ISO 8601 UTC strings inside `gh`'s `--jq`, so no
platform `date` parsing is involved.

| Exit | Meaning | stdout |
|---|---|---|
| 0 | Post | `post: <reason>` |
| 1 | Do not post | `skip: <comment url> posted <time>; body last changed <time>, not after it` |
| 2 | Usage error: not exactly two arguments, a non-numeric issue, or an empty heading. `gh` is not called. | usage or error on stderr |
| 3 | `gh` failed, for example the issue does not exist, or `lib.sh` is not next to the script | error on stderr |

A failure exits 3, never 0 or 1, so a caller cannot mistake it for a decision.
The number may be an issue or a pull request. The heading is trimmed of
trailing whitespace like the comment's first line, and must be one line.

## gap-record.sh

Decide whether Build must write a record of a rewritten rule before it pushes.
The rule is [SKILL-16](../docs/specs/stage-skills/spec.md#requirement-skill-16-a-rewritten-rule-is-tried-before-review).
The script looks for lines. It does not judge them
([Gimli's ADR 0014](../docs/adr/0014-scripts-decide-skills-judge.md)).

```sh
scripts/gap-record.sh 7 <path>   # exit 0 nothing missing, 1 named lines missing
scripts/gap-record.sh 7          # no deviation file yet
```

The record is needed when Review returned the issue to Build with a gap in an
earlier fix. A return is a `Stage: review → build` record, and a move to Test
is a `Stage: build → test` one. `stage.sh` names every stage label there was
before the arrow, so a move also counts when `review`, or `build`, is one of
several there, as in `Stage: review merge → build`. Only returns after the
newest move to Test count. Review marks a gap with
`(gap in the fix <sha>)` on a line of its return. A line has the mark when it
holds, in this order and whatever stands between, the word `gap` or `gaps`, the
word `fix` or `fixes` and a commit, in any case. A word ends at any character that is no
letter or digit, so `prefix` and `fixture` are not the word `fix`. A commit is
a word of 7 to 40 hexadecimal characters. A line does not count when it starts
with `Dismissed in Review:`, `Accepted in Review:`, `Open in Review:` or
`Fixed in Review:`. Any other line with the mark counts.

The script reads the deviation file, if one is given, and every
`## Build: deviation` comment posted after that return. Each of the two lines
may be in either place. Each rule that was written anew has its own two lines,
but the script cannot know how many rules the marks are about, so one pair is
enough for it.

No rule is rewritten for a finding that a person dropped, or for a line that
only looks like the mark. A `No rule rewritten:` line, in the same places, says
so for each. The script counts the marked lines of all returns since the newest
move to Test, each line once for each return, and the different lines of this
kind; the same text in the file and in a comment is one. With as many or more
of these lines as marked lines, neither of the two lines is needed. With fewer,
both are.

- **Rule line:** starts with `Safe rule without exceptions:` or
  `Rule with exceptions:`, then text with a letter or digit in it. Text that
  starts with `<why it is safe>` or `<each exception and where it occurs>` does
  not count, so the words of the skill as they stand do not.
- **Cases line:** starts with `Cases tried:`, then a whole number above 0
  and the end of the line or a character that is no letter or digit.
- **No rule line:** starts with `No rule rewritten:`, then text with a letter
  or digit in it that does not start with `<finding>`.

Before a line is compared, the script removes `*` and backquotes, leading
white space and one list marker. The start of a line is case-sensitive.

| Exit | Meaning | stdout |
|---|---|---|
| 0 | No record is needed, or each marked line has a line that says why no rule was rewritten, or both lines are there | `not needed: no return from Review with a gap since the last move to Test`, `found: why no rule was rewritten`, or `found: the record of the rewritten rule` |
| 1 | A line is missing | one `missing:` line for each missing line, the rule line first |
| 2 | Usage error: not one or two arguments, or a non-numeric issue. `gh` is not called. | usage or error on stderr |
| 3 | A read failed, or `lib.sh` is not next to the script. A failed read is never 0 or 1. | error on stderr, naming what could not be read |

## conflicts.sh

Say whether the branch of this worktree conflicts with its base branch. What a
stage does with the answer is in
[`skills/_shared/preamble.md`](../skills/_shared/preamble.md), section 9.

```sh
scripts/conflicts.sh main   # a branch name on origin, without "origin/"
```

Run it in the change's worktree. It fetches `origin/<base>` and merges it with
`HEAD` in memory with `git merge-tree`, so it changes no file, index entry or
ref but `origin/<base>`. It calls no `gh`.

With a conflict it prints one line:
`the pull request conflicts with <base> in <file>, <file>.` It names at most 20
files and then how many more; for a conflict of folders, which has no file, it
gives git's own description. For each ADR the
branch adds whose number the base has with another file name, the same line goes
on with `ADR number <nnnn> is taken on <base> by <path>.` A taken number
without a conflict is not reported. So that the line can go into a
double-quoted shell argument, the characters such an argument reads, the
at-sign and control characters are printed as `?` in names. Merge drivers of a
`.gitattributes` file are not used, as GitHub uses none (git 2.41 or later).

| Exit | Meaning |
|---|---|
| 0 | No conflict; nothing printed |
| 1 | A conflict; the line is on standard output |
| 2 | Usage error: not exactly one argument, or one that is empty or starts with `-` |
| 3 | git failed, for example the fetch, or git has no `merge-tree --write-tree` (2.38 or later), or `lib.sh` is not next to the script; the reason is on standard error |

## outdated.sh

Say that this session's Gimli plugin is behind Gimli's `main`, or is another
release than the project names. The shared preamble runs it at the start of every
skill; the notice stops nothing.

```sh
scripts/outdated.sh   # one notice, or nothing; always exits 0
```

It prints the notice when the plugin's folder is a git checkout on a branch,
and `origin/main` has a change under `skills/`, `agents/`, `scripts/` or
`docs/` that the branch lacks. The notice names both commits and the command
to update. `docs/changes/`, `docs/evidence/` and `docs/specs/` do not count:
they are records and requirements, and nearly every merge changes them.

It fetches `origin/main` and changes no checkout. Without a network it compares
with the last `origin/main` fetched.

An installed release is no git checkout, or one at a tag. For that it compares
the `version` in the plugin's `.claude-plugin/plugin.json` with the release the
project names: the `ref` of the `gimli` marketplace in `.claude/settings.json` on the
default branch of the project's `origin`, fetched first and kept in the ref
`refs/gimli/origin-head` for a run without a network. A checkout can be behind that,
so its own copy counts only when `origin`'s cannot be read. A shallow clone is not
fetched into. A fetch gets 10 seconds, asks nothing and opens no login window.

When the two differ, older or newer, the notice names both and the commands of
[installing](../docs/installing.md#pin-update-and-see-what-changed) that bring the
clone to the project's release. On a branch that moves the project to another release
the notice comes too, until that branch is merged, and says so. It prints nothing when
the ref is no release tag (`v<x>.<y>.<z>`), or when the loaded version cannot be read. A release from
before this check gives no such notice.

## comments.sh

Read the comments, reviews, review threads and reactions that decide what a
stage may do, and say who wrote each. The stage skills read them with this
script and judge what it prints
([SKILL-14](../docs/specs/stage-skills/spec.md#requirement-skill-14-whose-words-count),
[Gimli's ADR 0014](../docs/adr/0014-scripts-decide-skills-judge.md)). It never writes
to GitHub.

```sh
scripts/comments.sh newest 5 "## Plan"    # the newest record with that first line
scripts/comments.sh all 5 "Stage:"        # every such record, oldest first
scripts/comments.sh acknowledged 5        # who acknowledged the newest plan
scripts/comments.sh objections 5 6        # issue 5, pull request 6
scripts/comments.sh show <id>             # one comment, reply or review in full
```

`newest` and `all` take an issue or a pull request and read its comments. A
first line ending in `:` matches every first line that starts with it
(`Stage:`, `Standing approval:`, `## Plan:`); any other matches only the whole
first line, so `## Plan` is not `## Plan: draft`. `<id>` is the `id` the
script prints.

**Who counts.** An author has a **role** when GitHub calls them `OWNER`,
`MEMBER` or `COLLABORATOR`. For someone who reacted or resolved a thread
GitHub gives only a login, so the script asks whether it is a collaborator.
Each text is then of one kind, the first that fits:

| Kind | Rule |
|---|---|
| `bot` | GitHub marks the author as a bot. A bot's text is never a record and never objects. |
| `record` | The author has a role, the first line is one the skills and scripts write, and it is no review: the skills write none. |
| `person` | Everything else, also an outsider's `## Plan`. |

The first lines of a record are listed in `comments.sh`: the headings in
`HEADINGS`, and the `Stage:`, `Risk:`, `Human approval:` and
`Standing approval:` lines in `is_record()`. A skill or script that writes a
new first line adds it there; until then its comment is read as a person's.
The whole line must match, with its case; only trailing whitespace is ignored.

**What it prints.** One line per item: a word and a JSON object, except
`complete`.

| Line | From | Means |
|---|---|---|
| `record` | `newest`, `all` | A record. `all` ends with `complete`, also when it found none. |
| `acknowledged` | `acknowledged` | One acknowledgement: who, when, by a reaction or a comment, and the comment's text. |
| `objection` | `objections` | A person's comment, reply or review that no rule settles, in full; also a record edited after it was posted, with `"kind":"record"`, since it may now hold a person's words: the skill judges it as [an edited record](../skills/_shared/preamble.md#10-an-edited-record). |
| `thumbs-down` | `objections`, `acknowledged` | A person's thumbs-down on the newest plan, the issue or the pull request; from `acknowledged`, one on the plan by someone with a role. |
| `later` | `objections` | A text newer than the oldest `objection`, which may settle one: its first 200 characters, with `"cut":true` when there is more. |
| `thread` | `objections` | An unresolved review thread: its ID, path, line and who started it. |
| `text` | `show` | The comment, reply or review, in full. |
| `original` | `show` | After `text`, when it was edited and GitHub still has the history: its text as first posted. In a record it only helps to tell whose words `text` holds; it is not judged itself. |
| `complete` | `all`, `objections` | Always last. |

A `later` line with `cut` true is not the whole text: read it with `show`
before judging it.

**Acknowledgements.** `acknowledged` looks at the newest `## Plan` record on
the issue. By someone with a role, at or after the plan was posted or last
edited, it prints each reaction on it other than thumbs-down and confused, and
each comment of kind `person` on the issue. It cannot tell "go ahead" from
"wait": [`/gimli:plan`](../skills/plan/SKILL.md) does not count a comment that
objects, asks for a change or asks a question. After them it prints each
thumbs-down by someone with a role; the plan is not acknowledged while one
stands. With only thumbs-downs it prints those. Exit 1 means that there is
neither.

**What the script settles by itself.** A person's text, or an edited record, is
an `objection` unless one of these holds. Whether any other text objects or is settled is for
the skill to judge, and in doubt it is open.

- It was last edited, or posted if never edited, before the issue's move to
  Plan: the first `Stage:` record on the issue that moves to `plan`.
- It is a dismissed review, not edited since it was posted.
- It is a review, and the same login approved after it was last edited.
- It is a review without text that asks for no change (commented, approved or
  pending), such as GitHub makes for every reply in a thread.
- It opened a review thread, was not edited since, and its author or someone with
  a role resolved the thread. Later replies in the thread are judged on their
  own.

One case it cannot see: when the opening comment of a resolved thread is
deleted, GitHub returns the next reply as the opening comment, without a trace
of the deletion, so that reply counts as settled.

**A failed read never looks like an empty list.** Every page is read before
anything is printed. A failed call, an incomplete page, more than 100 replies
in one thread, or more than 100 thumbs-downs on the newest plan, the issue or
the pull request is exit 3, which names what could not be read. A caller
takes a result only from exit status 0.

| Exit | Meaning |
|---|---|
| 0 | Done |
| 1 | `newest` or `acknowledged` found nothing, for the latter no thumbs-down either; nothing on standard output |
| 2 | Usage error, among them a first line that no record can have; `gh` is not called |
| 3 | A read failed or was incomplete, or `lib.sh` is not next to the script; nothing on standard output |

## ci.sh

Say whether CI ran since a pull request was marked ready, re-run a CI job that
never started, and say whether it never ran after that either. Test and Review
use it, and Merge through [`merge-check.sh`](#merge-checksh)
([SKILL-3.13](../docs/specs/stage-skills/spec.md#scenario-skill-313-a-ci-job-that-never-started),
[SKILL-3.18](../docs/specs/stage-skills/spec.md#scenario-skill-318-a-ci-job-that-never-ran-also-after-its-re-run),
[SKILL-7.15](../docs/specs/stage-skills/spec.md#scenario-skill-715-review-waits-for-the-run-that-marking-ready-starts),
[SKILL-8.17](../docs/specs/stage-skills/spec.md#scenario-skill-817-no-ci-run-since-the-pull-request-became-ready)).

```sh
scripts/ci.sh since-ready 6   # did CI start on the head commit since PR 6 was marked ready?
scripts/ci.sh rerun 6         # re-run the cancelled jobs that never started
scripts/ci.sh never-ran 6     # did every cancelled check never run, also after its re-run?
```

**`since-ready`** only reads, and prints one line. It does not say whether
the jobs passed: read the checks for that.

- The time that counts is the last time the pull request was marked ready, or,
  for one that was never a draft, when it was opened. A draft is a no.
- A workflow **listens** when a line of it that is no comment names
  `ready_for_review` and one names `pull_request`. The script does not look
  at where in the file the words stand, so an unclear file counts as
  listening: that can block a merge, not let one through.
- The workflow files are read at the head commit and at the base branch,
  because GitHub runs the two merged: a pull request that is behind its base
  runs the base's version.
- The AI review is not CI. `claude-code-review.yml` is left out by its file
  name, also when it has no run.
- For each listening workflow, the newest `pull_request` run on the head
  commit must be from that time or later. A workflow without a run, such as
  by a filter on `paths`, is left out as long as another one has a run.
- Every run since that time must have finished (status `completed`), whatever
  its result: until then every check there is can be green while a job is not
  there yet. The answer is
  `no: run <id> of <path> on <head> has not finished`.
- Every run since that time must have a job, not only the newest: a push just
  before the pull request was marked ready can start the draft's run last. One
  without a job has not started, and the answer is no. That holds
  for a cancelled run too, because it can be the one with the tests; re-running it
  (`gh run rerun <id>`) gives it jobs.
- A run since that time that did not succeed must have a job that shows it, such as
  a cancelled or a failed one. Otherwise it ended before all its jobs were there,
  such as when it is cancelled after `Gimli systems` passed and before the `trace`
  jobs are there: nothing of it is red, and the green checks are those of an older
  run. The answer is
  `no: run <id> of <path> on <head> did not succeed, and no job of it shows that`,
  and waiting does not change it; `gh run rerun <id>` does. A later green run
  does not make up for it: GitHub does not say whether that was a draft's, which can
  test less.
- With no listening workflow the answer is `not applicable`.

Known limit: GitHub does not say whether a run was started for a draft. When a push
just before the mark starts its run after it, and GitHub has not created the run of
the mark yet, the answer is a yes for the draft's run.

Known limit: when no listening workflow starts a run for a pull request, such
as by a filter on `paths` or `branches`, the answer stays no, and Review and
Merge block. No run is never a yes. The owner merges such a pull request by
hand.

**`rerun`** re-runs only when a check is cancelled, no check but `review` has
failed or is pending, and every cancelled check is an Actions job. It leaves
alone a run that was re-run before, and in the others every cancelled job must
have run no step. So each run on a head commit is re-run at most once, and only
when all of them were re-run before it says so. It judges every run before it re-runs the first, and
prints `re-run: run <id>, job <id>, <name>` per job.

**`never-ran`** only reads. It says yes only when all of this holds, the check
`review` left out:

- a check is cancelled, and none has failed or is pending;
- at least one check passed; a skipped one is no pass;
- every cancelled check is an Actions job, of a run that was re-run (attempt 2 or
  later);
- every job of its name in that run, of all attempts, was cancelled without a
  step;
- the job itself was re-run: it started later than those of the first attempt.
  GitHub copies a job that was not re-run into the next attempt with its old start;
- it is of the latest attempt: a run that was just re-run once more can still
  list its old jobs;
- in the latest attempt of that run every other job passed, and there is at least
  one. GitHub skips a job that needs the cancelled one, and the checks can hide a
  failed job behind one of the same name in another run. The job `Gimli systems` of
  Gimli's own CI ([`ci-systems.sh`](#ci-systemssh)) only chooses the systems, so
  it is that one passed job only when a check whose name starts `trace (` passed
  too.

A yes prints `never ran: run <id>, job <id>, <name>` per cancelled check. A no
prints one line, `no: <reason>`. What a yes means for a stage is in
[Gimli's ADR 0016](../docs/adr/0016-a-check-that-never-ran.md).

| Exit | Meaning |
|---|---|
| 0 | `since-ready`: `yes: ...` or `not applicable: ...`. `rerun`: re-run. `never-ran`: yes |
| 1 | `since-ready`: `no: ...` with the reason. `rerun`: nothing re-run, with the reason. `never-ran`: `no: ...` with the reason |
| 2 | Usage error |
| 3 | A read or a re-run failed, or an answer was incomplete, or `lib.sh` is not next to the script; standard error says which. A `rerun` that had re-run something before that has printed its lines |

A failed read is never a yes: a caller takes a yes only from exit status 0.

## ci-systems.sh

Choose the systems Gimli's own CI tests on. The job `systems` of
`.github/workflows/ci.yml`, whose check is `Gimli systems`, or `Gimli systems (draft)` for a draft, runs it and gives the list to the matrix of `trace`.
The `ci.yml` that [`setup.sh`](#setupsh) writes does not use it.

```sh
sh scripts/ci-systems.sh <event> <draft> <head>   # github.event_name, pull_request.draft, pull_request.head.sha
```

It prints one line, a JSON list in the order `ubuntu-latest`,
`windows-latest`:

- An event other than `pull_request`, such as a push to `main`, and a draft: both.
- A ready pull request: the systems that have not passed on the head commit.
  A system is left out when the `pull_request` runs of `ci.yml` on that commit
  have a job `trace (<system>)`, and every such job, of every attempt, has the
  result `success`. A success counts for 24 hours after its run was created: a run
  tests the head merged with the base of that moment, and the base moves on. When
  both are left out it prints `[]`, and `trace` is skipped. So marking a pull request
  ready can test nothing again, and a clash with a change that reached `main` in those
  hours shows only in the run on `main` after the merge.
- What it cannot read or does not know, such as a failed call, an answer that
  breaks off or a job with another name: both.

It only reads, with `gh`, and only for a ready pull request. Standard error says
which systems it left out, or why both run. "Re-run failed jobs" and
[`ci.sh rerun`](#cish) do not run a passed `systems` again, so the list stays;
"Re-run all jobs" chooses again.

| Exit | Meaning |
|---|---|
| 0 | The list is printed, also after a failed read |
| 2 | Usage error: not exactly three arguments; `gh` is not called |
| 3 | `lib.sh` is not next to the script, or the list cannot be written |

## short-path.sh

Say whether the files of a change qualify for
[the short path](../docs/lifecycle.md#the-short-path): every one is a document that
defines no behaviour
([SKILL-15](../docs/specs/stage-skills/spec.md#requirement-skill-15-the-short-path)).
This is the one place that decides it: the stage skills,
[`record.sh`](#recordsh), [`merge-check.sh`](#merge-checksh) and
[Gimli's own CI](#tracesh) all ask it. It judges only the files, not the tier or the
risk of the diff. It only reads, and calls no `gh`.

```sh
scripts/short-path.sh diff <base> <head>   # the files that differ between two commits
scripts/short-path.sh names < <file>       # the names on standard input, one per line
scripts/short-path.sh list                 # the tracked files that qualify, one per line
```

**What qualifies.** Only two kinds of file can:

- `README.md` in the top folder of the repository;
- a file whose name ends in `.md` under the top folder `docs`, at any depth.

Both are spelled exactly so: `readme.md` and `Docs/a.md` do not qualify. The file is a
regular one that is not executable. A document elsewhere, such as `CHANGELOG.md` or
`packages/x/README.md`, takes the full path: outside `docs/` a file can instruct an
agent or a tool, as `REVIEW.md` does, and no list names them all.

Of the files that can qualify, these are left out. Letter case does not matter in this
table:

| Left out | Where | Why |
|---|---|---|
| Every file under a folder named `skills`, `agents`, `commands`, `prompts`, `templates`, `vendor`, `test`, `tests` or `fixtures`, or whose name starts with a dot | At any depth | Claude, a tool or a test runs or copies it |
| `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `SKILL.md`, and a file whose name starts with a dot | At any depth | Instructions to an agent, or a tool's own file |
| Every file under `docs/specs/`, `docs/adr/`, `docs/changes/` or `docs/architecture/` | From the top folder of the repository | Requirements, decisions, plans, and the principles changes are reviewed against |
| `docs/lifecycle.md`, `docs/risk-assessment.md`, `docs/documentation-model.md`, `docs/releasing.md` | From the top folder of the repository | They define the process, or rules that the skills refer to |

The script holds the same list, in the `BEGIN` block of its rules; change both
together. It looks at the list first, so `skills/x.md` gets the reason `under skills/`,
and `CHANGELOG.md` gets `not README.md or under docs/`. `list` prints what qualifies in
a repository now: `README.md` and the files under `docs/` that are not left out.

A change qualifies when it has at least one file and every one qualifies. Both names of
a renamed file count, and so does the name of a removed one. In doubt the answer is
`full`, as for a name with a double quote, a backslash or a control character, which
git or `gh` may have escaped, or one that does not start in the top folder, such as an
absolute path.

`names` sees only names, so it cannot tell a link or an executable file; `diff` can.

`diff` and `names` print one line, `list` a file per line:

| Line | Exit | Meaning |
|---|---|---|
| `short: <n> documents` | 0 | Every name qualifies; a renamed file counts as two |
| `full: <file>: <why>` | 1 | The first file that does not qualify, and why |
| `full: no file changed`, `full: a line without a name` | 1 | There is nothing to judge |

| Exit | Meaning |
|---|---|
| 0 | The change qualifies, or the list is printed, which can be empty |
| 1 | The change does not qualify |
| 2 | Usage error |
| 3 | A read failed, such as a commit that is not there, or `lib.sh` is not next to the script. Nothing is on standard output, and the last line on standard error says which |

Every status but 0 means the full path.

## merge-check.sh

Say for each criterion of Merge whether a pull request meets it.
[`/gimli:merge`](../skills/merge/SKILL.md) runs it, and runs it again right
before the merge
([SKILL-8.18](../docs/specs/stage-skills/spec.md#scenario-skill-818-one-script-reads-the-criteria-of-merge),
[SKILL-8.19](../docs/specs/stage-skills/spec.md#scenario-skill-819-the-criteria-are-checked-again-right-before-the-merge)).
It only reads.

```sh
scripts/merge-check.sh 5 7   # issue 5, pull request 7
```

It prints, for example:

```text
head: 1ad01ff0c3b94e6f8a2d5c7e9b1f3a5d7c9e0b2f
tier: high
adr: docs/adr/0016-example.md free
met: Draft
met: Risk
- AI review: no local review of the whole diff, which risk:high needs
- CI: no run on 1ad01ff0c3b94e6f8a2d5c7e9b1f3a5d7c9e0b2f since the pull request was marked ready
  no: <the line of ci.sh>
met: Review threads
met: Mergeable
met: Short path
complete
```

`head` is the head commit every line is about. `tier` is the highest of the
four known `risk:*` labels on the issue and the pull request, or `none`. Each
criterion has one `met:` line or its lines starting `- `, which go into
`## Merge: blocked` as they are. A line with two spaces before it is a detail of
the line above.

| Criterion | Asks |
|---|---|
| Draft | The pull request is not a draft. |
| Risk | The pull request has a `risk:*` label, and every `risk:*` label on it and the issue is one of `risk:low`, `risk:medium`, `risk:high` and `risk:critical`, in that case. |
| AI review | The newest `## AI review` record ([`comments.sh`](#commentssh)) was created after the head commit and names it, as below. At `risk:medium`, `risk:high` and `risk:critical` that comment, whatever its age, also has a line `Round <n>: local review, whole diff.` |
| CI | [`ci.sh since-ready`](#cish) says yes or `not applicable`, and every check is `pass` or `skipping`, or is cancelled and [never ran](#cish), as below. With a check `Gimli systems` or `Gimli systems (draft)`, which only Gimli's own CI has ([`ci-systems.sh`](#ci-systemssh)), Linux and Windows must each have their check `trace (<system>)`: one that no run tested on has nothing that could be red. The check named exactly `review` is the AI review and is left out. No check at all is green. |
| Review threads | No review thread is unresolved. |
| Mergeable | The pull request is open and does not conflict with its base. When GitHub has not worked that out yet, the criterion is met, with a detail that says so: GitHub refuses a merge with a conflict. |
| Short path | Only for a pull request with a `## Short path` record and no newer `## Test` record: its files still qualify and `tier` is `low`, as below. Any other pull request meets it. |

**A check that never ran.** When a check is cancelled, the script runs
`ci.sh never-ran`. The cancelled checks are fine only when it says yes, its
lines name exactly those checks, by name, run and job, and what the script read
itself has a passed check and no failed or pending one. They then get no
`- CI:` line. When the criterion is met, each `never ran:` line is a detail
below `met: CI`:

```text
met: CI
  never ran: run <id>, job <id>, <name>
```

Otherwise every cancelled check has its `- CI:` line. A failed or unexpected
answer of `never-ran` ends the script with status 3.

**The head line.** The `## AI review` comment names the head commit on a line
that starts `Head: <sha>`, with the whole sha. Backticks, `*`, a `- ` before the
line and spaces around it are ignored. No other wording counts.

**The short path.** The script gives the names of the pull request's files, both names
of a renamed one, to [`short-path.sh names`](#short-pathsh). What no longer holds gets
a line each
([SKILL-15.6](../docs/specs/stage-skills/spec.md#scenario-skill-156-the-change-no-longer-qualifies)):

```text
- Short path: <file>: <why>
- Short path: the tier is risk:medium, not risk:low
```

From names it cannot see a link or an executable file. So Review runs
`short-path.sh diff` itself, when it starts and before it finishes.

**ADRs.** An ADR the pull request adds is a file
`docs/adr/<4 digits>-<name>.md` that is added, or renamed or copied from another
path. Its number is taken when `docs/adr` on `main` has another file name that
starts with the same four digits. A taken number is no criterion and does not
change the exit status: Merge returns such a change to Build.

In everything printed, an at-sign before `claude`, in any case, is printed as
`?`, so that the lines can go into a comment.

The comments for the skill to judge, the owner's instruction and the merge stay
with the skill.

| Exit | Meaning |
|---|---|
| 0 | Every criterion is met |
| 1 | At least one is not; each such has its lines |
| 2 | Usage error: not two arguments, one that is no number, or the same number twice. `gh` is not called |
| 3 | A read failed or was incomplete, the head moved meanwhile, or `lib.sh` is not next to the script. Nothing is on standard output, and the last line on standard error says which |

## route.sh

Print the agent, model and effort for a task of a change folder, from its
Kind and Complexity in `tasks.md`. `/gimli:build` runs it for each task it hands to
an agent. Reads nothing and calls no `gh`.

```sh
scripts/route.sh implement high   # gimli:implement opus high
scripts/route.sh docs low         # gimli:docs haiku low
scripts/route.sh --next implement medium   # the cell of the next complexity level
```

`--next` is what `/gimli:build` runs to escalate a task that failed twice
([ROUTE-7](../docs/specs/task-routing/spec.md)). It prints the cell one
complexity level up the same row. From `high` it prints `opus high` when that
is stronger than the cell of `high`, and otherwise prints nothing and exits
with status 1.

The output is one line, `<agent> <model> <effort>`. The table it implements,
and what each `docs` complexity level means, are in the
[task routing spec](../docs/specs/task-routing/spec.md#requirement-route-1-route-a-task-by-kind-and-complexity).
An unknown kind or complexity, or a number of arguments other than two,
exits with status 2 and prints nothing on standard output; the message goes
to standard error.

Changing the table means changing the spec and this script together; the
test below fails until they agree.

## tasks.sh

Print which tasks of a change folder `/gimli:build` starts now and which wait. It
reads only `tasks.md` and calls no `gh`.

```sh
scripts/tasks.sh ready docs/changes/135-parallel-build/tasks.md        # nothing running
scripts/tasks.sh ready docs/changes/135-parallel-build/tasks.md T3 T4  # T3 and T4 are running
```

The output is one line per task, lowest ID first:

| Line | Meaning |
|---|---|
| `start T<n>` | Start this task now |
| `wait T<n> T<m> <path>` | Held back only because it overlaps running or chosen task `T<m>` on `<path>`; Build records each as a `## Build: deviation` |

A task starts when it is `todo`, not running, all its dependencies are
`done`, no running or chosen task is in its stream, and no running or chosen
task owns an overlapping file. At most three tasks run at once. The rules
are [ROUTE-5](../docs/specs/task-routing/spec.md); how `/gimli:build` uses the
lines is in [`skills/build/delegating.md`](../skills/build/delegating.md).

| Exit | Meaning |
|---|---|
| 0 | Lines printed, or none when nothing can start |
| 2 | Invalid input: a wrong command or argument count, or a `tasks.md` that cannot be read or is malformed. The message is on standard error |

## task-commit.sh

Commit one finished or deferred task of a change folder, for `/gimli:build`
([ROUTE-3.2](../docs/specs/task-routing/spec.md)). Run it in the change's
worktree. It calls no model and no `gh`.

```sh
scripts/task-commit.sh --record <file> --tasks docs/changes/<n>-<slug>/tasks.md --task T3 \
  --status done --subject "Add the reader" --issue <n> --routed "gimli:implement opus medium" \
  --attribution <file> -- src/reader.js src/reader.test.js
```

The record holds the refs as Build last left them: a `worktree`, `branch`,
`head` and `remote` line (`none` when the branch is not on origin), and a
`stream <commit> <path>` line per stream worktree. Before the commit the script
fetches; right before it, it compares every ref with the record and checks that each stream
worktree is detached. It stages the paths, sets the task's status, commits with
the `Routed:` and `Refs` lines, checks the new commit's parent and branch,
writes the new commit to the record and prints it. `--status deferred` commits
only the status, for one task or more (`--task T3,T4`). `--escalated-from` and
`--fixed-by-build` add the lines of the retry rules.

| Exit | Meaning |
|---|---|
| 0 | Committed; the hash is on standard output, and standard error names files a hook added |
| 1 | Refused, nothing committed: a ref or a stream worktree differs from the record, a changed path is not the task's, a path did not change, or `tasks.md` has changes of its own, no such task, or the status already with no path to commit |
| 2 | Usage error, a path that is not relative to the worktree, or a message with the trigger text |
| 3 | git failed, for example by a hook that rejected the commit; nothing committed |
| 4 | The branch moved between the check and the end of the commit, or the commit lacks a path of the task or could not be recorded; standard error says which, and names the commit when it was made |
| 5 | Origin could not be fetched, or another git process had the index locked, in three tries; nothing committed, and the same call can be run again |

After a refusal the task's paths may be staged; `tasks.md` is as it was. A signal
during the commit does not stop the script: it reports what became of the commit.

## trace.sh

Report, for every scenario of every capability spec, whether it is tested,
evidenced, marked not yet, failing or uncovered. It is run at the
[Test stage](../docs/lifecycle.md#5-test). Calls no `gh`.

```sh
scripts/trace.sh                        # docs/specs and scripts/tests of the working directory's repository
scripts/trace.sh <specs> <tests>        # other directories
scripts/trace.sh --documents            # run only the test files that read documents
scripts/trace.sh --not-documents        # run only the other test files
```

An option comes first, and the two folders can follow it.

With no arguments it takes the top folder of the git repository the working
directory is in, not the repository the script lives in, so a target
repository's `/gimli:test` runs its own specs and tests. Outside a git
repository it exits 2.

It reads `<specs>/*/spec.md`, except `_template`, and without an option runs every
`<tests>/*_test.sh` with `sh`, so a full run takes several minutes on
Windows. The output is one line per scenario, `<ID> <status> <source>`, in
the byte order of the spec paths whatever the locale; test files run in byte
order too, unless several run side by side (below):

| Status | Meaning | Source |
|---|---|---|
| `tested` | A test file exits 0 and prints `ok <ID>:` | the test file name |
| `evidence` | The scenario's `**Verified by:**` paragraph holds a Markdown link | the text |
| `not-yet` | Its Verified by paragraph starts `not yet`, in any case | the reason |
| `failing` | A test prints a `FAIL <ID>:` line, or its file exits non-zero | the file |
| `uncovered` | None of the above, including Verified by text that is neither | `-` |
| `not-run` | Only with an option, in place of `uncovered`: a test file that did not run may check it | `-` |

**A partial run**
([TRACE-6](../docs/specs/traceability/spec.md#requirement-trace-6-run-a-part-of-the-tests)).
A test file reads documents when one of its lines is exactly this:

```sh
# trace: reads documents
```

`--documents` runs only the files with that line, `--not-documents` only those without
it. `not-run` does not change the exit status; everything else is as in a full run.

Gimli's own CI uses both, in the job `trace` of `.github/workflows/ci.yml`:

- For a pull request whose every file qualifies, by [`short-path.sh diff`](#short-pathsh),
  it runs `trace.sh --documents`, on each system the job runs on. Only the files count,
  not the tier. Such a change touches no spec and no test, so it cannot uncover a
  scenario.
- For every other pull request, one it cannot judge included, and for a push to `main`,
  it runs every test.
- After a full run on Linux, a second step removes the files that `short-path.sh list`
  names from its checkout and runs `trace.sh --not-documents`. A test that needs one of
  them and lacks the line then fails, and `trace.sh` names it. A test that passes without
  them, such as one that looks for a forbidden text, is not found this way; the push to
  `main` still runs it.

**Side by side**
([TRACE-7](../docs/specs/traceability/spec.md#requirement-trace-7-run-test-files-side-by-side)).
The environment variable `TRACE_JOBS` is how many test files may run at the same time.
It is off by default: unset, empty or `1` runs them one after another. Any other value
than a whole number above 0 exits 2 before a test runs. It is a variable and not an
option, so that a CI step with it still runs the test command that `CLAUDE.md` lists.

```sh
TRACE_JOBS=4 scripts/trace.sh
```

- Another repository can use it safely when its test files share nothing, such as a
  file, a port or a database, and none depends on getting an interrupt or a hangup itself:
  side by side they ignore both, and a `sh` cannot undo that.
- The largest test files start first; the report keeps the byte order.
- Standard output and the exit status are as one after another. On standard error, the
  messages about files that failed come after the last file has finished, in byte order,
  and `<i>` in the progress lines is the file's place in byte order, whatever starts first.
- A test file that leaves no exit status fails the run (exit 1), with the message
  `trace.sh: <test file> gave no result`. If it still runs after the others have finished,
  because only what ran it was killed, it is stopped as below, at once. That needs a
  `ps -ef` whose line has the path of the file; without it the file is only named, as
  `still runs`.
- An interrupt, a hangup or `TERM` stops the test files that run, and the exit status is
  then 130. Each of them gets one `TERM`, and so does every process that `ps -ef` shows
  below it: a `sh` with a trap waits for its running command before it acts. A file whose
  worker is gone gets its `TERM` about 5 seconds later, if `ps -ef` shows its path. Then
  `trace.sh` waits until the files have ended, so that they can clean up. It usually takes
  a few seconds. A file that has not ended 10 seconds later is left running, with the
  message `trace.sh: <test file> still runs`. Where `ps` has no `-ef`, only the files get
  `TERM`. A process that starts after `ps` was read gets no signal, and a cleanup that was
  already under way can be cut short. However `trace.sh` ends, `kill -KILL` included, no
  other test file starts, except one that was being started at that moment.

Gimli's own CI sets it to 4, one per core of GitHub's standard machines for public
repositories, on both systems.

**Standard error and exit status.** For each test file, standard error also gets
`trace.sh: [<i>/<n>] <test file> started` when the file starts and
`trace.sh: [<i>/<n>] <test file> finished in <s> s` when it ends, whatever its result,
so a long run shows it is working (TRACE-4). A file that leaves no exit status gets no
`finished` line. Standard output still holds only the
scenario lines.

Standard error names each test file that exits non-zero, with the last
five lines of its standard error; each code block left open; each
malformed scenario heading, with file and line; each scenario ID used by
more than one heading, with both files and lines; and a tests folder that is already running.
A heading is malformed when its text starts with `scenario` in any case,
not followed by a lowercase letter, unless it starts exactly
`#### Scenario <ID>:` or with the word `scenarios` in any case, followed
by a non-letter or the end. Headings inside fenced code blocks are
skipped.

The Verified by paragraph is the line and those after it up to a blank
line, a heading, a fence or another Verified by line, each trimmed and
joined with one space. Its
format is in the [spec format](../docs/specs/README.md).

| Exit | Meaning |
|---|---|
| 0 | No scenario is uncovered or failing, every test file exited 0, and every scenario heading is well formed with its own ID |
| 1 | A scenario is uncovered or failing, a test file exited non-zero, left no exit status or printed a `FAIL` line, a scenario heading is malformed or reuses an ID, or a code block is left open |
| 2 | Usage error: not zero or two arguments, an option in front not counted, or a path that is not a folder or cannot be read; or no arguments outside a git repository; or no arguments inside a test it runs (`TRACE_RUNNING` is set); or a tests folder that a run above it is already running. `TRACE_RUNNING` holds those folders as physical paths, one per line, compared as folders (`test -ef`), so another spelling or letter case of the same folder is caught. A folder path that holds a newline is not supported. Also a wrong value of `TRACE_JOBS` |
| 130 | An interrupt or `TERM` stopped the run; side by side, a hangup too |

The rules are the [traceability spec](../docs/specs/traceability/spec.md);
why they are so is [Gimli's ADR 0005](../docs/adr/0005-traceability.md).

## Tests

Tests live in `scripts/tests/`, one POSIX shell file per script or concern,
and run without network or `gh`:

```sh
sh scripts/tests/route_test.sh
sh scripts/tests/tasks_test.sh
sh scripts/tests/task_commit_test.sh
sh scripts/tests/trace_test.sh
sh scripts/tests/skills_test.sh
sh scripts/tests/notes_test.sh
sh scripts/tests/stage_test.sh
sh scripts/tests/guard_test.sh
sh scripts/tests/gap_record_test.sh
sh scripts/tests/conflicts_test.sh
sh scripts/tests/merge_fixture_test.sh
sh scripts/tests/outdated_test.sh
sh scripts/tests/skill_trial_test.sh
sh scripts/tests/record_test.sh
sh scripts/tests/comments_test.sh
sh scripts/tests/ci_test.sh
sh scripts/tests/ci_systems_test.sh
sh scripts/tests/short_path_test.sh
sh scripts/tests/merge-check_test.sh
sh scripts/tests/pr_section_test.sh
sh scripts/tests/setup_test.sh
sh scripts/tests/plugin_test.sh
```

Each prints one line per check and a summary, and exits non-zero if any
check fails. `route_test.sh` reads the routing table from the task routing
spec and checks `route.sh` against every cell, then `--next` (ROUTE-7) and
the invalid-input scenarios. `tasks_test.sh` checks `tasks.sh` against
ROUTE-5 with fixture `tasks.md` files. `task_commit_test.sh` checks
`task-commit.sh` on small repositories in a temporary directory, one per case. `trace_test.sh` checks `trace.sh` against the traceability spec.
`skills_test.sh` checks the stage skills in `skills/` against SKILL-2
of the stage skills spec: none sets `disable-model-invocation`, and each cites
the shared preamble and names its stage. It also checks SKILL-10.2: the
preamble has a "No accidental trigger" section, and no trigger text appears
under `skills/`. Every `SKILL.md` has fewer than 500 lines: what only some runs
need goes in a file of its own that the skill links, as in `skills/build/`.
Its text checks, that a skill says or no longer says a string, are the files in
`scripts/tests/fixtures/text/`, one per ID. To add one, add a line
`<file under skills/>|says|<string>`, or `never` for `says`, to `<ID>.txt`, or
make that file. `<ID>` is the scenario, such as `SKILL-8.4`, or a word for a rule
without a scenario, such as `long-runs`.
`notes_test.sh` checks that `stage.sh` and `risk.sh` refuse a note with the
trigger text and post a clean one (STAGE-10), using a `gh` stub that logs its
calls, so it needs no network. The stub is not the real `gh`.
`stage_test.sh` checks the refusal and `--skip` of `stage.sh` against STAGE-11
with a `gh` stub.
`comments_test.sh` checks `comments.sh` against SKILL-14 with a `gh` stub. Its
cases for the `--jq` filters need `jq`: without it they are skipped, and they
run in CI.
`ci_test.sh` checks `ci.sh` with a `gh` stub. Its cases for the `--jq` filters
need `jq` in the same way.
`ci_systems_test.sh` checks [`ci-systems.sh`](#ci-systemssh) with a `gh` stub,
and that `ci.yml` calls it. Its cases for the `--jq` filters need `jq` too. It also
takes the scripts of the two steps of the job `trace` that run the tests out of
`ci.yml`, and runs them in a small repository against SKILL-15.9 and SKILL-15.10.
`short_path_test.sh` checks [`short-path.sh`](#short-pathsh) against SKILL-15.1 and
SKILL-15.2, on names and on a small repository. Its cases run in groups side by side.
`merge-check_test.sh` checks [`merge-check.sh`](#merge-checksh), the short path of
SKILL-15.6 and SKILL-15.7 included, with a `gh`
stub, mostly with stubs for `ci.sh` and `comments.sh` and in a few cases with
the real two. Its cases for the `--jq` filters need `jq` in the same way.
`guard_test.sh` checks the rule of [`guard.sh`](#guardsh), its exit statuses and
whose comment counts, with a `gh` stub. Its cases for the `--jq` filter need
`jq` in the same way.
`gap_record_test.sh` checks the rule of [`gap-record.sh`](#gap-recordsh), its exit
statuses and the two lines, with a `gh` stub. It runs the real `comments.sh`
too. The cases are named after the scenarios of SKILL-16. It also checks that a
copy of the script with one rule changed is caught. It needs no `jq`.
`conflicts_test.sh` checks [`conflicts.sh`](#conflictssh) on scratch
repositories with a remote on disk.
`pr_section_test.sh` checks [`pr-section.sh`](#pr-sectionsh) byte for byte, with
a `gh` stub that holds one body. Its cases run in groups side by side.
`skill_trial_test.sh` checks [`skill_trial.sh`](#skill-trials) with stand-ins for
`gh` and `claude` and an origin on disk.
`protect_tags_test.sh` checks [`protect-tags.sh`](#protect-tagssh) with a `gh` stub.
`record_test.sh` checks the three commands of [`record.sh`](#recordsh) in a small repository, with a
`gh` stub that answers from recorded files. Its cases run in groups side by side.
`merge_fixture_test.sh` checks [`merge_fixture.sh`](#merge-fixtures) with a `gh`
stub and a git remote on disk. Its cases for the `--jq` filters need `jq` too.
`outdated_test.sh` checks [`outdated.sh`](#outdatedsh) on scratch repositories
with a remote on disk.
`setup_test.sh` checks `setup.sh` against INSTALL-2 and INSTALL-3 of the
[installation spec](../docs/specs/installation/spec.md) in throwaway
repositories, with a stub `gh`. It runs its cases side by side, by default
with as many workers as there are cores, at most 12; `SETUP_TEST_JOBS=<n>`
sets another number. A case group that stops early is reported as a
`FAIL setup_test:` line and fails the test. On a Windows machine with 12
cores it takes about one and a half minutes.
`skills_test.sh` and `plugin_test.sh` take about a minute each on that machine.
Starting a process is slow on Windows, so a test there reads a file with the
shell's own `read` and matches with `case`, or asks one `awk` for everything,
rather than start a pipe per question.
CI (`.github/workflows/ci.yml`) runs them through `scripts/trace.sh` on
every pull request to `main` and every push to `main`, on Linux and
Windows; marking a pull request ready starts a
run with the systems that have not passed on that commit
([`ci-systems.sh`](#ci-systemssh)). For a pull request of documents only it runs a
part of them ([`trace.sh`](#tracesh)).

**The documents line.** A test that reads a file which `short-path.sh list` names, or
could name, has the line `# trace: reads documents`, or CI does not run it for a change
to that file ([`trace.sh`](#tracesh)).

**Naming convention.** A test proves a scenario by printing
`ok <ID>: <description>` for a passing check and `FAIL <ID>: ...` for a
failing one, each starting in column 1; one or more spaces after `ok` or
`FAIL` are allowed. It exits non-zero when any check fails. A full run of `trace.sh` runs every
`scripts/tests/*_test.sh`, so tests are POSIX shell, fast and offline. CI runs four of
them at the same time (`TRACE_JOBS`), so a test shares no file, port or fixed path with
another, and has no tight time limit: the others can slow it down.

A check that cannot run on a machine prints
`skip <ID>: <description>: <reason>` instead, never an `ok` line, so
`trace.sh` does not count it as a pass. A check of the test itself, or one
that does not show its scenario on that machine, names no ID, as
`trial-break:`, `locale picker:`, `fake sort:` and `system sort:` in
`trace_test.sh` do. `trace_test.sh` forces its TRACE-1.8 skips when `TRACE_TEST_NO_LOCALE` or
`TRACE_TEST_NO_SYSTEM_SORT` is set to a non-empty value.

## pr-section.sh

Print or replace the content of one section of a pull request body. Evidence,
Assess and Review write the body with it, one section at a time, so what
another stage wrote stays the same to the byte.

```sh
scripts/pr-section.sh 6 "## Documentation"            # print the content
scripts/pr-section.sh 6 "## Documentation" docs.md    # replace it
```

- `<heading>` is the whole heading line. The section ends at the next level-2
  heading, at the attribution lines (`Generated with [Claude Code]`) or at the
  end of the body. A line in a code fence is none of these, so pasted output
  can hold a heading.
- The heading and an HTML comment right under it stay. The text goes between
  empty lines, in the body's own line ending, LF or CRLF.
- A text that would move the section's end is refused: a level-2 heading, an
  attribution line, an open code fence, or a comment at its start.
- After the write it reads the body back. When anything outside the section
  differs, it puts the old body back. If that fails too, it names a file that
  holds the old body.

| Exit | Meaning |
|---|---|
| 0 | Printed, replaced, or already the same (nothing is written then) |
| 1 | Refused and nothing written: the heading is missing or there more than once, or the text would not stay inside the section |
| 2 | Usage error, a file that cannot be read or holds no text, or a text with the at-sign followed by claude. `gh` is not called |
| 3 | `gh` failed, or `lib.sh` is not next to the script |
| 4 | Something outside the section read back differently; the old body is restored, or in the file the message names |
## record.sh

Turn a green CI run into the records of Test, Evidence and Assess. `/gimli:test` and
`/gimli:evidence` run it when CI covers every test command. The caller judges and
writes the words; the script does the rest the same way each time.

```sh
scripts/record.sh test 5 6 <folder>    # post the "## Test" comment on pull request 6 of issue 5
scripts/record.sh body 5 6 <folder>    # fill the sections of its body
scripts/record.sh short 5 6 <folder>   # the short path: post one "## Short path" comment and link it in the body
```

Run it in the change's worktree. The folder lies outside the repository.

| Command | Files | What the script adds |
|---|---|---|
| `test` | `commands`: a line `<command> \| <check> \| <text of its output>` per command under `## Testing`; `criteria.md`: a line `- AC<n>: ...` per criterion; optional `notes.md` and `scenarios` (IDs) | The head commit, the run link per command and per check, and the lines of `trace.sh` for the scenarios the diff changes, `criteria.md` names or `scenarios` lists. It prints the comment's URL and writes `test-output.md` in the folder. |
| `body` | `summary.md`, `evidence.md`, `documentation.md`, `test-output.md`, `limitations.md`, `deviations.md` | Each goes into its section with [`pr-section.sh`](#pr-sectionsh). The Risk assessment section is Assess's. |
| `short` | `commands`, `criteria.md`, and optional `notes.md` and `scenarios`, as for `test`; `limitations.md`, `deviations.md`, as for `body`; `risk.md`: one line, only the reason for the score Low | What `test` adds, the documents changed, and `risk:low` in front of the reason. It prints the comment's URL. Every section of the body but the Summary and the Linked issue then links to the comment, and Risk assessment also gets the line `**Tier:** risk:low`. |

A scenario is shown as `not-run` only when no log gives it another status: a full run on
Linux logs a [partial run](#tracesh) too.

It checks everything before the first write, and refuses when:

- a check but `review` is not `pass` or `skipping`, or none passed;
- the pull request's head is not the commit checked out, or moves during the run;
- a file is missing or empty, a criterion of the issue has no line or row, or its
  evidence begins with `missing`;
- `commands` and `## Testing` do not name the same commands, a named check did not
  pass, or its log does not hold the text. The lines in which GitHub repeats the
  step's script do not count;
- a file, or the whole comment with the lines of the log in it, holds the trigger
  text;
- a file would end its section, or leaves a code fence open;
- for `short`, [`short-path.sh diff`](#short-pathsh) says that the change does not
  qualify, or `risk.md` is not one line. That the issue is `risk:low` and the diff
  scores Low is for the caller to judge.

A touched scenario without a line in the log, such as a removed one, is named in the
comment.

Known limit: that the named check runs the command on the change's code is the
caller's judgement, by section 7 of the skill preamble.

| Exit | Meaning |
|---|---|
| 0 | Written |
| 1 | Refused, nothing written; standard error says why |
| 2 | Usage error |
| 3 | A read or a write failed. Standard output then has the comment's URL, when it was posted, and for `body` and `short` names the sections written before that |

### Merge fixtures

A change to `/gimli:merge` is proved by running the skill on an issue and pull
request made for it. `scripts/tests/merge_fixture.sh` makes and removes them:

```sh
sh scripts/tests/merge_fixture.sh make adr-low --adr           # risk:low, adds an ADR
sh scripts/tests/merge_fixture.sh make plain --tier medium
claude -p --plugin-dir . "/gimli:merge <issue>"                # the issue make printed
sh scripts/tests/merge_fixture.sh clean adr-low
```

- `make` prints the issue and the pull request. The issue is at `stage:merge`,
  and every Review exit criterion holds. The `## AI review` comment is the
  script's own.
- The pull request targets `fixture/base-<name>`, or the `--base` you give, so
  that fixtures can share one. A base must start with `fixture/base-`: `main` is
  refused. The base has no workflows, so no AI review and no CI starts.
- `clean` closes the issue and pull request and deletes the branches, also after
  a merge. Everything `make` writes carries a marker line with the name;
  something with the name but not the marker is left and named, and the exit
  status is 1.
- An objection, a second tier or a failing check is added by hand after `make`.

### Skill trials

A change to another skill is tried on an issue made for it. One command makes the
issue, runs the skill and removes everything again:

```sh
sh scripts/tests/skill_trial.sh refine refine body.md
sh scripts/tests/skill_trial.sh build build body.md --comment plan.md --minutes 15
```

- The arguments are the skill, the stage the issue starts at, and a file with the
  text of the issue. `--comment` posts a file on the issue first, such as a
  `## Plan`; `--tier` sets another tier than `low`; `--plugin` runs the skills of
  another checkout; `--out` is the folder for the transcript.
- The skill runs with `claude -p`, so as a non-interactive run, in a clone in a
  temporary folder, with `Bash` and the file tools allowed. It hands on to the next
  skill as always, until `--minutes` (30) are over.
- It prints the messages to the user, the skills called and the stage moves, each
  with its time. The transcript stays, with a time in front of each line.
- Afterwards, also when the run failed or was stopped with Ctrl+C, it stops the
  run's processes, closes the issue and its pull request, and deletes the branch and
  the clone. A branch that was there before, or whose last commit the run did not
  push, stays, and so does its pull request; and so does one whose push was stopped
  half way. It names what stays and exits 1.
- It refuses `merge`, and denies the run the Merge skill and the known commands that
  merge or force a push. Those are patterns, so no guarantee.
- It refuses a file with the trigger text of `claude.yml`.

Known limits: anything else the run makes on GitHub, such as a follow-up issue or a
comment elsewhere, stays. It runs on Linux and in Git Bash; on macOS, without
`/proc`, it refuses to start. On Windows a native program whose parent, a native program
too, has ended is not found. A `kill -9` of the script itself leaves everything.

## protect-main.sh

Apply the repository settings and the `protect-main` ruleset that make `main`
accept changes only through a squash-merged pull request. What they enforce,
the exact calls, and how to undo them are in `docs/repository-settings.md`.

```sh
scripts/protect-main.sh                   # the repository of the current directory
scripts/protect-main.sh schalkje/Gimli    # a named repository
```

Behaviour worth knowing:

- It changes live repository settings, not files. Run it only when the owner
  asks; `CLAUDE.md` says Claude does not change the ruleset otherwise.
- The merge settings are patched first, then the ruleset is created or
  updated. A failure part way can leave the settings changed and the ruleset
  not; running the script again completes it.
- The ruleset is found by name among the repository's own rulesets. None:
  `POST` creates it. One: `PUT` replaces it in place, so a second run leaves
  one ruleset with the same id. More than one: exit 1 before touching the
  ruleset, naming the ids.
- It prints the resulting merge settings and ruleset, so its output is
  evidence of what was applied.

| Exit | Meaning |
|---|---|
| 0 | Settings and ruleset applied and printed |
| 1 | More than one ruleset named `protect-main`, with the ids on stderr; delete the extras by hand. Or a `gh` call failed, with its error on stderr |
| 2 | Usage error: more than one argument, or not `<owner>/<repo>`. `gh` is not called |

## protect-tags.sh

Apply two rulesets: `protect-tags`, which refuses to move or delete a release tag
`v*`, and `protect-tag-names`, which refuses to make or change a branch `v*`, as git
takes a branch before a tag of the same name. Why, and what they do not stop, is in `docs/repository-settings.md`, section
"Release tags".

```sh
scripts/protect-tags.sh                   # the repository of the current directory
scripts/protect-tags.sh schalkje/Gimli    # a named repository
```

It changes live repository settings, so run it only when the owner asks. It changes
no merge setting. Otherwise it works as `protect-main.sh`: it finds each ruleset by
name, creates or replaces it, and prints the result, with the same exit statuses. A
name that is there more than once stops it before it changes anything.

## setup.sh

Set up the repository of the working directory for the Gimli lifecycle; what
`/gimli:setup` runs. How to use it, and what it leaves for you to do, is in
[`docs/installing.md`](../docs/installing.md); the rules are requirement
INSTALL-2 of the [installation spec](../docs/specs/installation/spec.md).

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh"                       # ref v<version> of plugin.json
sh "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --ref v1.2.0          # pin another tag, branch or commit
sh "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --ci-systems windows  # the systems CI runs on
sh "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --ruleset             # also apply protect-main
```

At the repository's top level it writes:

- the issue and pull request templates;
- the workflows of `templates/workflows/`, with the Gimli ref and the
  project's CI systems filled in;
- the `stage:*`, `risk:*` and `lesson` labels;
- `.claude/settings.json`, pinning the `gimli` marketplace to the ref;
- `templates/CLAUDE.gimli.md` in `CLAUDE.md`, between `<!-- gimli:begin -->`
  and `<!-- gimli:end -->`, in the file's line ending (CRLF when its first
  line ends in CRLF, LF otherwise);
- `.claude/worktrees/` in `.gitignore`, appended to an existing file or
  created with only that line, so Build's worktrees do not show as untracked.
  A line `/.claude/worktrees/`, `.claude/worktrees` or `/.claude/worktrees`
  counts as the entry too; a broader rule such as `.claude/` does not.

`--ref <tag>` sets the Gimli ref; without it the ref is `v` and the version of
`.claude-plugin/plugin.json`. `--ruleset` also applies the `protect-main`
ruleset through `protect-main.sh`; without it the ruleset is `skipped`.

`--ci-systems <list>` sets the systems the CI job runs on, a comma-separated
list of `linux`, `macos` and `windows`, written in that order. Without it,
setup reads the choice back from the `os:` line of the `ci.yml` it wrote,
so later runs and releases keep it; with no such `ci.yml` or no `os:` line,
Linux and Windows run. An `os:` line it cannot read makes `ci.yml` `failed`, and
the file is left alone. A required check named after a dropped system is
yours to remove, as [`docs/installing.md`](../docs/installing.md#install)
says.

It prints one line per item, `<item>: <status>`, the status being `created`,
`updated`, `unchanged`, `skipped` or `failed`, and writes nothing for an item
that already matches, so a second run changes nothing. An existing
`.claude/settings.json` that setup did not write is never changed: without
the Gimli entries it is `failed` and standard error shows them.

| Exit | Meaning |
|---|---|
| 0 | Every item is created, updated, unchanged or skipped |
| 1 | An item failed; the other items were still done |
| 2 | Usage error, an invalid ref, a `--ci-systems` list with an unknown, empty or repeated name (the message names the valid ones), a working directory outside a git repository, or the Gimli repository itself (a linked worktree included), which setup refuses because Gimli's own workflows run its in-tree scripts. Nothing is written and `gh` is not called |

## lib.sh

Not a command. A library of helpers sourced by `stage.sh`, `risk.sh`,
`guard.sh`, `gap-record.sh`, `conflicts.sh`, `comments.sh`, `ci.sh`, `ci-systems.sh`, `short-path.sh`, `merge-check.sh`, `pr-section.sh`, `record.sh`, `protect-main.sh`, `protect-tags.sh`, `route.sh`, `tasks.sh`, `task-commit.sh`, `trace.sh` and `setup.sh` with `. "$(dirname "$0")/lib.sh"`, so it is
found next to the calling script whatever the working directory. It holds only what at least two
of them use: usage printing from the caller's header comment, the issue-number
check, argument and note parsing (including the refusal of a note with the
trigger text, STAGE-10), the membership and canonical-label checks,
and single `gh` calls to post a comment or edit labels. Rules that belong to
one script, such as posting the comment before changing labels or `risk.sh`
never removing its target label, stay in that script.
