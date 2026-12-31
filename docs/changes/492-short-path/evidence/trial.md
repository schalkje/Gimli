# The trial of the short path

On 2026-12-31, with the skills and scripts of commit `0c93d56` of `feature/short-path`.
Issue [#494](https://github.com/schalkje/Gimli/issues/494) and pull request
[#495](https://github.com/schalkje/Gimli/pull/495) added one sentence to
`docs/installing.md`. Their base was `fixture/short-path`: this change's branch plus one
commit that made `ci.yml` run for that base. Nothing was merged; both are closed and the
branches are deleted.

The trial covers commit `0c93d56`; since then the rule for the files became stricter, but
`docs/installing.md` still qualifies and nothing below changes, and a run of `/gimli:test`
that goes on after a stop now writes a new record.

**How it ran.** Build called Refine and Plan by hand, by the text of the two skills, with
the issue and the plan written beforehand. From Build to Review it was one unattended
`claude -p "/gimli:build 494"`, whose skills handed on to each other. It was not allowed
to merge.

## Times

Beside [#490](https://github.com/schalkje/Gimli/issues/490), a documentation-only change
on the full path. Times are UTC, from the `Stage:` comments.

| Until | #490, full path | #494, short path |
|---|---|---|
| Issue made | 07:40:39 | 10:27:56 |
| Plan done | 07:41:02 | 10:28:17 |
| Build done | 07:41:47 | 10:29:34 |
| Test done | 07:56:14 | 10:32:28 |
| Evidence done | 07:56:57 | 10:32:32 |
| Assess done | 07:57:11 | 10:32:38 |
| Review done, at `stage:merge` | 07:58:22 | 10:34:11 |
| **In all** | **17 min 43 s** | **6 min 15 s** |

One run of each, on different sentences, so the seconds say little. Nearly all of the gain is in
Test, which waits for CI: 14 min 27 s against 2 min 54 s.

## What it showed

- **A brief plan** (SKILL-15.3): [the plan](https://github.com/schalkje/Gimli/issues/494#issuecomment-8251389657).
- **One record** (SKILL-15.4): [the `## Short path` record](https://github.com/schalkje/Gimli/pull/495#issuecomment-8251468161).
  There is no `## Test` comment, six sections of the body link the record, and the three
  stage moves from Test to Review took ten seconds.
- **The tests that read documents** (AC4, SKILL-15.11): in
  [the CI run](https://github.com/schalkje/Gimli/actions/runs/52948270741) both systems
  printed `short: 1 documents` and ran `plugin_test.sh` and `protect_tags_test.sh`. The
  tests took 3 s on Linux and 18 s on Windows. 89 scenarios were `not-run`, none was
  uncovered or failing. The record counts that run as `scripts/trace.sh`, and nothing ran
  locally.
- **The merge check** accepted the pull request at `c79edd8`: every criterion met,
  `met: Short path` included, exit 0.
- **A script afterwards** (AC5, SKILL-15.6): commit `cf24c83` added
  `scripts/trial-492.sh`. The merge check then exited 1, with this line among others:

  ```text
  - Short path: scripts/trial-492.sh: not an .md file
  ```

## Not shown

No run has scored a qualifying diff above Low (SKILL-15.5), nor has Review sent a change
back to Test (SKILL-15.8).
