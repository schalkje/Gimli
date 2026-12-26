# Grilling: asking the user's decisions

Adapted from [grilling](https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md)
in [mattpocock/skills](https://github.com/mattpocock/skills), Copyright (c)
Matt Pocock, MIT License.

This file is read, not loaded as a skill. The stage skill that cites it says
what it drafts once the open decisions are settled.

## Ask only real choices

A **real choice** is about product direction, scope, cost, or something hard
to undo: only the user answers it. For every other open decision, take your
recommendation and list it with its reason under `Decided without asking`,
where the citing skill says, so the user can object. Nothing is silently
assumed.

## The design tree and its frontier

Every real choice can open further ones that depend on its answer.
The **frontier** is every open real choice whose prerequisites are already
settled: the questions you can ask now without guessing at an answer you have
not heard yet. A question that depends on another question still open belongs
to a later round; a question an answer made moot is dropped.

## A round

- Ask the whole frontier in one round with `AskUserQuestion`. Number each
  question, and give your recommended answer as the first option, labelled
  `(Recommended)`, so that "yes" accepts it.
- `AskUserQuestion` takes at most four questions per call. A frontier larger
  than four is asked in batches of four within the same round, all of them
  answered before any question of the next round.
- Wait for the answers, then recompute the frontier: settled decisions
  unblock the ones that hung on them. Ask the next round.

## Facts are looked up

A fact the code, the docs, the issue's record or a tool can answer is never
asked. Look it up, with a subagent where the search is wide, and state it as
a proposal with where you found it. A lookup never replaces a real choice.

## Done

The method is done when the frontier is empty: every branch visited, every
fact looked up. Show no draft while a real choice is open. The risk tier
decides whether the user confirms the draft: not at Low or Medium, always at
High or Critical.

In a non-interactive session there is no one to ask: the citing skill's
non-interactive rule applies, and its comment lists the open real choices as
numbered questions, each with its recommended answer, and the
`Decided without asking` list.
