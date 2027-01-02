# AI review

Part of the [Gimli documentation](../README.md#documentation).

Every change gets an AI review in the Review stage of the lifecycle
(`lifecycle.md`, [8. Review](lifecycle.md#8-review)). That stage says when a
review counts and how its findings are resolved. This document describes the
tooling that produces the review: the GitHub workflows, the local fallback,
and how to ask Claude on a pull request. What the workflows load and how
their dependencies are pinned is in
[`workflow-dependencies.md`](workflow-dependencies.md).

## The review workflow

The AI review is `.github/workflows/claude-code-review.yml`. It runs the
`code-review` plugin on GitHub when a pull request is marked ready, skips
drafts, and posts its findings as inline comments, or one summary comment when
it finds none, as the Claude GitHub App. Later pushes start the workflow again,
but the plugin reviews a pull request only once: it skips any pull request that
already has a Claude comment, and may post nothing on one it judges trivial
(see below). The plugin is a copy vendored in
`vendor/claude-plugins/` and the workflow's actions are pinned to commit SHAs,
so an upstream change reaches the review only through a pull request here,
except what the pinned action downloads at run time.
What the review loads from `main` and from the pull request under review, and
the limits, are in `workflow-dependencies.md`, section "What the review
loads". The review is independent of the authoring session's context but not
of its model provider; a reviewer from another provider is tracked in #1.

## Behaviour worth knowing

- **Local review.** `/code-review <pr>` is also the fallback when Actions is
  unavailable. It does not skip reviewed pull requests; it prints its
  findings, or posts them with `--comment`; give it `--include-nits` to see the
  nits too. Do not delete the workflow's
  comments to force a re-run: they are the review threads Review resolves.
  `/gimli:review` calls it with `--include-nits --max-findings all`, which needs
  Claude Code 2.1.339 or later. `code-review` leaves nits out on newer models
  unless asked, and a limit on findings could cut an important one.
  A round on the whole diff does not ask for findings on code from before the
  change. In every round, a finding is judged by the skill's own words, whatever
  severity it came with and however old the code is
  ([SKILL-7.20](specs/stage-skills/spec.md#scenario-skill-720-the-local-review-finds-only-a-nit)).
  A later round reads only the commits since the previous round. It asks for
  findings on older code too, with `--include-pre-existing`, since a gap in a
  fix can sit there. Review also looks for the other places of a fixed rule
  itself, and one that is still wrong always counts. Of the local review's
  findings, these count: a fault that these commits caused, triggered or made
  worse, wherever it stands; a fault that the pull request brought, on a line
  they changed; and a gap in an earlier fix, wherever it stands. Review
  dismisses any other, with the reason that it is not about these commits
  ([SKILL-7.21](specs/stage-skills/spec.md#scenario-skill-721-a-later-round-reads-only-the-new-commits)).
  A review that the workflow posts after the last push reads the whole pull
  request, so all its findings count and no search is added.
  The round that `risk:medium` and above add after the workflow's review reads
  the whole diff
  ([SKILL-7.14](specs/stage-skills/spec.md#scenario-skill-714-a-clean-workflow-review-at-high-risk),
  [SKILL-7.17](specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk)).
  In an interactive session `--max-findings all` stays in force for your own
  `/code-review` too: `--max-findings default` ends that.
- **Trivial pull requests.** The plugin may finish without posting anything
  on a pull request it judges trivial. In the #28 verification, the
  ready-for-review run on a one-line HTML comment change ended after 2 turns
  with no comment
  ([run 40578896724](https://github.com/schalkje/Gimli/actions/runs/40578896724)).
  When the plugin reviews and finds nothing it posts a "No issues found"
  summary, so no Claude comment after the head commit means the review
  skipped: run `/code-review <pr>`.
- **Held runs after `claude.yml` commits.** A commit pushed by the
  `claude.yml` workflow starts a review run that GitHub holds as
  `action_required`, with actor `github-actions[bot]`, under the repository's
  `first_time_contributors` approval policy. This was observed once, in the
  #28 verification, and not tested beyond it:
  [run 40579775116](https://github.com/schalkje/Gimli/actions/runs/40579775116)
  was held with no jobs until its pull request was closed, and now shows as
  failed for that reason. Do not approve such a run: the pull
  request already has a Claude comment, the reply to the mention, so the
  plugin would skip it. Run `/code-review <pr>` instead.
- **Asking Claude.** A comment containing `@claude` from the owner, a member,
  or a collaborator starts `.github/workflows/claude.yml`; a mention from
  anyone else starts no job. The action then acts only for users with write
  access, so a read-only collaborator is refused. It answers questions and can
  commit a requested fix to the pull request's branch. Claude reads the whole
  thread, including text from people who cannot trigger it, so check whose
  text is in the thread before asking. By default the action
  pushes only to that branch and does not merge or approve. The ruleset on
  `main` stops its token from pushing there, but nothing stops it from pushing
  to the pull request's branch or merging: the Claude app's token can write
  code and workflows. Its commits are subject to the rule above.
- **Workflow changes.** The action only runs a workflow file identical to the
  copy on `main`, so a pull request that changes `claude-code-review.yml` is
  not reviewed by it; review such a pull request with `/code-review <pr>`.
  `/gimli:review` does so at once, without waiting for the workflow, and names
  the file as the reason in its `## AI review` comment
  ([SKILL-7.10](specs/stage-skills/spec.md#scenario-skill-710-the-change-edits-the-review-workflow)).
  The workflow loads the plugin from `main`, so a pull request that changes
  the vendored plugin is reviewed by the previous copy; the new one takes
  effect after the merge.
- **Forks.** Pull requests from forks are skipped, because GitHub withholds
  the secret from them; review them with `/code-review <pr>`. For the same
  reason `claude.yml` fails on reviews and review comments of a fork pull
  request; ask in a plain pull request comment instead.
- **Mentions.** Any comment from the owner, a member, or a collaborator that
  contains the at-sign followed by `claude` starts `claude.yml`, even inside
  backticks or a longer word, and including a `## AI review` comment: the
  job's `if:` matches a plain substring. The action then replies only to a
  mention preceded by whitespace or the start of a line. A mention in backticks still runs the job,
  which checks out and exits without replying, and the run concludes
  `success`, not `skipped`; a bare one makes Claude reply. Skills and scripts never
  write the text except for a deliberate invocation the user asked for: the rule
  is section 6 of the skill preamble
  ([`skills/_shared/preamble.md`](../skills/_shared/preamble.md#6-no-accidental-trigger)),
  and [`scripts/stage.sh`](../scripts/README.md#stagesh) and
  `scripts/risk.sh` refuse a note with it
  ([STAGE-10](specs/stage-transitions/spec.md#requirement-stage-10-refuse-a-note-with-the-trigger-text)). When writing about the workflow
  in a comment, refer to it as "the `claude.yml` workflow" rather than writing
  the mention.

## A finding in a file that setup writes

`/gimli:setup` writes files into a repository, such as the workflows, which say so in
their first lines
([INSTALL-2](specs/installation/spec.md#requirement-install-2-setup-a-target-repository)).
A review there can find something wrong in one of them. A hand edit does not
help: the next run of setup writes the file again from Gimli's copy, and the fix
is gone. Fix it in Gimli, through an issue there, and take the fix in with a
later release
([installing guide](installing.md#pin-update-and-see-what-changed)).

The pull request under review need not wait for that: the owner can accept the
finding. When that is possible, and what a run without a person does, is in the
lifecycle, [8. Review](lifecycle.md#8-review).

## When the workflow's review does not count

`/gimli:review` uses the workflow's review only when it is present, complete and
current ([8. Review](lifecycle.md#8-review)). Otherwise it runs the local
review itself, and it does so in every round after the first. See SKILL-7 of
the stage skills spec
([`specs/stage-skills/spec.md`](specs/stage-skills/spec.md#requirement-skill-7-review)).

A workflow review that counts is not always enough. At `risk:medium`,
`risk:high` and `risk:critical` the workflow's review is followed by a local
review of the whole diff, also when it found nothing
([SKILL-7.14](specs/stage-skills/spec.md#scenario-skill-714-a-clean-workflow-review-at-high-risk),
[SKILL-7.17](specs/stage-skills/spec.md#scenario-skill-717-a-clean-workflow-review-at-medium-risk)).
The reason: on #226 the workflow found nothing in 2,470 added lines, and the
local review of the same commit found seven important problems. In Shifu the
workflow's review of 2,866 added lines took 49 seconds and found nothing, and
the local review of the same commit found two important problems. Only
`risk:low` can finish on the workflow's review alone.

### A failed run

When the review run fails, `/gimli:review` reads the failing log lines with
`gh run view <run-id> --log-failed` and names the cause in the `## AI review`
comment. The common failure is that the action stops with an error saying that
`ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN` is required. This happens when
the secret is missing, or exists but is empty, as in Shifu's first pull
request.

To fix it, create a token with `claude setup-token`, then set it with
`gh secret set CLAUDE_CODE_OAUTH_TOKEN` (paste the token when asked) in the
repository whose workflow failed, and re-run the job with
`gh run rerun <run-id>`. The steps in full are in
[give Claude access on GitHub](installing.md#give-claude-access-on-github). Until then
`/gimli:review` falls back to the local review, so Review is not blocked by the
failure.

