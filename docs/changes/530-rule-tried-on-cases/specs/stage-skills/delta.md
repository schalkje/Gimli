# Delta: stage-skills

Part of the [change folder for #530](../../design.md). Changes the
[stage skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement SKILL-16: A rewritten rule is tried before Review

When Review returns a change for a gap in an earlier fix, `/gimli:build` SHALL try the
rewritten rule on cases and record that before it pushes.

#### Scenario SKILL-16.1: The rule is tried on cases

- **GIVEN** an issue that Review returned to Build with a finding marked as a gap in an
  earlier fix
- **WHEN** `/gimli:build <issue>` has written the rule anew
- **THEN** the words of the rule are applied literally to a list of cases: every earlier
  finding on that rule, every case it had right before, and new ones meant to break it
- **AND** the final review task does this for a change with a change folder, and Build
  itself for one without
- **AND** a case with a wrong outcome leads to the rule being written anew, not to an
  exception for that case

**Verified by:** not yet: a fixture run in the Test stage of #530.

#### Scenario SKILL-16.2: The record is there

- **GIVEN** such a return, and a deviation text with a line `Safe rule without exceptions:`
  or `Rule with exceptions:` and a line `Cases tried:` with a number
- **WHEN** `scripts/gap-record.sh <issue> <file>` runs
- **THEN** it exits 0

#### Scenario SKILL-16.3: The record is missing

- **GIVEN** such a return, and a deviation text that lacks one of these lines, or none
- **WHEN** `scripts/gap-record.sh <issue> [<file>]` runs
- **THEN** it exits 1 and names each line that is missing
- **AND** `/gimli:build` does the missing work and does not push before the script exits 0,
  without a question to the owner

#### Scenario SKILL-16.4: No gap

- **GIVEN** an issue that Review never returned, whose return marks no gap, or marks one only
  in a finding that Review dismissed, accepted, left open or fixed
- **WHEN** `scripts/gap-record.sh <issue> [<file>]` runs
- **THEN** it exits 0 and asks for nothing

#### Scenario SKILL-16.5: A failed read is no pass

- **GIVEN** records of the issue that cannot be read, or a deviation file that cannot be read
- **WHEN** `scripts/gap-record.sh <issue> <file>` runs
- **THEN** it exits with a status other than 0 and 1, and says what could not be read

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
