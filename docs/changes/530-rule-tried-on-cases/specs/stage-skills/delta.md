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
  finding on that rule that was not dismissed or accepted, every case it had right before,
  and new ones meant to break it
- **AND** the final review task does this for a change with a change folder, and Build
  itself for one without
- **AND** a case with a wrong outcome leads to the rule being written anew, not to an
  exception for that case
- **AND** every case stands in the `## Build: deviation` comment, with its outcome by the
  words and whether that is right
- **AND** after the third try of all the cases in which one is wrong, `/gimli:build` stops
  without a push and names the case

**Verified by:** [fixture #535](https://github.com/schalkje/Gimli/issues/535#issuecomment-8303719166): Build rewrote the rule, tried it on 12 cases and listed them in the comment; one case showed a wrong outcome, and the rule was written anew before the push. A change without a change folder; the path of the final review task is held by text checks.

#### Scenario SKILL-16.2: The record is there

- **GIVEN** such a return, and a line `Safe rule without exceptions:` or `Rule with
  exceptions:` with a reason, and a line `Cases tried:` with a number above 0
- **AND** each of them in the deviation file, or in a `## Build: deviation` record posted
  since that return
- **WHEN** `scripts/gap-record.sh <issue> <file>` runs
- **THEN** it exits 0

#### Scenario SKILL-16.3: The record is missing

- **GIVEN** such a return, one of these lines in neither of these places, and a marked line
  that no `No rule rewritten:` line there repeats
- **WHEN** `scripts/gap-record.sh <issue> [<file>]` runs
- **THEN** it exits 1 and names each line that is missing
- **AND** `/gimli:build` does the missing work and does not push before the script exits 0,
  without a question to the owner
- **AND** when that work cannot be done, `/gimli:build` stops without a push and posts
  `## Build: incomplete`
- **AND** for a finding with the mark that a person dropped since that return, or whose line
  only looks like the mark, no rule is rewritten: a line `No rule rewritten:` in the
  deviation text says why and names a dropped finding after `dropped by`, also when the
  script asks for nothing; one that repeats the whole marked line clears that line and no other; with every marked line cleared the script exits 0
- **AND** `/gimli:review` dismisses a finding that such a line names after `dropped by`, unless the
  code it is about changed since

#### Scenario SKILL-16.4: No gap

- **GIVEN** an issue that Review never returned since its last move to Test, or whose returns
  since then mark no gap, or mark one only in a finding that Review dismissed, accepted, left
  open or fixed
- **AND** a move counts as a return from Review, or as a move to Test, also when the issue
  carried more than one stage label before it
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
