# 0017. One record on the short path, no skipped stage

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-31
- **Issue:** #492

## Context

Every change goes through the same stages with the same records, whatever its
size. #490 changed only documentation and took 18 minutes. For such a change
Test, Evidence and Assess each write a record of their own about the same few
facts: CI is green, the criteria hold, the risk is Low.

The [lifecycle](../lifecycle.md#principles) says that stages are not skipped, and
each stage's exit criteria are what the next stage relies on.

## Decision

Records are combined, stages are not skipped. For a small documentation-only
change at `risk:low`, one `## Short path` record on the pull request proves Test,
Evidence and Assess together. Each of their stage moves is still made, in order,
and their exit criteria still hold. The AI review, the check for open objections
and the merge check stay as they are.

A script decides which files qualify, as
[ADR 0014](0014-scripts-decide-skills-judge.md) asks. In doubt a change takes the
full path.

What the short path asks and what it combines is in the
[lifecycle](../lifecycle.md#the-short-path), the requirement is SKILL-15 of the
[stage skills spec](../specs/stage-skills/spec.md#requirement-skill-15-the-short-path),
and the [change design](../changes/492-short-path/design.md) has the detail.

In Gimli's own CI a pull request of such documents only, whatever its tier, runs just
the tests that read documents, and that counts as the whole test command. This is a
narrow exception to [ADR 0013](0013-ci-proves-what-ci-runs.md), which rejected running
only the tests a change touches because a mapping can be wrong. Here the mapping is one
line in a test file, a full run on Linux checks it by taking the documents away, and the
push to `main` runs every test.

## Considered options

- **Keep one path for every change.** Rejected: three records that repeat each
  other prove no more than one does.
- **Skip Evidence and Assess for such a change.** Rejected: their exit criteria
  would hold for some changes only, and the issue would no longer show that each
  stage was done.
- **One record for three stages, with every stage move.** Chosen: the writing
  goes, the criteria and the audit trail stay.

## Consequences

- A small documentation-only change needs fewer runs of a skill, and its reviewer
  reads one record.
- `/gimli:test` does the work of Evidence and Assess on the short path and hands
  on to Review, after the stage moves it made itself.
- A later change to the exit criteria of Test, Evidence or Assess must also hold
  for the short path record. What reads a `## Test` record must know that a
  `## Short path` record can stand in for it.
- A change can stop qualifying after its record. Review and the merge check ask
  again, and such a change goes back to Test for the full path.
- A document that defines behaviour, but that the script does not know, can pass
  as documentation. The risk score of the diff, the AI review and the check for
  objections are what is left to catch it.
