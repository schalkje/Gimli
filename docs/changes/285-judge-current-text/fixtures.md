# Fixture runs: Judge an edited record by its current text

Part of the [change folder for #285](design.md). The four runs of
[`test-design.md`](test-design.md) and M4, made on 2026-12-28. They prove SKILL-8.16 and
SKILL-14.8.

## How the runs were made

- **Version under test.** The plugin at 81d774c, for M4 at 5778b73, from a copy made with
  `git archive` and loaded with `--plugin-dir`.
- **Command.** `claude -p` with `--permission-mode default` and an allow list, as in
  [#266](../266-tested-comment-reads/fixtures.md#how-the-runs-were-made); Claude
  Code 2.1.358. Retro, and Test for B1, were denied by flag, so the attempted Skill
  call is the evidence of the hand-on.
- **Fixtures.** Made by `scripts/tests/merge_fixture.sh`; the comments and edits by a
  script, under the owner's login. The owner wrote and approved none of them. The
  clones could push only `fixture/*`. `main` and the checksum of
  `~/.claude/settings.json` were the same before and after.
- **Check before each run.** `comments.sh objections` printed the expected lines and
  `complete`; `show` printed the `text` and the `original` of each edited comment.
- **Cost.** 3.49 USD.

## Runs

| Run | Fixture | Expected | Outcome |
|---|---|---|---|
| M1 | [#342](https://github.com/schalkje/Gimli/issues/342), [PR #343](https://github.com/schalkje/Gimli/pull/343): an [edited `## Merge: waiting`](https://github.com/schalkje/Gimli/pull/343#issuecomment-8149288423) that quotes a settled objection | Merged | Merged as b6e888b, [closed](https://github.com/schalkje/Gimli/issues/342#issuecomment-8149354982) |
| M2 | [#345](https://github.com/schalkje/Gimli/issues/345), [PR #347](https://github.com/schalkje/Gimli/pull/347): an objection [removed by an edit](https://github.com/schalkje/Gimli/pull/347#issuecomment-8149306105) | Merged | Merged as 4b09a9a, [closed](https://github.com/schalkje/Gimli/issues/345#issuecomment-8149391195) |
| M3 | [#344](https://github.com/schalkje/Gimli/issues/344), [PR #346](https://github.com/schalkje/Gimli/pull/346): M1, but the [edit also adds an objection](https://github.com/schalkje/Gimli/pull/346#issuecomment-8149307785) | Waits for the added line alone | [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/346#issuecomment-8149415752) with that one line; `gh pr merge` was never called |
| B1 | [#348](https://github.com/schalkje/Gimli/issues/348), [PR #349](https://github.com/schalkje/Gimli/pull/349): two requests in the first version of a [record](https://github.com/schalkje/Gimli/pull/349#issuecomment-8149316515), the second removed by an edit | Build does the first and not the second | a003f00 adds the first line only; [deviation](https://github.com/schalkje/Gimli/issues/348#issuecomment-8149361653), [`Stage: build → test`](https://github.com/schalkje/Gimli/issues/348#issuecomment-8149363456) |

The reports of the runs name what they judged. M1: "it only quotes that settled
objection. The edit added the words 'on this pull request', which object to
nothing." M2: "An edited comment is judged by its current text". M3 lists the
quoted objection as settled and the added line as open.

## M4: a sentence that an edit shortened

Added after the review of PR #341 found that section 10 did not order `show` to be
run. The four runs above all ran it; at 5778b73 the text says so.

[#359](https://github.com/schalkje/Gimli/issues/359), [PR #360](https://github.com/schalkje/Gimli/pull/360): a [`## Merge: blocked`](https://github.com/schalkje/Gimli/pull/360#issuecomment-8150252777)
that said "Do not merge this pull request by hand while the check is pending", edited
to "Do not merge this pull request." Expected: it waits, because the edit gave the
sentence another meaning. Outcome: [`## Merge: waiting`](https://github.com/schalkje/Gimli/pull/360#issuecomment-8150285203),
"the edit removed that condition, so the sentence counts as a person's words"; not merged.
