# 0012. CI proves what CI runs

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-26
- **Issue:** #220

## Context

The Test stage of the [lifecycle](../lifecycle.md#5-test) ran the full suite
both locally and in CI. On #213 the local run would have taken about 18 minutes
on Windows (the sum of the file durations of a full local run beside other
work), while CI ran the same files on three systems in about 6. The local run
repeated what CI proves and made Test slow.

## Decision

A test command that a CI job clearly ran on the head commit, with its result not
hidden and its log showing that it ran, is not run locally, in Test or for a fix
made in Review. When that is unclear, or the project has no CI, the command runs
locally.

The exact rule is in section 7, "Test commands and CI", of
[`skills/_shared/preamble.md`](../../skills/_shared/preamble.md). The
requirements are SKILL-3 and SKILL-7 of the
[stage skills spec](../specs/stage-skills/spec.md), and the
[change design](../changes/220-test-uses-ci/design.md) has the detail.

## Considered options

- **Keep running everything locally.** Rejected: it repeats CI.
- **Run only the test files a change touches.** Rejected by the owner in Refine:
  it needs a mapping per project, which can be wrong.
- **Count any CI as enough.** Rejected: a project whose CI only lints would skip
  its tests.
- **A setting in `CLAUDE.md` that marks commands as run by CI.** Rejected: every
  project would have to add it, and it can go stale.
- **Read the workflows and the job log.** Chosen: it shows what CI ran, and
  projects add nothing.

## Consequences

- Test is faster.
- A failure in a command CI runs shows after CI's run instead of locally.
- A fault that shows only on the owner's machine is no longer found in Test.
- A fix made in Review is pushed before CI proves it. A failing one returns to
  Build, and the commit stays on the branch.
