# Grilling: asking the user's decisions

Adapted from [grilling](https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md)
in [mattpocock/skills](https://github.com/mattpocock/skills), Copyright (c)
Matt Pocock, MIT License.

This file is read, not loaded as a skill. A stage skill cites it for the
decisions that are the user's; the skill says which decisions those are and
what it drafts once they are settled.

## Goal

A shared understanding with the user before anything is drafted: every
decision that is the user's is answered by the user, every fact is looked up,
and nothing is silently assumed.

## The design tree and its frontier

Every open decision can open further decisions that depend on its answer.
The **frontier** is every open decision whose prerequisites are already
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

## Facts are yours, decisions are the user's

A fact the code, the docs, the issue's record or a tool can answer is never
asked. Look it up, with a subagent where the search is wide, and state it as
a proposal with where you found it. A lookup never replaces a decision the
user has to make: those are put to the user, and you wait.

## Done

The method is done when the frontier is empty: every branch visited, every
fact looked up, nothing left assumed. Show no draft while a decision is open.
Act on the result only once the user confirms you have reached a shared
understanding, usually by confirming the skill's draft.

In a non-interactive session there is no one to ask: the citing skill's
non-interactive rule applies, and its comment lists the open decisions as
numbered questions, each with its recommended answer.
