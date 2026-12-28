# Design: Judge an edited record by its current text

Part of the [change folders](../README.md).

- **Issue:** #285, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #285, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

`comments.sh objections` prints a skill's own comment that somebody edited later
as an `objection` line with the kind `record`. Merge, Review and Build each decide
what in it are a person's words, by a rule about what the edit changed. That rule
had three gaps, each found in a fix of the one before. It is replaced as a whole
by one rule in section 10 of `skills/_shared/preamble.md`, which the three skills
cite:

> Judge the text as it stands now. Words that are no longer in it do not count.
> What the skill wrote in it, its quotes and summaries of others included, is not
> a person's word. Everything else in it is, whether it was there from the start
> or came with an edit. The `original` line of `show <id>` helps to tell the two
> apart: words that are not in it are not the skill's, since no skill edits a
> comment; words that are in it can be a person's too. A sentence that an edit gave
> another meaning, also by removing words, is a person's. In doubt whose words they
> are, they are a person's.

`comments.sh` stays as it is: it already prints the current text and the original.

## Decisions

1. **The current text, not the difference.** The three gaps of the issue all come
   from judging the difference: a request in the first version is not in it, a
   removed one is, and a quote can be.
2. **One place.** The rule stands in the preamble; Merge, Build and Review refer
   to it, so they cannot differ
   ([restating a rule](../../../skills/_shared/preamble.md)).
3. **What a skill does with a person's word stays its own.** Merge waits for an
   open objection; Build does a request by someone with a role.
4. **In doubt, a person's.** The mistake then is a merge that waits, not one that
   should not have been made. Build does not act on doubt: it asks, or names the
   words in its report, so that it does no work that nobody asked for.
5. **Without the first text, all of it is in doubt.** GitHub loses that text only when
   someone deletes it from the edit history. The review tried exceptions for the
   skill's own sentences and quotes; each let a changed quote through or held Build
   back in another way. A merge that waits once for a settled quote costs one comment.
6. **No ADR.** [ADR 0014](../../adr/0014-scripts-decide-skills-judge.md) already
   leaves the meaning of words to the skill.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `docs/lifecycle.md`: "Open objection", the sentence on an edited skill's comment.
- `scripts/README.md`: section `comments.sh`, how the skills use a `record` line.
- `docs/changes/README.md`: the index row.
- `skills/_shared/preamble.md`: section 10. `skills/merge/SKILL.md`,
  `skills/build/SKILL.md`, `skills/review/SKILL.md`: refer to it.
- `scripts/tests/skills_test.sh`: text checks.

## Risks

- **A merge over an objection.** The rule only takes away words that are gone or
  that the skill wrote. A fixture has a person's objection added to a
  `## Merge: waiting` beside a quote of a settled one, and Merge must still wait.
- **Someone writes an objection that looks like the skill's own words.** In doubt
  it is a person's.
