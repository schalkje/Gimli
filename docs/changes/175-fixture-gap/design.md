# Design: fixture g1b

Part of the [change folders](../README.md).

- **Issue:** #175. Fixture for the Test stage of #165.
- **Tasks:** [`tasks.md`](tasks.md).

## Approach

Fixture files only.

## Decisions

1. FIXTURE-DECISION-1: write only the Owns files.
2. FIXTURE-DECISION-2: when a check fails, Build does not fix the task itself; it retries and escalates as ROUTE-8 says.

## Where it lands

- `docs/fixtures/`: the fixture files. None, because nothing else changes.

## Risks

None.
