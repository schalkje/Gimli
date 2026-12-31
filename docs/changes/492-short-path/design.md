# Design: A short path for small documentation-only changes

Part of the [change folders](../README.md).

- **Issue:** #492, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #492, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md),
  [traceability](specs/traceability/delta.md).

## Approach

One script, `scripts/short-path.sh`, holds the rule for the files. CI, the stage
skills and the merge check all ask it, so they cannot disagree.

```text
short-path.sh diff <base> <head>   the files that differ between two commits
short-path.sh names                the names on standard input, one per line
short-path.sh list                 the tracked files that qualify, one per line
```

`diff` and `names` print one line, `short: <n> documents` with exit 0, or
`full: <file>: <why>` with exit 1. Exit 2 is a usage error and 3 a failed read.
Every status but 0 means the full path.

**What qualifies.** Every changed file, both names of a renamed one included, is
`README.md` in the top folder or a regular `.md` file under the top folder `docs`, both
spelled so. Of those, these are left out, compared without regard to case:

| Left out | Why |
|---|---|
| A file under a folder named `skills`, `agents`, `commands`, `prompts`, `templates`, `vendor`, `test`, `tests` or `fixtures`, or whose name starts with a dot, at any depth | Claude, a tool or a test runs or copies it |
| `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `SKILL.md`, at any depth | Instructions to an agent |
| `docs/specs/`, `docs/adr/`, `docs/changes/`, `docs/architecture/` | Requirements, decisions, plans and the principles changes are reviewed against |
| `docs/lifecycle.md`, `docs/risk-assessment.md`, `docs/documentation-model.md`, `docs/releasing.md` | They define the process, or the rules skills refer to |

An empty list, a name git or `gh` had to escape, a link and an executable file do
not qualify.

**The process.** All stages stay, in the same order, each with its stage move.

| Stage | On the short path |
|---|---|
| Refine | As today |
| Plan | A brief `## Plan`: a line `Short path: <n> documents`, the steps, the Tests table and the tier with one sentence. No table of dimensions |
| Build | As today |
| Test, Evidence, Assess | One run of `/gimli:test` scores the diff, waits for CI, posts one `## Short path` record, marks the pull request ready, labels it and makes the three stage moves |
| Review, Merge | As today |

`/gimli:test` takes the short path when the issue is `risk:low`, `short-path.sh
diff` says short, CI is green and covers every test command, and every dimension
of the diff scores Low. Otherwise it does what it does today, and nothing of the
short path has been written.

The record is written by `record.sh short`: the head, the commands and checks, one
line of evidence per criterion, the documents changed, known limitations,
deviations and the risk score in one sentence. In the pull request body the Summary
and `Closes #<n>` stay, and each other section gets a link to the record.

**The merge check** gets a criterion Short path. It is met when there is no
`## Short path` record, when a `## Test` record is newer than it, or when the files
of the pull request still qualify and the tier is `low`. Review asks the same when it
starts and before it finishes, and moves a change that no longer qualifies back to Test,
where the full path starts.

**Gimli's CI.** In a pull request run the job `trace` asks `short-path.sh diff` about
the merge commit and its first parent. On short it runs `trace.sh --documents`: only
the test files with the line `# trace: reads documents`. Scenarios that only the
other tests cover get the status `not-run`. Both systems keep their check.

To keep that line honest (AC7), a full run on Linux has one more step: it removes the
files `short-path.sh list` names from its checkout and runs `trace.sh
--not-documents`, the test files without the line. One that reads such a document
then fails.

## Decisions

1. **Records are combined, stages are not skipped.** Each stage move is still
   made and its exit criteria still hold; one record proves three of them. This
   constrains later changes to the stages, so it gets ADR 0017.
2. **One script for the rule,** as [ADR 0014](../../adr/0014-scripts-decide-skills-judge.md)
   asks. In doubt it says full.
3. **`docs/ai-review.md` and `docs/installing.md` qualify.** They were in #490, the
   change this is for. They describe behaviour that is set elsewhere.
4. **`docs/architecture/` and `docs/changes/README.md` do not,** although the issue
   named them as candidates: agents and scripts follow them.
   `docs/repository-settings.md` does. Two tests read documents that qualify today:
   `protect_tags_test.sh`, and `plugin_test.sh`, which looks for the documents the skills
   cite and for short skill names in `README.md` and `docs/`.
5. **CI goes by the files alone.** A draft has no tier label yet, and the tier does
   not change which tests a document can break. So a documentation-only change at
   `risk:medium` also gets the short CI run, with the full process.
6. **`not-run` is safe for coverage.** A change that qualifies touches no spec and no
   test, so it cannot uncover a scenario. A push to `main` runs everything.
7. **AC7 is tested by taking the documents away,** not by searching the text of the
   tests: a test can build a path in many ways. A test that passes when the documents
   are gone, such as one that looks for a forbidden text, is not found this way; the push
   to `main` still runs it.
8. **A later commit does not need a new record** when the files still qualify, as a
   fix in Review needs no new `## Test` today: CI and the AI review cover the head.
9. **The rule says where a document can be, not only what is left out.** At first any
   `.md` file could qualify, and two reviews in turn found files that instruct an agent
   and were not on the list: `CLAUDE.local.md` and `GEMINI.md`, then `REVIEW.md` and
   `output-styles/x.md`. Such a list is never complete. Now only `README.md` and `docs/`
   can qualify. A document elsewhere, such as `CHANGELOG.md` or `packages/x/README.md`,
   takes the full path, which costs time and lets nothing through.

## Where it lands

This section is the plan's Documentation entry.

- `docs/adr/0017-one-record-on-the-short-path.md`: new, and its row in
  `docs/adr/README.md`.
- `docs/lifecycle.md`: a section on the short path, linked from Plan, Test,
  Evidence, Assess, Review and Merge.
- `docs/specs/stage-skills/spec.md`, `docs/specs/traceability/spec.md`: the deltas.
- `docs/architecture/README.md`: the row on the scripts.
- `scripts/README.md`: section `short-path.sh`; `trace.sh`, `record.sh`,
  `merge-check.sh` and the tests.
- `README.md`: the scripts in the documentation map.
- `CLAUDE.md`: the list of helpers under `scripts/`, and what `scripts/trace.sh`
  runs in CI.
- `scripts/short-path.sh` (new), `scripts/trace.sh`, `scripts/record.sh`,
  `scripts/merge-check.sh`, `.github/workflows/ci.yml` and their tests.
- `skills/_shared/preamble.md` section 7, `skills/plan/SKILL.md`,
  `skills/test/SKILL.md`, `skills/review/SKILL.md`, `skills/merge/SKILL.md`,
  `skills/retro/SKILL.md` where it reads `## Test`.

## The trial

AC4 and AC6 need a real pull request that qualifies, before this change is merged. CI
runs only for a pull request to `main`, and the workflow is read from the merge of the
pull request into its base. So the trial has a base branch `fixture/short-path`: this
change's branch plus one commit that adds `fixture/**` to the branches in `ci.yml`.
The trial's issue and pull request edit one document and run from Refine to
`stage:merge`, following the skills on this change's branch. The AI review workflow
does not run there, so Review uses the local review. Afterwards the pull request and
issue are closed and both branches deleted.

## Risks

- **A change that defines behaviour gets through as documentation.** Only `README.md`
  and `docs/` can qualify, the list leaves out more than it must, the score of the diff
  has to be Low, and the AI review and the check for objections stay.
- **A pull request that edits `short-path.sh` or `ci.yml` can make its own CI run
  short.** Such a file never qualifies, so the change takes the full path, and an edit
  to the pipeline scores High, which the owner merges. Accepted limit.
- **An adopter's `.md` files are part of its product.** Outside `docs/` only `README.md`
  can qualify. For a file under `docs/` that the product uses, such as the source of a
  website, its own CI still runs in full, and the score and the AI review are what is
  left.
- **The merge check blocks changes it accepts today.** Without a `## Short path`
  record the new criterion is always met; the tests keep every present case.
