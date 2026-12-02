# Tasks: trace.sh skips and headings in any case

Part of the [change folder for #71](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd). Each task is routed by its
Kind and Complexity ([task routing spec](../../specs/task-routing/spec.md)).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1 | The spec |
| B | T2, T3, T4 | Test design, the script and its test |
| C | T5 | The scripts README and #68's Covers fields |
| D | T6 | Review |

T1 is the contract: every other stream depends on the spec it writes.

### T1: Apply the traceability delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/traceability/spec.md`
- **Covers:** TRACE-1.7, TRACE-1.8
- **Status:** done

Apply [the delta](specs/traceability/delta.md) to the living spec: replace
the heading sentence of TRACE-1 and the GIVEN line of TRACE-1.7. Under
TRACE-1.8, add the paragraph `**Verified by:** not yet: trace_test.sh
checks this only where a locale puts a before B in the glob; elsewhere its
checks print skip lines or name no scenario.` (design decision 2; the
words after "glob" were changed in Review round 2).

### T2: Design the tests

- **Stream:** B
- **Depends on:** T1
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/71-trace-skips/test-design.md`
- **Covers:** TRACE-1.7, TRACE-1.8, TRACE-2.3
- **Status:** done

Write the cases in the [template](../_template/test-design.md)'s form,
reusing the fixture notation of #65's and #68's test designs by link. For
TRACE-1.7, cover `SCENARIOCAP-1.2:` and `scenarioCAP-1.2:` reported,
`Scenariobased` prose, and `Scenario-based` still reported; #68's cases a
to h stand. For TRACE-1.8, which the delta leaves alone but whose checks
change, cover the skip lines of a and b without a locale, the picker check
without the TRACE-1.8 ID, and case d's skip and its fake calling the real
`sort` (design decisions 2 and 3). Say how Test forces each skip:
`pick_locale` finding nothing, and `command -p sort` failing. Name the
trial break.

### T3: Report headings glued to scenario in any case

- **Stream:** B
- **Depends on:** T1, T2
- **Kind:** implement
- **Complexity:** low
- **Owns:** `scripts/trace.sh`
- **Covers:** TRACE-1.7
- **Status:** done

Replace the malformed-heading test in the awk with design decision 1's rule,
and state the rule in the header comment in the spec's words. POSIX shell
and awk as now; no `gh`, no network.

### T4: Test the headings and the skips

- **Stream:** B
- **Depends on:** T2, T3
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/trace_test.sh`
- **Covers:** TRACE-1.7, TRACE-1.8, TRACE-2.3
- **Status:** done

Implement the cases in `test-design.md`: the new 1.7 cases; `skip
TRACE-1.8:` lines for a and b when `LOC` is empty; the picker check
relabelled `locale picker: c, ...`; case d skipped where
`(command -p sort < /dev/null)` fails, and otherwise a fake that runs the
`sort` found with `command -p -v sort` before `PATH` changes. Update the header
to name this folder's test design. Run each new 1.7 check against `main`'s
`trace.sh` (`git show origin/main:scripts/trace.sh`) and report which fail
there.

### T5: Update the scripts README and #68's Covers fields

- **Stream:** C
- **Depends on:** T1
- **Kind:** docs
- **Complexity:** low
- **Owns:** `scripts/README.md`, `docs/changes/68-traceability-gaps/tasks.md`
- **Covers:** none
- **Status:** done

In the `trace.sh` section of `scripts/README.md`, state the heading rule in
the words of TRACE-1. In #68's `tasks.md`, make the Covers fields of T1 to
T4 `TRACE-1.7, TRACE-1.8, TRACE-3.1, TRACE-3.4, TRACE-5.5, TRACE-5.6`, and
end each of those tasks' text with `TRACE-5.6 was added in Review.` (design
decision 4). Change nothing else in #68's folder.

### T6: Review the change

- **Stream:** D
- **Depends on:** T1, T2, T3, T4, T5
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** none
- **Status:** done

Run `sh scripts/trace.sh`: it must exit 0, with TRACE-1.7 and TRACE-1.8
`tested`. Run `sh scripts/tests/trace_test.sh`,
`sh scripts/tests/route_test.sh` and the forced-skip runs from
`test-design.md`. Check that the spec, the delta, the `trace.sh` header,
`scripts/README.md` and `test-design.md` state the heading rule in the same
words, that every document in "Where it lands" changed, and that links
resolve. Report each finding with file and line.
