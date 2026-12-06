# Delta: task-routing

Part of the [change folder for #75](../../design.md). Changes the
[task-routing spec](../../../../specs/task-routing/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

### Requirement ROUTE-3: Delegate the tasks of a change folder

#### Scenario ROUTE-3.4: Process left running

- **GIVEN** an agent with Bash has finished a task
- **WHEN** Build checks the agent's work
- **THEN** Build checks that every PID in the report's `Processes started:`
  line is no longer running
- **AND** a PID still running under the reported command is stopped by its
  process tree and recorded as a deviation, or, if Build cannot stop it,
  named to the owner with its PID and command
- **AND** a PID running under another command is left alone, since the
  number may have been reused, and recorded as a deviation
- **AND** a report without a `Processes started:` line is recorded as a
  deviation
- **AND** Build stops no process by image name and none outside that PID's
  process tree

**Verified by:** not yet: no Build run has had an agent leave a process running.

## MODIFIED

None.

## REMOVED

None.

## Retired by this change

None.
