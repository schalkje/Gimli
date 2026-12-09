# Design: Lifecycle notes and comments must not start claude.yml by accident

Part of the [change folders](../README.md).

- **Issue:** #81, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #81, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-transitions](specs/stage-transitions/delta.md),
  [stage-skills](specs/stage-skills/delta.md).

Throughout this folder, "the trigger text" means the at-sign followed by the
word claude: the text whose presence in a comment starts the `claude.yml`
job. No file of this change writes it literally, so quoting any of them in a
comment is safe.

## Approach

Two layers, one rule.

The main layer is the skills. Every comment the lifecycle posts is written by
a stage skill, either directly (`## Plan`, `## Build: deviation`,
`## AI review`) or as a note passed to `scripts/stage.sh` or
`scripts/risk.sh`. The recurrence on #80 came from a `## Plan` comment, which
no script sees. So the rule moves into the shared preamble
[`.claude/skills/_shared/preamble.md`](../../../.claude/skills/_shared/preamble.md),
which every stage skill reads first, as a new section "No accidental
trigger". `/review` and `/merge` already carry the rule (SKILL-7.7, #76);
their paragraphs shrink to a pointer to the preamble, and `/review` keeps its
one review-specific sentence (describe a finding's line without copying it).

The backstop layer is the scripts. `stage.sh` and `risk.sh` both read their
arguments with `parse_args` in [`scripts/lib.sh`](../../../scripts/lib.sh).
The guard goes there, right after the note is joined: a note containing the
trigger text, in any case, exits 2 with a message on stderr before the
script makes any `gh` call. Because no `gh` call is made, the refusal needs
no gh stub to prove "posts nothing, changes nothing": the test puts a `gh` on
`PATH` that only logs its calls, and checks the log is empty. The same stub,
answering `issue view`, lets the test show that a clean note still posts.

The docs say what is true: the job's `if:` matches a plain substring, so the
trigger text anywhere, even in backticks, starts the job; the action then
acts only on a mention preceded by whitespace or the start of a line, so a
backticked mention still runs the job, which checks out and exits without a
reply (the run concludes `success`, not `skipped`), while a bare one makes
Claude reply.
The rule avoids both.

## Decisions

1. **Conservative match, by the owner's decision at Refine.** Refuse the
   trigger text wherever it occurs, case-insensitive, including inside
   backticks and inside longer words: the same test as the job's `if:`
   (GitHub's `contains` is case-insensitive). A false positive, such as an
   address ending in the trigger text, is reworded; that is cheaper than a
   wasted or harmful run.
2. **The rule lives once for the skills, in the preamble,** as section 6,
   after "The change's worktree", so no existing section number changes
   (skills cite section 5 by number and name). The preamble's opening line
   becomes "Sections 1 to 4 and 6 apply to every skill". The section says:
   nothing a skill writes to GitHub (comment, stage or risk note, commit
   message, issue or pull request body) contains the trigger text, unless
   the user asked in this session for a deliberate invocation; write
   "Claude" or "the AI review" instead; before every write, check the body
   file, note or message with `grep -inE '@+claude' <file>` (the `+` keeps
   the pattern itself from being the trigger text); a hit means rewrite.
3. **Guard in `parse_args`, not `post_comment`.** `parse_args` runs before
   any `gh` call in both scripts, so a refusal changes nothing and is
   testable without a full gh stub. `post_comment` would refuse only after
   `stage.sh` had already read the issue, and after `risk.sh` had read
   labels; harmless, but less clean to test. Exit status 2, as for an
   unknown stage or tier: bad input, nothing changed.
4. **No literal trigger text in the code.** `lib.sh` builds the pattern from
   two parts (`_at='@'` then `"${_at}claude"`), and the tests do the same,
   so a review comment quoting a line of either is safe. The error message
   names "the at-sign followed by claude".
5. **SKILL-7.7 stays as it is.** It is still true of `/review`. The new
   requirement SKILL-10 states the rule for every stage skill; its
   static scenario is checked by `skills_test.sh`.
6. **`risk.sh` is specified in the stage-transitions spec.** `risk.sh` has
   no spec of its own; the guard is shared code in `lib.sh`, so STAGE-10
   covers both scripts, with one scenario each. A spec for `risk.sh` is not
   this change's work.
7. **No change to `claude.yml`,** by the owner's decision at Refine.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-transitions/spec.md`: requirement STAGE-10 with
  scenarios STAGE-10.1 to 10.3, from the delta.
- `docs/specs/stage-skills/spec.md`: requirement SKILL-10 with scenarios
  SKILL-10.1 and 10.2, from the delta.
- `.claude/skills/_shared/preamble.md`: section 6 "No accidental trigger"
  and the opening line.
- `.claude/skills/review/SKILL.md`, `.claude/skills/merge/SKILL.md`: their
  "No accidental trigger" paragraphs become a pointer to the preamble;
  `/review` keeps its sentence on describing a finding's line.
- `scripts/lib.sh`: the guard in `parse_args`.
- `scripts/tests/notes_test.sh` (new): the STAGE-10 tests with a logging gh
  stub. `scripts/tests/skills_test.sh`: the SKILL-10.2 check.
- `scripts/README.md`: the refusal under "Behaviour worth knowing" for
  `stage.sh` (and "Same argument handling" already carries it to `risk.sh`,
  which gets one line too); the new test file where the tests are listed.
- `docs/ai-review.md`: the "Mentions" bullet rewritten as in the Approach.
- `docs/changes/README.md`: this folder's row in the index, added at Plan.

No ADR: the rule extends an existing one (SKILL-7.7) to the other skills and
adds input validation to two helpers; nothing `docs/adr/README.md` asks an
ADR for.

## Risks

- **A skill ignores the rule.** Only instruction guards comments a skill
  posts directly; the script guard covers notes only. Review and Evidence
  check the `claude.yml` runs in the change's window (T9).
- **A false positive blocks a stage move.** The message says why and what
  to do; the skill rewrites the note and runs the script again.
- **The pattern in the code becomes the trigger text by an edit.** The
  SKILL-10.2 check covers `.claude/skills`; T9 greps the whole diff.
