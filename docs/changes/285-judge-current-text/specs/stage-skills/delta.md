# Delta: stage-skills

Part of the [change folder for #285](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-8.16: An edited record is judged by its current text

- **GIVEN** a pull request that `/gimli:merge` may merge unattended, and a skill's
  own comment on it that was edited, which quotes a settled objection, or from
  which a person removed their objection
- **WHEN** `/gimli:merge <issue>` runs
- **THEN** neither the quote nor the removed words hold the merge
- **AND** a person's words that object and are still in the comment do, whether
  they were there from the start or came with an edit
- **AND** when GitHub no longer has the first text of the comment, all of it is in
  doubt: what objects or asks for something in it holds the merge

**Verified by:** fixture runs of `/gimli:merge`: a quote of a settled objection ([PR #343](https://github.com/schalkje/Gimli/pull/343)) and a removed objection ([PR #347](https://github.com/schalkje/Gimli/pull/347)) did not hold the merge; an objection added beside such a quote did ([comment](https://github.com/schalkje/Gimli/pull/346#issuecomment-8149415752)) (record in `docs/changes/285-judge-current-text/fixtures.md`).

#### Scenario SKILL-14.8: One rule for an edited record

- **GIVEN** a request that someone with a role wrote in a comment under a skill's
  heading, still in its current text after an edit
- **WHEN** `/gimli:build <issue>` runs again
- **THEN** it does the request, by the same rule, in the shared preamble, that
  Merge and Review use
- **AND** when GitHub no longer has the first text of the comment, it asks about the
  request, or names it in the report of a non-interactive run, instead of doing it

**Verified by:** [fixture PR #349](https://github.com/schalkje/Gimli/pull/349): `/gimli:build` did the request that was still in the edited record and not the removed one ([deviation](https://github.com/schalkje/Gimli/issues/348#issuecomment-8149361653); record in `docs/changes/285-judge-current-text/fixtures.md`).

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
