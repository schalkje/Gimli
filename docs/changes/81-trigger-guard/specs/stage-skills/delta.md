# Delta: stage-skills

Part of the [change folder for #81](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement SKILL-10: No accidental trigger

No stage skill SHALL write to GitHub anything that contains the at-sign
followed by the word claude, the text that starts the `claude.yml` workflow,
unless the user asked in that session for a deliberate invocation. The rule
is stated once, in the shared preamble.

#### Scenario SKILL-10.1: A stage skill writes to GitHub

- **WHEN** any stage skill writes a comment, a stage or risk note, a commit
  message, or an issue or pull request body
- **THEN** it first checks the text for the at-sign followed by `claude`, in
  any case, and rewrites it on a hit
- **AND** none of those writes contains that text
- **AND** no `claude.yml` run in the change's window gets past the job's
  `if:` because of them

**Verified by:** not yet: the runs of this change (#81 and its pull request)
are the first evidence; Evidence links them.

#### Scenario SKILL-10.2: The rule in one place

- **WHEN** `scripts/tests/skills_test.sh` runs
- **THEN** the preamble has a section headed `No accidental trigger`
- **AND** no file under `.claude/skills` contains the at-sign followed by
  `claude`, in any case

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
