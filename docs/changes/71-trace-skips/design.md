# Design: trace.sh skips and headings in any case

Part of the [change folders](../README.md).

- **Issue:** #71, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #71, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [traceability](specs/traceability/delta.md).

## Approach

The fifth review round of PR #69 left four findings, collected in #71. One
changes what [`scripts/trace.sh`](../../../scripts/trace.sh) reports: a
heading such as `#### SCENARIOCAP-1.2:` is now malformed (decision 1). That
is TRACE-1 behaviour, so it has a delta. The other three change only
[`scripts/tests/trace_test.sh`](../../../scripts/tests/trace_test.sh) and
change-folder text. A check that cannot run prints a `skip` line, never an
`ok` line (decision 2). Case 1.8 d skips where its fake `sort` would be
used (decision 3). The Covers fields of #68's tasks become plain ID lists
(decision 4).

The cases go in this folder's `test-design.md`, which T2 writes. It reuses
the fixture notation and conventions of
[#65's](../65-traceability/test-design.md) and
[#68's](../68-traceability-gaps/test-design.md) test designs by link.

## Decisions

1. **One heading rule, read on the ninth character.** A heading is
   malformed when its text starts with `scenario` in any case and the
   character after those eight letters, in its own case, is not a
   lowercase letter or is missing. Two exceptions apply. A heading that
   starts exactly `#### Scenario <ID>:` is a scenario. A heading that
   starts with the word `scenarios` in any case, followed by a non-letter
   or the end, is prose. In awk this is
   `tolower(substr(h, 1, 8)) == "scenario" && substr(h, 9, 1) !~ /[a-z]/`
   and not `tolower(h) ~ /^scenarios([^a-z]|$)/`. It replaces the two
   checks from #68 decision 1 and reports everything they reported except
   `ScenarioS`, glued to the word `scenarios`, which is now prose
   (TRACE-1.7 n). It also reports `SCENARIOCAP-1.2:` and `scenarioCAP-1.2:` (decided in
   Refine). TRACE-1 states it once, and TRACE-1.7 names the new forms. The
   scenario describes the same behaviour, headings in another case, so it
   keeps its ID.
2. **A skipped check is never a pass.** This revises #68 decision 5. Where
   no locale puts `a` before `B` in the glob, cases 1.8 a and b print
   `skip TRACE-1.8: <case>, ...` instead of an `ok` line that says no
   locale was found. Case c checks the test's own locale picker, not
   `trace.sh`, so it is relabelled `locale picker: c, ...`, like the
   `trial-break:` lines, and `trace.sh` does not count it. TRACE-1.8 gets
   a `**Verified by:** not yet: ...` paragraph for a machine where none of
   its checks run. On every other machine a passing check takes precedence
   (TRACE-3), so it stays `tested`. A Verified by paragraph records
   coverage, not behaviour, so the paragraph needs no delta (#65 decision
   4).
3. **Case 1.8 d skips without a system sort.** Case 1.8 d puts a reversing
   fake `sort` first on `PATH`, to show that `trace.sh` does not use it.
   Where `(command -p sort < /dev/null)` fails, `trace.sh` falls back to the
   `sort` on `PATH` (#68 decision 4), so the fake is used by design. The
   case then prints `skip TRACE-1.8: d, ...`. Elsewhere the fake calls the
   system `sort`, the one `trace.sh` uses, whose path the test takes with
   `command -p -v sort` before it changes `PATH` (Build, from review task
   T6: `command -v sort` could find Windows' `sort.exe`). It counts for
   TRACE-1.8 only when run under a locale that globs a before B; without
   one it is labelled `system sort: d` (Review round 2). Where that path
   is not absolute, as a shell with a built-in `sort` can print, the case
   skips too, since a fake that runs a bare `sort` would run itself
   (Review round 1).
4. **Covers fields are plain ID lists.** T1 to T4 in #68's `tasks.md` read
   `..., TRACE-5.5, and TRACE-5.6 (added in Review)`. They become
   `TRACE-1.7, TRACE-1.8, TRACE-3.1, TRACE-3.4, TRACE-5.5, TRACE-5.6`, the
   form [`docs/changes/README.md`](../README.md#tasksmd) asks for. The note
   moves into each task's text. This is the only edit to #68's folder
   (decided in Refine). Decision 5 there is revised here, not rewritten
   there.
5. **No ADR.** The heading rule refines TRACE-1, and the skips are test
   output. Neither is a decision that
   [`docs/adr/README.md`](../../adr/README.md#when-to-write-an-adr) asks an
   ADR for.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/traceability/spec.md`: the TRACE-1 heading sentence and
  TRACE-1.7's GIVEN line, from the delta, and a not yet paragraph for
  TRACE-1.8.
- `scripts/trace.sh`: the heading check (decision 1) and its header comment.
- `scripts/tests/trace_test.sh`: the new 1.7 cases, the 1.8 skip lines, the
  relabelled picker check, case d's skip and fake, and its header.
- `scripts/README.md`: the `trace.sh` section states the heading rule in the
  spec's words.
- `docs/changes/68-traceability-gaps/tasks.md`: the Covers fields of T1 to
  T4 (decision 4).
- `docs/changes/README.md`: the index row for this folder.

## Risks

- **The new rule catches a prose heading.** A heading such as
  `#### SCENARIO PLANNING` is malformed, as it was before: `SCENARIO`
  followed by a space. New are an uppercase letter glued to `scenario` in
  any case, as in `SCENARIOCAP` or `scenarioCAP`, and no longer reported is
  `ScenarioS`.
  T6 checks that `sh scripts/trace.sh` still exits 0 on this repository's
  specs.
- **A skip hides a broken check.** A skip line shows in the output, and
  TRACE-1.8 drops to `not-yet` only where none of its checks ran. The trial
  break TB2 still shows that the byte-order check can fail, where a locale
  globs a before B; elsewhere it skips, since glob order is then byte order
  (Review round 3).
- **Case d's real sort.** `command -p -v sort` gives the system `sort`,
  the one `trace.sh` uses; on Git Bash that is `/usr/bin/sort`.
  The case runs only where `command -p sort` works, so there `trace.sh`
  never calls the fake.
