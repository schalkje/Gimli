# Test design: trace.sh skips and headings in any case

Part of the [change folder for #71](design.md).

The cases `scripts/tests/trace_test.sh` (T4) must cover for
[`scripts/trace.sh`](../../../scripts/trace.sh) (T3). The file follows
[the template](../_template/test-design.md). The [spec delta](specs/traceability/delta.md)
modifies TRACE-1.7, so it has a section. TRACE-1.8 is left alone by the delta
but its checks change (design decisions 2 and 3), so it has a section too:
only what changes is listed. TRACE-2.3 gains one case, f, that the relabelling
relies on. Every case below is implemented by T4. The cases
of [#68's test design](../68-traceability-gaps/test-design.md) (1.7 a to h and
1.8 a to d) and of [#65's](../65-traceability/test-design.md) for every other
scenario stay as they are, except where this file says a case changes.

## Shared fixtures and conventions

The fixture notation (`spec a: CAP-1.1 VB ...`, `mkspec`, `mktest`, `mkcheck`,
`chk`, `check_err`, a fixture per case, `ok <label>` and `FAIL <label>` lines)
is in [#65's "Shared fixtures and conventions"](../65-traceability/test-design.md#shared-fixtures-and-conventions);
the `VB` and `then` notation, `pick_locale`, `loc_chk` and the `ok` line of
TRACE-1.8 are in [#68's](../68-traceability-gaps/test-design.md#shared-fixtures-and-conventions).
They hold here too. What this change adds:

**The heading rule (TRACE-1.7)**

- One rule, design decision 1, read on the ninth character of the heading
  text (the text after the `#`s and the spaces or tab). With `h` the text:
  malformed when `tolower(substr(h, 1, 8)) == "scenario"` and `substr(h, 9, 1)`
  is not a lowercase letter (a missing ninth character counts as not one),
  unless the line starts exactly `#### Scenario <ID>:` (a scenario) or `h`
  starts with the word `scenarios` in any case followed by a non-letter or the
  end (prose).
- So the ninth character is read in its own case: `SCENARIOCAP` and
  `scenarioCAP` are malformed (`C` is not lowercase), `Scenariobased` is prose
  (`b` is), and `Scenario2`, `Scenario_x` and `Scenario-based` are malformed
  (not letters). This settles what [#68](../68-traceability-gaps/test-design.md#left-open)
  left open about `Scenario2`.
- A malformed heading gives the same result as in #68's 1.7 cases: no line,
  `trace.sh: <file>:<line>: not a scenario heading: <line>` on standard error
  (the line as written, no `\r`), status 1. A prose heading gives no line, an
  empty standard error and no change to the status. The cases use the base
  fixture B of #68's 1.7 section (`spec a: CAP-1.1 VB not yet: r`, the line
  under test as line 13).

**Skip lines (TRACE-1.8)**

- A skip line is `echo "skip TRACE-1.8: <case>, <short name>: <reason>"`, as
  for TRACE-5.5 and 5.6: the word `skip`, one space, the label. It is not an
  `ok` or `FAIL` line, so `trace.sh` reads it as nothing and no check is
  counted: it does not change `PASS` or `FAIL`, the summary line or the exit
  status. A check that cannot run prints its skip line instead of its `ok`
  line, never both, and runs nothing.
- The skip of a and b is decided by the caller, from `LOC` being empty, not
  inside `t18a` or `loc_chk`. TB2, which calls `t18a`, skips too on a
  machine without a locale, with `skip trial-break: the byte order check
  fails on the glob order: no locale found in which the glob puts a before
  B`: there the glob order is the byte order, so its failing would show
  nothing (Review round 3).
- The skip of d is decided once, before the fixture, by
  `(command -p sort < /dev/null) > /dev/null 2>&1`: the same condition as
  `trace.sh`'s own (design decision 3). The case skips when it fails.
- The picker check, case c, is relabelled with the prefix `locale picker:`,
  like `trial-break:`: `ok   locale picker: c, the locale picker rejects C
  and POSIX`, and on failure `FAIL locale picker: c, the locale picker rejects
  C and POSIX: picked '<locale>'`. It names no scenario, so `trace.sh` does not
  count it for TRACE-1.8. It is still counted in `PASS` and `FAIL`, and a
  `FAIL` line still makes `trace.sh` report the file.
- With a locale the lines are the ones of #68's conventions:
  `ok   TRACE-1.8: a, B before a under <locale>` and
  `ok   TRACE-1.8: b, the first test file in byte order is the source under
  <locale>`. The fallback `ok` line of #68 ("no locale found ...; checked in
  the current locale") is gone.

**Forcing the skips for evidence (Test, AC2 and AC3)**

Neither skip happens on Git Bash, whose glob follows the locale (with dash,
as `sh` on Debian and Ubuntu, the glob is in byte order, so a and b skip
there for real), and a machine's locale and system
`sort` cannot be removed from inside a test on Git Bash (`command -p` ignores
`PATH`). So `trace_test.sh` reads two hook variables, each one line, named in
its header, both unset by default and acting only when set and non-empty:

- `TRACE_TEST_NO_LOCALE=1` makes the test pick its locale from the single
  candidate `no_such_locale.UTF-8` instead of the usual candidates. The real
  `pick_locale` runs and finds nothing (an absent locale falls back to `C` and
  is not picked), so `LOC` is empty and a and b skip. `pick_locale C POSIX`, case
  c, is not affected.
- `TRACE_TEST_NO_SYSTEM_SORT=1` makes the test treat the `command -p sort`
  probe as failed, so d skips. It does not change `trace.sh`'s own probe, so
  `trace.sh` still uses the system `sort`; the hook exercises the skip branch
  of the test only. A machine without a system `sort` (NixOS) takes the same
  branch for real.
- The hooks are part of the test, not of the normal run: with both unset,
  the test behaves as design decisions 2 and 3 say, and on a machine with a
  locale and a system `sort` it prints no skip line. Test forces the skips
  with these runs and shows their output in the evidence:
  - `TRACE_TEST_NO_LOCALE=1 sh scripts/tests/trace_test.sh`: the output holds
    exactly the two lines `skip TRACE-1.8: a, B before a: no locale found in
    which the glob puts a before B` and `skip TRACE-1.8: b, the first test
    file in byte order is the source: no locale found in which the glob puts a
    before B`, no `ok   TRACE-1.8: a` and no `ok   TRACE-1.8: b`, the line
    `ok   locale picker: c, ...`, and, where a system `sort` exists, `ok
    system sort: d, ...` in place of `ok   TRACE-1.8: d, ...`. No `FAIL`
    line, status 0.
  - `TRACE_TEST_NO_SYSTEM_SORT=1 sh scripts/tests/trace_test.sh`: the line
    `skip TRACE-1.8: d, another sort first on PATH is not used:
    TRACE_TEST_NO_SYSTEM_SORT is set`, no `ok   TRACE-1.8: d`, and the
    rest as for a normal run. No `FAIL` line, status 0.
  - `TRACE_TEST_NO_LOCALE=1 TRACE_TEST_NO_SYSTEM_SORT=1 sh scripts/trace.sh`
    on the real specs: `TRACE-1.8 not-yet trace_test.sh checks this only
    where a locale puts a before B in the glob; elsewhere its checks print
    skip lines or name no scenario.`, status 0 (`trace.sh` passes its
    environment to the test files). So does `TRACE_TEST_NO_LOCALE=1` alone:
    without a locale, d names no scenario. The same without the hooks gives
    `TRACE-1.8 tested trace_test.sh`, as does `TRACE_TEST_NO_SYSTEM_SORT=1`
    alone: a passing check takes precedence (TRACE-3).

**Trial breaks.** The trial breaks of #65 (TB) and #68 (TB2, TB3) stay. TB2
shows that the byte-order check fails, where a locale globs a before B. This change adds one, TB4, in a subshell with its output
discarded, printing `ok trial-break: ...` when the helper failed and `FAIL
trial-break: ...` when it passed: case 2.3 f's fixture with its `skip CAP-1.1:
...` line changed to `ok   CAP-1.1: ...`, checked against the expected
`CAP-1.1 not-yet r` of case f. The scenario then comes out `tested`, so the
check must fail. This shows that case f can fail, and that it is the `skip`
word, not the test file's presence, that keeps the scenario from being
counted. No trial break is added for the 1.7 cases (they are plain output
checks of the kind TB shows can fail) or for case d: its precondition check
(see d) shows the fake reverses, which is what lets d fail if `trace.sh`
used the `sort` on `PATH`.

**Checks against `main`.** T4 runs each new check against `main`'s
`trace.sh`, from a scratch copy of `scripts/` whose `trace.sh` is `git show
origin/main:scripts/trace.sh` (the test finds `trace.sh` beside itself),
removes the copy, and reports which checks fail there. Expected to fail on
`main`: 1.7 i, j and o (all their checks), 1.7 m (the standard error check
of line 13, `SCENARIOSX`; the status and the lines hold on `main` because
`Scenario2` and `scenario_x` were already reported) and 1.7 n (`main` reads
`#### ScenarioS` as malformed: `S` is not in `[a-z]`, so its status and
standard error checks fail). Expected to pass on `main`: 1.7 a to h, k and l,
and every 1.8 check, because the 1.8 changes are in the test, not in
`trace.sh`.

## Cases

### TRACE-1.7: Heading in another case

Implemented by: T4. #68's cases a to h stay as they are and must pass
unmodified: `#### scenario`, `#### SCENARIO` and `#### ScenarioCAP-1.2:` are
reported, `#### Scenarios` and its cases are prose. The labels of the new
cases follow #68's: `TRACE-1.7: <case>, <short name>`, with a second `ok`
line per standard error check, as in `check_err "TRACE-1.7: i, standard error
names it" "<text>"`.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| i | failure | B with `#### SCENARIOCAP-1.2: Name` | `CAP-1.1 not-yet r`, status 1, standard error `a/spec.md:13: not a scenario heading: #### SCENARIOCAP-1.2: Name`; no line names CAP-1.2 |
| j | failure | B with `#### scenarioCAP-1.2: Name` | `CAP-1.1 not-yet r`, status 1, standard error `a/spec.md:13: not a scenario heading: #### scenarioCAP-1.2: Name` |
| k | edge | B with `#### Scenariobased`, `#### scenariobased` and `#### SCENARIObased` on lines 13 to 15 | `CAP-1.1 not-yet r`, status 0, nothing on standard error: a lowercase letter after the word makes another word, so these are prose, in any case of the first eight letters |
| l | failure | B with `#### Scenario-based` (line 13) and `### SCENARIO-based` (line 14) | `CAP-1.1 not-yet r`, status 1, each of lines 13 and 14 named as not a scenario heading: a hyphen is not a lowercase letter |
| m | failure | B with `#### SCENARIOSX-1.2: Name`, `#### Scenario2: Name` and `#### scenario_x` on lines 13 to 15 | `CAP-1.1 not-yet r`, status 1, each of lines 13 to 15 named: an upper case letter after `SCENARIOS` is no word `scenarios`, and a digit or underscore is not a lowercase letter. Settles `Scenario2` of #68's "Left open" |
| n | edge | B with `#### ScenarioS` and `#### SCENARIOS-1.2: Name` on lines 13 and 14 | `CAP-1.1 not-yet r`, status 0, nothing on standard error: the word `scenarios` in any case followed by a non-letter or the end is prose, even with a number after it (see "Left open") |
| o | failure | case i with the spec in CRLF | the same line and status; no `\r` anywhere in standard error (`check_nocr`) |

### TRACE-1.8: Byte order in any locale

Implemented by: T4. Only the cases that change are listed; a to d keep the
fixtures of #68's section, and `LOC` is `pick_locale`'s result as there.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | #68's a, run when `LOC` is not empty | as in #68: `OTH-1.1 not-yet r` then `CAP-1.1 not-yet s`, status 0, `ok   TRACE-1.8: a, B before a under <locale>` |
| a (no locale) | edge | `LOC` empty, forced by `TRACE_TEST_NO_LOCALE=1` | the one line `skip TRACE-1.8: a, B before a: no locale found in which the glob puts a before B`; no fixture is run, no `ok` or `FAIL` line for a, `PASS` and `FAIL` unchanged |
| b | edge | #68's b, run when `LOC` is not empty | as in #68: `CAP-1.1 tested B_test.sh`, status 0, `ok   TRACE-1.8: b, the first test file in byte order is the source under <locale>` |
| b (no locale) | edge | `LOC` empty, as above | the one line `skip TRACE-1.8: b, the first test file in byte order is the source: no locale found in which the glob puts a before B`, nothing run |
| c | edge | `pick_locale C POSIX` | prints nothing; the line is `ok   locale picker: c, the locale picker rejects C and POSIX`, naming no scenario. It is printed with or without a locale, and when a locale is picked for C or POSIX it is `FAIL locale picker: c, the locale picker rejects C and POSIX: picked '<locale>'` |
| d | edge | a system `sort` works (`(command -p sort < /dev/null)` succeeds). `$D/bin/sort` is a script `#!/bin/sh` and `LC_ALL=C exec '<real>' -r`, where `<real>` is the output of `command -p -v sort` taken before `PATH` is changed: the system `sort`, which `trace.sh` uses, never Windows' `sort.exe`. Then #68's d: the fixture of a, `PATH=$D/bin:$PATH`, `trace.sh` run, `PATH` restored | first the precondition `printf 'B\na\n' \| "$D/bin/sort"` prints `a` then `B`, with `ok   fake sort: d, the fake sort reverses byte order` (else `FAIL fake sort: d, the fake sort reverses byte order: got '<output>'` and the run is not made). Like the picker check, it checks the test, not `trace.sh`, so its label names no scenario: on a machine where a, b and d skip, no line counts TRACE-1.8; then `OTH-1.1 not-yet r` then `CAP-1.1 not-yet s`, status 0, `ok   TRACE-1.8: d, another sort first on PATH is not used under <locale>` run with `loc_chk`, or, when `LOC` is empty, `ok   system sort: d, another sort first on PATH is not used` in the current locale, which names no scenario: `trace.sh` calls the system `sort`, so the fake is not used |
| d (no system sort) | edge | `(command -p sort < /dev/null)` fails, or `command -p -v sort` prints no absolute path (reason `command -p -v sort gave no absolute path`), or forced by `TRACE_TEST_NO_SYSTEM_SORT=1` | the one line `skip TRACE-1.8: d, another sort first on PATH is not used: no system sort, so trace.sh uses the sort on PATH`, or, when forced, `skip TRACE-1.8: d, another sort first on PATH is not used: TRACE_TEST_NO_SYSTEM_SORT is set`; no fake is written, nothing is run. There `trace.sh` uses the `sort` on `PATH` by design (#68 decision 4), so the fake would be used |

Case d's skip and its fake do not change what d tests, and the machine where
the skip applies shows TRACE-1.8's not yet paragraph only when a and b skip
too (see the forcing runs above).

### TRACE-2.3: ID named but not checked

Implemented by: T4. The delta leaves TRACE-2.3 alone; this case is added
because the relabelling of TRACE-1.8's checks relies on it. It is labelled
under TRACE-2.3, whose behaviour it shows, not under TRACE-1.8: an `ok
TRACE-1.8:` line here would count TRACE-1.8 as tested on a machine where
all its checks skip. #65's cases a to e stay.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| f | edge | `spec a: CAP-1.1 VB not yet: r`; `a_test.sh` (by `mktest`) printing `skip CAP-1.1: a, no locale found` then `ok   locale picker: c, the locale picker rejects C and POSIX`, exit 0 | `CAP-1.1 not-yet r`, status 0, nothing on standard error: a `skip` line and a `locale picker:` line name no scenario, so neither is a check. Label `TRACE-2.3: f, a skip line and a locale picker line are not checks`. It passes on `main` too: the behaviour is TRACE-2's, and this case shows what the relabelling relies on |

## Left open

- Settled in Build (review task T6): TRACE-1 now says the word `scenarios`
  is "followed by a non-letter or the end", as design decision 1 does. So
  `SCENARIOS-1.2: Name` and `ScenarioS` are prose (case n), and an upper case
  letter after `SCENARIOS` makes it malformed (case m).
- `Scenario2` and `Scenario_x` were left open by #68. TRACE-1's new wording
  decides them: a digit or an underscore is not a lowercase letter, so they
  are malformed (case m).
- TRACE-1.8's scenario says a locale "whose collation puts `a` first" and
  states nothing about a machine without one, nor about the system `sort`.
  The not yet paragraph says TRACE-1.8 is checked only where a locale globs
  a before B. Case d tests the system-path behaviour, which the scenario text
  does not mention; it counts for TRACE-1.8 only under that locale, since in
  one that globs B first a `trace.sh` that did not sort would pass it too
  (Review round 2). Without the locale it is labelled `system sort: d`.
- Whether the hook variables should exist at all is open: without them the
  skip branches cannot be shown on a machine that has a locale and a system
  `sort`. This file decides they do, kept to the two lines the Forcing
  section describes.
