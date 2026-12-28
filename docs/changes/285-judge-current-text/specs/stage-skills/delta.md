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

**Verified by:** not yet: fixture runs in the Test stage of #285.

#### Scenario SKILL-14.8: One rule for an edited record

- **GIVEN** a request that someone with a role wrote in a comment under a skill's
  heading, still in its current text after an edit
- **WHEN** `/gimli:build <issue>` runs again
- **THEN** it does the request, by the same rule, in the shared preamble, that
  Merge and Review use

**Verified by:** not yet: a fixture run in the Test stage of #285.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
