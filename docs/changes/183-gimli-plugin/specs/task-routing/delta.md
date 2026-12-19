# Delta: task-routing

Part of the [change folder for #183](../../design.md). Changes the
[task-routing spec](../../../../specs/task-routing/spec.md). The format is in
[`docs/changes/README.md`](../../../README.md#spec-deltas).

## ADDED

None.

## MODIFIED

A rename, not a change of behaviour, listed by substitution rather than
restated in full ([design decision 9](../../design.md#decisions)). In the
requirement text, the routing table's introduction, and the scenarios'
GIVEN, WHEN, THEN and AND lines of the IDs below:

- the agent name `gimli-<kind>` becomes `gimli:<kind>`, for example
  ROUTE-1.1's "it prints `gimli-implement opus high`" becomes "it prints
  `gimli:implement opus high`", and `gimli-*` agent becomes `gimli:*` agent;
- `.claude/agents/` becomes `agents/`;
- `/<stage>` naming a stage skill becomes `/gimli:<stage>`.

The `**Verified by:**` lines are not changed: they record runs under the old
names.

IDs: ROUTE-1 (introduction: the agent is `gimli:<kind>`), ROUTE-1.1 to
ROUTE-1.3, ROUTE-3.1, ROUTE-3.2, ROUTE-4.1, ROUTE-6.1, ROUTE-6.4, ROUTE-6.5,
ROUTE-7 and ROUTE-7.1 to ROUTE-7.4. T3 confirms the list with the same search
Plan used and adds any ID it finds, recording the addition in its commit.

## REMOVED

None.

## Retired by this change

None.
