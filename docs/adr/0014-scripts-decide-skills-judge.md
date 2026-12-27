# 0014. Scripts decide what a rule can decide, skills judge the rest

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-27
- **Issue:** #266

## Context

Several stages act on what comments, reviews, review threads and reactions on
GitHub say: whether a plan is acknowledged, a result is recorded or an
objection is open. In #226 the rules on whose words count and what settles an
objection stood as text in the Merge skill. Three review rounds in a row gave
seven findings each, most of them in that text or caused by the fix before,
and seven more went to #265. Text that a model reads has no tests.

## Decision

What a fixed rule can decide about GitHub's records goes into a script with
tests. A skill holds only the judgement, such as whether a sentence objects or
an answer settles it. In doubt the script lists and the skill waits.

The script is [`comments.sh`](../../scripts/README.md#commentssh), which holds
the rules. The requirement is SKILL-14 of the
[stage skills spec](../specs/stage-skills/spec.md#requirement-skill-14-whose-words-count),
and the [change design](../changes/266-tested-comment-reads/design.md) has the
detail.

A comment is now a skill's or a script's record only when someone with a role
in the repository wrote it. This supersedes that part of point 5 of
[ADR 0012](0012-stop-only-for-the-owners-decisions.md), which went by the
first line and whether the author is a bot.

## Considered options

- **Keep the rules in the skill, with more checks on its text.** Rejected: a
  text check shows that a sentence is there, not that the rule it states holds.
- **Let the script decide everything, with keywords.** Rejected: whether free
  text objects, asks or withdraws cannot be told by its words alone, and a
  wrong guess would merge over an objection.
- **The script plus judgement.** Chosen: the rules have tests, and the skill
  judges only meaning.

## Consequences

- A rule on whose words count is changed in one place and proved by a test.
- A new kind of record needs a change in the script. Until then it is read as
  a person's text.
- The tests need recorded answers of GitHub, which can differ from what GitHub
  sends later.
- A skill no longer shows the whole rule: its reader follows the link to the
  script's description.
- Later changes that read GitHub's records to decide what a stage may do add
  to the script, not to a skill's text.
