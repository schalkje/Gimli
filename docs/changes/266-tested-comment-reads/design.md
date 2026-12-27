# Design: Read objections and records with a tested script

Part of the [change folders](../README.md).

- **Issue:** #266, the proposal: goal, scope and acceptance criteria. It takes
  over #265.
- **Plan:** the `## Plan` comment on #266, with the Tests table and the risk
  assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

One new script, `scripts/comments.sh`, does every read of comments, reviews,
review threads and reactions whose outcome decides what a stage may do. The
skills call it with plain arguments and judge what it prints. Their own long
`gh` queries for this go away.

```text
comments.sh newest <number> <first line>   the newest record with that first line
comments.sh all <number> <first line>      every such record, oldest first
comments.sh acknowledged <issue>           who acknowledged the newest plan
comments.sh objections <issue> <pr>        possible objections and open threads
comments.sh show <id>                      one comment, reply or review in full
```

`<number>` is an issue or a pull request. A first line ending in `:` matches
every first line that starts with it (`Stage:`, `Standing approval:`); any
other matches only the whole first line, so `## Plan` is not `## Plan: draft`.

**Who wrote it.** The script sorts each text once, for all commands:

| Kind | Rule |
|---|---|
| `record` | The author has a role, the first line is one the skills and scripts write, and it is no review. |
| `bot` | GitHub marks the author as a bot. |
| `person` | Everything else, also an outsider's `## Plan`. |

An author has a **role** when GitHub gives `OWNER`, `MEMBER` or
`COLLABORATOR`. For someone who reacted or resolved a thread GitHub gives only
a login; the script then asks `repos/{owner}/{repo}/collaborators/<login>`:
204 is a role, 404 is none, anything else is a failed read.

**`objections`** prints one line per item, a word and a JSON object:

| Line | Means |
|---|---|
| `objection` | A person's comment, reply or review that no rule settles, in full. |
| `thumbs-down` | A person's thumbs-down on the plan, the issue or the pull request. |
| `later` | A text newer than the oldest `objection`, which may settle one: its first 200 characters, and `cut` when there is more. `show` gives the rest. |
| `thread` | An unresolved review thread: its ID, path, line and who started it. |
| `complete` | Always last. Without it, or with another exit status than 0, the read failed. |

A rule settles only these: a text last edited before the issue's move to Plan;
a review that was dismissed
and not edited since; a review by someone who approved later; a review
without a text that asks for no change, which GitHub makes for every reply; and the
comment that opened a thread, never edited, when its author or someone with a
role resolved the thread. Whether anything else objects or is settled is for
the skill to judge, and in doubt it is open.

**Exit status:** 0 done, 1 `newest` or `acknowledged` found nothing, 2 wrong
arguments, 3 a read failed or was incomplete. On 3 it prints no result.

## Decisions

1. **Scripts decide, skills judge** ([ADR 0014](../../adr/0014-scripts-decide-skills-judge.md), new).
   What a rule can decide about someone's words goes into a tested script; a
   skill's text holds only the judgement. In #226 the same rules as text gave
   new findings three review rounds in a row.
2. **`gh` picks the fields, `awk` applies the rules.** `--jq` turns each answer
   into one line per text; `awk` does the rest. The rules can then be tested
   with recorded lines on a machine without `jq`. The step from GitHub's answer
   to those lines is tested where `jq` is installed, as on the CI runners.
3. **No list is not an empty list.** Every page is read before anything is
   printed. A thread with more than 100 replies is a failed read.
4. **Every record, not only plans.** Test results, deviations and `Stage:` notes
   steer Build, Test, Evidence, Assess and Review as well, so they are read
   with the same script. A `Stage:` note by an outsider could otherwise tell
   Build what to do.
5. **Only someone with a role acknowledges a plan.** Today anyone's reaction or
   comment on a public repository releases a high-risk plan to Build (AC11). A
   thumbs-down or a comment that objects by one of them holds it back, whoever
   else acknowledged it.
6. **Review answers in the thread.** After it handled a person's request in one
   of Claude's threads, Review replies there with the first line
   `## Review: answered` and what it did, then resolves the thread. The reply
   is a `record`, and Merge judges it like any other text that may settle one.
7. **The tier floor in Plan** is the higher of the label and the highest tier since the owner's last
   lowering, that one included, not the tier they set (AC6).

## Where it lands

- `scripts/comments.sh` (new) and `scripts/lib.sh`: the script, and the check
  for a role if a second script needs it.
- `scripts/tests/comments_test.sh` (new), `scripts/tests/skills_test.sh`.
- `skills/merge/SKILL.md`: steps 2 and 5.
- `skills/review/SKILL.md`: steps 0, 2, 4, 6, 9, 10 and 11.
- `skills/refine/SKILL.md`: whose `## Refine: proposals` counts.
- `scripts/guard.sh`: only a comment by someone with a role holds a comment back.
- `skills/plan/SKILL.md`: step 0 and the tier rules.
- `skills/build/SKILL.md`, `skills/test/SKILL.md`, `skills/evidence/SKILL.md`,
  `skills/assess/SKILL.md`: where each looks up a record.
- `skills/_shared/preamble.md`: section 3, whose comments explain a stage.
- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/adr/0014-scripts-decide-skills-judge.md` (new) and `docs/adr/README.md`.
- `docs/lifecycle.md`: who acknowledges a plan, and what settles an objection.
- `docs/architecture/README.md`: the Scripts row and the principle on scripts.
- `scripts/README.md`: a `comments.sh` section and the new test file.
- `README.md`: the script in the documentation map's scripts row.
- `docs/changes/README.md`: the index row.

## Risks

- **The script misses an objection.** It leaves out only what the rules
  above settle, and each has a test for the case just outside it.
- **Recorded answers differ from GitHub's.** They are written by hand in
  the shape of the queries, and the fixture runs read live ones.
- **An outsider's text is tested with recorded answers only,** unless a second
  account is available. The evidence says so.
- **Two `jq` versions:** `gh` has its own, and the tests use the installed one.
  The filters use only basic functions, and the fixture runs use `gh`'s.
