# Tasks: Lifecycle notes and comments must not start claude.yml by accident

Part of the [change folder for #81](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

No file of this change may contain the at-sign followed by the word claude;
build the text from parts where code or a test needs it
([design.md](design.md), Decision 4).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T4, T5 | The script guard, its spec and its test |
| B | T2, T6, T7 | The skill rule, its spec and its check |
| C | T3 | The shared test design |
| D | T8 | The docs |
| E | T9 | Review |

### T1: Add STAGE-10 to the stage-transitions spec

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** docs/specs/stage-transitions/spec.md
- **Covers:** STAGE-10.1, STAGE-10.2, STAGE-10.3
- **Status:** todo

Apply [the delta](specs/stage-transitions/delta.md): requirement STAGE-10
after STAGE-9, with its three scenarios. They get no Verified by line: their
test in `scripts/tests/` covers them.

### T2: Add SKILL-10 to the stage-skills spec

- **Stream:** B
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** docs/specs/stage-skills/spec.md
- **Covers:** SKILL-10.1, SKILL-10.2
- **Status:** todo

Apply [the delta](specs/stage-skills/delta.md): requirement SKILL-10 after
SKILL-9, with its two scenarios. SKILL-7.7 is unchanged.

### T3: Test design for STAGE-10 and SKILL-10

- **Stream:** C
- **Depends on:** T1, T2
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** docs/changes/81-trigger-guard/test-design.md
- **Covers:** STAGE-10.1, STAGE-10.2, STAGE-10.3, SKILL-10.1, SKILL-10.2
- **Status:** todo

Write `test-design.md`. For STAGE-10: the logging gh stub on `PATH` (logs
every call to a file, answers `issue view` with what each script's `--jq`
would print, exits 0), and cases for a refused note (lower case, upper case,
in backticks, inside a longer word) in both scripts, with exit status 2, the
message, and an empty log; and a clean note (names Claude without the
at-sign; an at-sign before another word) that reaches `issue comment`. For
SKILL-10.2: the real skills folder passes, and fixture folders fail with the
text in a skill and in the preamble, and fail when the preamble lacks the
section. SKILL-10.1 has no automated test; say where its Verified by comes
from. Name the trial break.

### T4: The guard in parse_args

- **Stream:** A
- **Depends on:** T3
- **Kind:** implement
- **Complexity:** low
- **Owns:** scripts/lib.sh
- **Covers:** STAGE-10.1, STAGE-10.2, STAGE-10.3
- **Status:** todo

In `parse_args`, after the note is joined: if the note, lower-cased,
contains the trigger text, print `<prog>: the note contains the at-sign
followed by claude, which starts the claude.yml workflow; reword it.` to
stderr and exit 2. Build the pattern from parts (Decision 4). POSIX sh only.

### T5: notes_test.sh

- **Stream:** A
- **Depends on:** T3, T4
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** scripts/tests/notes_test.sh
- **Covers:** STAGE-10.1, STAGE-10.2, STAGE-10.3
- **Status:** todo

Implement the STAGE-10 cases of `test-design.md` in the style of the other
`scripts/tests/*_test.sh`: one line per check labelled with its scenario
ID, a summary, exit 1 on any failure, no network and no real `gh`. Runs on
the CI matrix (ubuntu, macos, windows).

### T6: The rule in the preamble, pointers in /review and /merge

- **Stream:** B
- **Depends on:** T3
- **Kind:** implement
- **Complexity:** low
- **Owns:** .claude/skills/_shared/preamble.md, .claude/skills/review/SKILL.md, .claude/skills/merge/SKILL.md
- **Covers:** SKILL-10.1, SKILL-10.2
- **Status:** todo

Add section 6 "No accidental trigger" to the preamble as Decision 2 says,
and change its opening line to "Sections 1 to 4 and 6". Replace the "No
accidental trigger" paragraphs of `/review` and `/merge` with one line each
pointing to section 6 of the preamble, keeping SKILL-7.7's ID in `/review`
and its sentence on describing a finding's line without copying it.

### T7: The SKILL-10.2 check in skills_test.sh

- **Stream:** B
- **Depends on:** T3, T6
- **Kind:** test-unit
- **Complexity:** low
- **Owns:** scripts/tests/skills_test.sh
- **Covers:** SKILL-10.2
- **Status:** todo

Add the SKILL-10.2 cases of `test-design.md`: the real folder, then fixture
folders the check must reject and accept, as the file already does for
SKILL-2.2 and SKILL-9.5. Update the header comment's Covers list.

### T8: Docs

- **Stream:** D
- **Depends on:** T1, T2
- **Kind:** docs
- **Complexity:** low
- **Owns:** docs/ai-review.md, scripts/README.md
- **Covers:** none
- **Status:** todo

Rewrite the "Mentions" bullet of `docs/ai-review.md`: any comment from the
owner, a member or a collaborator with the trigger text starts the job, even
in backticks; Claude replies only to a mention preceded by whitespace or the
start of a line; skills and scripts never write the text except for a
deliberate invocation (preamble section 6, STAGE-10). In
`scripts/README.md`, add the refusal to "Behaviour worth knowing" for
`stage.sh` and `risk.sh`, and list `notes_test.sh` where the tests are
listed.

### T9: Review

- **Stream:** E
- **Depends on:** T1, T2, T3, T4, T5, T6, T7, T8
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** SKILL-10.1
- **Status:** todo

Check the diff against AC1 to AC3 of #81 and [design.md](design.md). Run
`scripts/trace.sh`; STAGE-10 and SKILL-10.2 report tested and SKILL-7.7 is
unchanged. Grep the whole diff, case-insensitive, for the trigger text
(`grep -inE '@+claude'`); there must be no hit. List the `claude.yml` runs
since #81 entered Plan and report any that did not skip.
