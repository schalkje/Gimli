# Design: Try a rewritten rule on cases before Review sees it again

Part of the [change folders](../README.md).

- **Issue:** #530, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #530, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md).

## Approach

When Review returns a change for a gap in an earlier fix, section 8 of the
[preamble](../../../skills/_shared/preamble.md) has Build write the rule anew as a whole and
record which it became. Of ten such returns since then, four have the record. This change
adds two things. Someone who did not write the rule tries it on cases, and a script looks for
the record before [Build](../../../skills/build/SKILL.md) pushes.

## Decisions

1. **The cases are applied to the words, literally.** The list has every earlier finding on the
   rule, every case the rule had right before, and new cases meant to break it. Each has an
   outcome by the words and says whether that is right. Section 8 says how, for Build only:
   a fix that Review makes in place is out of the issue's scope, and stays as it was.
2. **The final review task does it,** as its agent did not write the rule; Build puts the request
   and the list of earlier findings in its prompt. Without a change folder there is no such task,
   and Build does it itself.
3. **A wrong outcome sends the rule back to step 3 of section 8,** not to one more exception. The
   cases are then tried again on the new words.
4. **The record has two lines:** the one of step 5 of section 8, and
   `Cases tried: <number>. <what they changed, or that all were right>.` Only the second shows
   that the cases were tried.
5. **A new script, `scripts/gap-record.sh <issue> [<deviation file>]`,** decides whether the record
   is needed and there. Scripts decide, skills judge
   ([ADR 0014](../../adr/0014-scripts-decide-skills-judge.md)): it looks for lines, not for quality.
6. **When it is needed:** a `Stage: review → build` record since the newest `Stage: build → test`
   record has a line with the mark, unless that line starts with `Dismissed in Review:`,
   `Accepted in Review:`, `Open in Review:` or `Fixed in Review:`. Those four need nothing from
   Build. The mark is the word `gap` or `gaps`, then the word `fix` or `fixes`, then a commit, in this order and
   whatever stands between. The Review skill asks for the commit in every mark; all 14 real marks
   have these three, and no plain sentence in those notes has. A move that
   `stage.sh` wrote with more than one old stage counts too.
7. **Where it looks:** in the file, and in the `## Build: deviation` records posted since that
   return, so that a run that resumes after it posted the comment passes.
8. **Exit statuses** as in the other scripts: 0 nothing is missing, 1 something is, named on
   standard output, 2 usage, 3 a read failed.
9. **Build writes the deviation text and runs the script before it pushes.** At exit 1 it does the
   missing work and runs it again; it asks nobody. At exit 3, and when that work cannot be done, such
   as for a deferred fix, it stops as for any failed command. No rule is rewritten for a finding that a
   person dropped, or for a line that only looks like the mark. A line `No rule rewritten:
   <the line of the return>: <why>.` in the deviation comment says so and clears that line for the
   script, and no other line. It names a dropped finding after `dropped by`, as other findings can
   stand on the same line, and Build writes it where it decides, in section 3, not only when the script asks. So one dropped finding does not hide another, also one on the same
   line; the return note stays the newest, no stage is claimed, and the next Review can read what was
   dropped. Build could write such a line without a reason, as it could write the other two; the
   comment shows it.
10. **A gap that only Build recognises is not checked,** such as one in a follow-up issue: the note
    has no mark for it. The skill's text still asks for the same work.
11. **No ADR.** It applies ADR 0014 and adds no stage or approval.
12. **The cases stand in the deviation comment,** below the `Cases tried:` line, one list item each.
   In the first fixture run the number was there and the cases nowhere, so nobody could check them.
   The script does not count them: AC2 asks for the two lines.
13. **Only the placeholders themselves are refused** as the text of the rule line: `<why it is safe>`
    and `<each exception and where it occurs>`. A real reason may start with `<`.
14. **At most three tries of the cases with a wrong one,** in calls of the final review or by Build itself. Then
    Build stops and names the case: an unattended run has to end.
15. **Each rule has its own two lines.** The script cannot know how many rules the marks are about, so
    one pair is enough for it; `scripts/README.md` says so.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/stage-skills/spec.md`: the delta.
- `scripts/README.md`: a section `gap-record.sh`, its test under "Tests", the list in `lib.sh`.
- `skills/_shared/preamble.md`: section 8, steps 4 and 5.
- `skills/build/SKILL.md`: step 3, the paragraph on a gap, and step 5, before the push.
- `skills/build/delegating.md`: step 3, what the final review gets on such a return, and step 7,
  what Build does with a case that has a wrong outcome.
- `skills/review/SKILL.md`, step 4: a finding that a person dropped in Build is dismissed.
- `docs/architecture/agents.md`: the context packet of the final review.
- `docs/architecture/README.md`: the script in the row "Scripts".
- `CLAUDE.md`, Repository layout: the list of helpers in `scripts/`.
- `README.md`: the row of `scripts/README.md` in the documentation map, when it names the scripts.

`docs/lifecycle.md` does not say how Build fixes a finding, so it stays.

## Risks

- **The line is written without the work.** The script cannot see that. The number of cases and
  what they changed make an empty claim visible to the next review.
- **A note that only looks like a gap** costs a line `No rule rewritten:` that says so, as in
  decision 9.
