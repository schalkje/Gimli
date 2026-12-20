# Design: Setup ignores Build's worktrees and keeps CLAUDE.md's line endings

Part of the [change folders](../README.md).

- **Issue:** #185, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #185, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [installation](specs/installation/delta.md).

## Approach

Two small changes to [`scripts/setup.sh`](../../../scripts/setup.sh), both
left open by #183 (PR #184, Known limitations).

1. **A new `.gitignore` item**, after `CLAUDE.md` and before the ruleset.
   It writes `.claude/worktrees/` to the target's `.gitignore`. The report
   says:
   - `created` when there is no `.gitignore`;
   - `updated` when an existing one lacks the entry, which is appended and
     the rest kept;
   - `unchanged` when it already has the entry.
   Gimli's own `.gitignore` already holds this entry.
2. **`CLAUDE.md` written in the file's own line ending.** The block, and the
   blank line setup adds before a new block, are written with CRLF when the
   file's first line ends in CRLF, and with LF otherwise. The block is
   `unchanged` only when its lines match byte for byte in that ending, so a
   file v0.1.0 left with mixed line endings is repaired on the next run.

## Decisions

1. **`.gitignore`, not `.git/info/exclude`.** The entry has to reach every
   clone, and Gimli does the same for itself.
2. **What counts as the entry.** It is a line equal to one of
   `.claude/worktrees/`, `/.claude/worktrees/`, `.claude/worktrees` or
   `/.claude/worktrees`, with any CR removed. Broader rules, such as
   `.claude/`, are not recognised: setup reads the file's text and does not
   call `git check-ignore`, which would also read the user's global
   excludes, which a teammate may not share.
3. **Appending.** The entry goes at the end of the file, in the file's line
   ending. If the last line has no newline, one is added first. A new
   `.gitignore` holds only the entry, with LF.
4. **The line ending of `CLAUDE.md`** is the ending of its first line: CRLF
   if that line ends in CR, otherwise LF. A new `CLAUDE.md` gets LF, as
   today. When setup writes a CRLF file, every line of it ends in CRLF,
   including LF-only lines of the project's own, such as the blank line
   v0.1.0 wrote before its block (settled in Build, from T2).
5. **Repair.** Comparing the block in the file's own line ending, rather
   than with CR stripped, means a mixed file from v0.1.0 is reported
   `updated` once and then `unchanged`.
6. **Version 0.1.1.** `plugin.json` goes to `0.1.1`, so the owner can tag
   `v0.1.1` after the merge and Shifu (schalkje/shifu#25) can pin it.
   Cutting the tag stays the owner's call (`docs/releasing.md`).
   *Owner's decision: recommended.*

## Where it lands

This section is the plan's Documentation entry.

- `scripts/setup.sh`: the `.gitignore` item and the line endings; its header
  lists the new item.
- `docs/specs/installation/spec.md`: INSTALL-2 names the `.gitignore` entry.
  New scenarios INSTALL-2.6 (the `.gitignore` entry) and INSTALL-2.7 (a CRLF
  `CLAUDE.md`).
- `skills/setup/SKILL.md`: explains the `.gitignore` line.
- `docs/installing.md`: what setup writes now includes the `.gitignore`
  entry. The Known limitations of #183 no longer apply.
- `scripts/README.md`: the `setup.sh` section lists the `.gitignore` item.
- `.claude-plugin/plugin.json`: `version` 0.1.1 (decision 6).

## Risks

- **Another repository's `.gitignore` is changed.** Setup appends one line
  and never rewrites the file; INSTALL-2.6 checks that the rest is kept
  byte for byte.
- **The item list changes.** Every `setup_test.sh` case that expects the
  exact list of items, and fixture-style checks, gain one line. The test
  task updates them together with the new cases.
