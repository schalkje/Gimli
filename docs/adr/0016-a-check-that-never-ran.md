# 0016. A check that never ran does not hold a change

Part of the [architecture decision records](README.md).

- **Status:** Accepted
- **Date:** 2026-12-28
- **Issue:** #375

## Context

GitHub often has no macOS machine for a job. The job is cancelled after 15
minutes without having run a step, and again after its one re-run. On
2026-12-28 that held #316, #358, #341, #378 and #379, each with Linux and
Windows green. They merged only because the owner decided it for them.

## Decision

A check **never ran** when all of this holds:

- its job was cancelled before any step ran, and its run was already re-run once
  on this head commit;
- no other check but `review` failed, is pending, or was cancelled in another
  way;
- every other job of its run but `review` passed, and there is at least one: a
  job that needs the cancelled one is skipped, and a pass elsewhere says nothing
  about this run.

[`scripts/ci.sh never-ran <pr>`](../../scripts/README.md#cish) decides it.
Anything else is a no, and a failed read is never a yes.

| Stage | With a check that never ran |
|---|---|
| Test, Review | Goes on, and names it in `## Test` and `## AI review`. A test command that only such a job runs is run locally. |
| Evidence | Names it under Known limitations. |
| Merge at low and medium | Merges without a question. |
| Merge at high, or with an ADR | Asks the owner, as always, and names the check in the question. |
| Merge at critical | Never merges, as always. |

After the merge, Merge writes in the `Stage: merge → close` note which check
never ran and links CI's run on the merge commit, whose result is still open.
When that run cannot be found, the note says that the result is missing.

The owner chose the tiers, low and medium, in Plan.

## Considered options

- **Keep waiting for the owner.** Rejected: green changes stay held for a
  machine that does not come.
- **Merge without the result at `risk:low` only.** Rejected by the owner, who
  chose low and medium.
- **An exception by system name, such as macOS.** Rejected: a job that ran and
  failed, or that never got its re-run, always holds the change, whatever its
  system.
- **Wait for the result after the merge.** Rejected: it can take hours, and
  Merge would hold a session for it. The note links the run instead, and GitHub
  reports a failed run on the base branch.
- **Go on when a job never ran after its re-run and another check passed.**
  Chosen.

## Consequences

- A project whose CI always skips a job in the same run still waits for the
  owner. The rule is stricter than it needs to be there, and lets nothing
  unseen through.
- A missing machine no longer stops a change at `risk:low` or `risk:medium`.
- A change can merge without a result that Gimli required until now. A fault
  that shows only on the missing system can reach the base branch, and is found
  there only when the run on the base branch gets a machine.
- A project whose CI does not run on a push to the base has no run to link, so
  the result stays missing.
- Where a test command runs only in the job that never ran, a local run proves
  it on the local system alone.
