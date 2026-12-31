# Delta: stage-skills

Part of the [change folder for #492](../../design.md). Changes the
[stage-skills spec](../../../../specs/stage-skills/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

#### Scenario SKILL-5.4: A tier raised on the pull request

- **GIVEN** a pull request whose `risk:*` label is higher than the issue's and than the
  score of the diff
- **WHEN** `/gimli:assess <issue>` runs
- **THEN** it keeps the pull request's tier, also where SKILL-5.1 or SKILL-5.3 asks for the
  tier set at Plan
- **AND** records the lower score as a proposal for the owner

**Verified by:** not yet: no pull request has been raised above its score before Assess.

### Requirement SKILL-15: The short path

A `risk:low` change whose every file qualifies as documentation SHALL take the
short path: a brief plan, and one `## Short path` record on the pull request for
Test, Evidence and Assess. `scripts/short-path.sh` SHALL decide which files qualify,
and in doubt the full path applies. An AI review, green checks, the check for open
objections and the merge check stay as on the full path. Where SKILL-1, SKILL-3, SKILL-4,
SKILL-5 or SKILL-7 asks for a `## Test` comment, a filled section of the pull request
body or a hand-on to Evidence or Assess, this requirement goes first on the short path:
the record stands in for them.

#### Scenario SKILL-15.1: Which files qualify

- **WHEN** `scripts/short-path.sh` judges a list of changed files
- **THEN** it exits 0 only when each is `README.md` in the top folder or a regular `.md`
  file under `docs/`, outside the folders and names that `scripts/README.md` lists as
  left out
- **AND** otherwise it exits 1 and names the first file that does not qualify, and why
- **AND** both names of a renamed file and the name of a deleted one count

#### Scenario SKILL-15.2: In doubt the full path

- **WHEN** the list is empty, a name is escaped, a file is a link or executable, or the
  diff cannot be read
- **THEN** `scripts/short-path.sh` does not exit 0

#### Scenario SKILL-15.3: A brief plan

- **GIVEN** an issue whose planned files qualify and whose tier is Low
- **WHEN** `/gimli:plan <issue>` posts the plan
- **THEN** the plan has a line starting `Short path:`, the steps, the Tests table and
  the tier with its reason, and no table of dimensions

**Verified by:** [trial of #492](../../evidence/trial.md): the plan on #494, written by following the text of the skill, has the brief form.

#### Scenario SKILL-15.4: One record for Test, Evidence and Assess

- **GIVEN** a `risk:low` issue at `stage:test` whose diff qualifies and scores Low, with
  every test command covered by green CI
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it posts one `## Short path` record with the head, each command and check, the
  evidence per criterion, the documents changed and the risk score
- **AND** it posts no `## Test` comment, links the record from the pull request body,
  marks the pull request ready, labels it `risk:low`, and moves the issue through
  `stage:evidence` and `stage:assess` to `stage:review`

**Verified by:** [trial of #492](../../evidence/trial.md): an unattended run on #494 posted one record on #495 and moved the issue to `stage:review`.

#### Scenario SKILL-15.5: A score above Low

- **GIVEN** a change whose files qualify and whose diff scores above Low
- **WHEN** `/gimli:test <issue>` runs
- **THEN** it takes the full path and posts no `## Short path` record

**Verified by:** not yet: no change has scored so.

#### Scenario SKILL-15.6: The change no longer qualifies

- **GIVEN** a pull request with a `## Short path` record and no newer `## Test` record
- **WHEN** a file whose name is outside the rule is in its diff, or its tier or the issue's
  is above Low
- **THEN** `scripts/merge-check.sh` prints a line starting `- Short path:` with the file or
  the tier, and does not exit 0

#### Scenario SKILL-15.7: The full path was done after all

- **GIVEN** a pull request with a `## Short path` record and a newer `## Test` record
- **WHEN** `scripts/merge-check.sh` runs
- **THEN** it prints `met: Short path`, whatever the files and the tier

#### Scenario SKILL-15.8: Review sends it back to Test

- **GIVEN** the change of SKILL-15.6, or one with a link or an executable file, which the
  names do not show, at `stage:review`
- **WHEN** `/gimli:review <issue>` starts or is about to finish
- **THEN** it moves the issue to `stage:test` with a note that names the file or the tier,
  and hands on to `/gimli:test`

**Verified by:** not yet: no change has left the short path in Review.

#### Scenario SKILL-15.9: CI runs the tests that read documents

- **WHEN** the job `trace` of `.github/workflows/ci.yml` runs for a pull request whose files
  qualify
- **THEN** it runs `scripts/trace.sh --documents`, on each system the job runs on
- **AND** for any other pull request, a push, or a diff it cannot read, it runs
  `scripts/trace.sh`

#### Scenario SKILL-15.10: A test that reads documents unmarked

- **GIVEN** a test file without the line `# trace: reads documents` that needs a document that
  qualifies
- **WHEN** the full CI run on Linux runs the unmarked tests with those documents removed
- **THEN** the job fails and names the test file

#### Scenario SKILL-15.11: A partial run proves the command

- **GIVEN** a pull request whose files qualify, and a CI job that ran `trace.sh --documents`
  on its head commit
- **WHEN** `/gimli:test` or `/gimli:review` asks whether CI covers `scripts/trace.sh`
- **THEN** it counts as covered, and nothing runs locally

**Verified by:** [trial of #492](../../evidence/trial.md): Test and Review of #494 counted the partial run in CI, and ran nothing locally.

#### Scenario SKILL-15.12: A raise during the run

- **GIVEN** a short path run of `/gimli:test` that has written its record
- **WHEN** the tier of the issue or the pull request is above Low just before the label is
  set
- **THEN** it leaves that tier as it is and takes the full path

**Verified by:** not yet: no tier has been raised during a short path run.

## MODIFIED

#### Scenario SKILL-7.4: The round cap

- **GIVEN** important findings left after the last round the tier allows:
  two rounds for `risk:low` (a full review and a pass over the fixes), three
  for `risk:medium`, five for `risk:high` and `risk:critical`
- **WHEN** `/gimli:review <issue>` runs
- **THEN** it creates one follow-up issue from the work item template
  listing them, or uses the open one that an earlier Review of the pull
  request made for the findings that one holds or can still take
- **AND** its `## AI review` comment records them as moved to that issue,
  with its link

## REMOVED

None.

## Retired by this change

None.
