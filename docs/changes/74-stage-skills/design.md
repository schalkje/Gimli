# Design: skills for the Test, Evidence and Assess stages

Part of the [change folders](../README.md).

- **Issue:** #74, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #74, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [stage-skills](specs/stage-skills/delta.md), a new
  capability.

## Approach

Three new skills, `/test`, `/evidence` and `/assess`, follow the pattern of
`/refine`, `/plan` and `/build`: a short `SKILL.md` that starts with the
[shared preamble](../../../.claude/skills/_shared/preamble.md), checks its
stage's entry criteria, does the stage's activity as
[`lifecycle.md`](../../lifecycle.md) defines it, and moves the stage with
`scripts/stage.sh` only when the exit criteria hold.

What is new is that the skills form a chain. A skill that has moved the
issue to the next stage starts that stage's skill on the same issue, in the
same session, through the Skill tool. A chain stops only where a human
decision is due under the risk tier, or where an exit criterion is not met.
For that, `disable-model-invocation: true` comes off `/refine`, `/plan` and
`/build`; the stage check every skill starts with is what keeps a skill from
acting on the wrong issue, whoever starts it.

The behaviour of the stage skills is written as a new capability spec,
`stage-skills` with prefix `SKILL`, as [ROUTE-3](../../specs/task-routing/spec.md)
already does for `/build`'s delegation. #76 adds the Review and Merge
requirements to it. Two scenarios are checked by a new shell test,
`scripts/tests/skills_test.sh`; the rest are verified by runs, linked from
their **Verified by** lines, as ROUTE-3's are.

## Decisions

1. **A capability spec for stage skills.** The skills' behaviour gets
   requirements and scenario IDs, so `scripts/trace.sh` shows what is tested,
   evidenced or not yet. `lifecycle.md` stays the definition of the stages;
   the spec says what the skills do with it.
2. **Hand on through the Skill tool.** A skill that moved the stage in this
   run invokes the next skill with the issue number only. It hands on only
   after a stage move it made itself. A chain moves forward, except that
   `/test` may return an issue to Build (decision 8); the two-attempt limit
   there, which counts returns to Build, keeps that from looping. The flag
   `disable-model-invocation` is set on no stage skill. ADR 0006 records
   this, because it constrains every later stage skill.
3. **Where a chain stops.** At an unmet exit criterion (the skill records it
   and starts nothing), at `/plan` for a `risk:high` or `risk:critical` plan
   until a human acknowledges it, and after `/assess` until `/review` exists
   (#76). `/build`'s own publish confirmation and its `risk:low`-only
   unattended rule are unchanged (issue, Out of scope).
4. **Acknowledgement of a high plan.** A comment or reaction by a person on
   or after the `## Plan` comment, other than `Stage:` and `Risk:` helper
   comments. A skill never adds a reaction, so a reaction is always a
   person's. `/plan` finding one moves the stage with
   `Plan acknowledged by <login> (<reaction or comment>, <date>).` and hands
   on to `/build`.
5. **The project's test commands.** `/test` runs the commands listed under
   a `## Testing` section in the project's `CLAUDE.md`. Gimli's lists
   `scripts/trace.sh`, which runs every test file. A project without that
   section gets a blocked Test with the reason, once.
6. **What counts as CI.** Every check on the pull request's head commit
   except the AI review job (`review`). `/test` waits until they finish; a
   skipped check counts as neither green nor red. A pull request with none
   has no CI.
7. **The setup-change exception, once per repository.** Without CI, `/test`
   passes on the local output only if the repository has never used the
   exception and an open issue to add CI is linked from the pull request.
   The `## Test` comment records it in a line starting
   `Setup-change exception:`; a merged pull request with that line means the
   exception is used. Interactive runs offer to create the CI issue;
   non-interactive runs record that it is missing.
8. **Test fixes what it can.** As the Test stage says, failures are fixed,
   and returned to Build when the fix is non-trivial. A fix is made in place
   when it touches only files the change already touches and changes no
   spec, plan, acceptance criterion or test expectation; it is recorded as a
   `## Build: deviation`, and the checks run again. Any other fix returns
   the issue to Build with the failure as the note, and `/test` hands on to
   `/build`. After two failed attempts at the same check, counting fixes in
   place and returns to Build alike, `/test` posts `## Test: blocked` with
   what it tried and stops: two failed attempts is the escalation signal in
   #46, Track A step 5.
9. **Image evidence by commit.** `/evidence` commits images to
   `docs/changes/<n>-<slug>/evidence/`, or `docs/evidence/<n>/` without a
   change folder, and links them as
   `https://github.com/<owner>/<repo>/blob/<sha>/<path>?raw=true`. The commit
   SHA keeps the link working after the branch is deleted, because GitHub
   keeps the pull request's commits.
10. **Assess never lowers a tier on its own.** A higher tier is applied and
    explained. A lower one than the tier set at Plan is recorded as a
    proposal in the Risk assessment section, and the Plan tier stays, as
    `risk-assessment.md` requires for a human-set tier. `/assess` labels the
    pull request; the issue keeps its Plan label.
11. **Non-interactive runs do the whole stage.** Hands-off means a
    `claude -p` run of `/test`, `/evidence` or `/assess` makes the same
    writes as an interactive one, all declared in the skill, except creating
    a CI issue. Blocked comments go through the duplicate guard.

## Where it lands

- `docs/specs/stage-skills/spec.md` (new) and the index in
  `docs/specs/README.md`: the SKILL requirements.
- `docs/adr/0006-stage-skills-hand-on.md` (new) and the index in
  `docs/adr/README.md`: decision 2.
- `.claude/skills/test/SKILL.md`, `.claude/skills/evidence/SKILL.md`,
  `.claude/skills/assess/SKILL.md` (new).
- `.claude/skills/refine/SKILL.md`, `.claude/skills/plan/SKILL.md`,
  `.claude/skills/build/SKILL.md`: the flag removed, the hand-on, and in
  `/plan` decision 4.
- `scripts/tests/skills_test.sh` (new), and its entry in `scripts/README.md`.
- `docs/lifecycle.md`: the Principles line on what runs unattended; Test
  (test commands, what counts as CI, the setup-change exception in the exit
  criterion); Evidence (image evidence); the "What is not yet automated"
  table.
- `docs/risk-assessment.md`: Procedure step 5 says Plan passes the issue
  number and Assess the pull request number, and that Assess never lowers a
  human-set tier.
- `docs/changes/README.md`: the `evidence/` folder in Location and files.
- `README.md`: Test, Evidence and Assess in the lifecycle diagram as skills,
  and the legend for a skill that runs without asking.
- `CLAUDE.md`: the `.claude/skills/` line says skills hand on, and a new
  `## Testing` section names `scripts/trace.sh`.
- `docs/architecture/README.md`: the Stage skills row says they hand on.

## Risks

- **A skill starts when nobody asked.** Without the flag, Claude may invoke
  a stage skill from conversation. The stage check stops it on an issue at
  another stage, the descriptions say the skills start from the user or the
  previous skill, and `/build` still asks before it publishes.
- **Long waits in one session.** `/test` waits for CI. It uses
  `gh pr checks --watch` in the background or a Monitor until-loop, not a
  foreground sleep, and times out with a blocked Test rather than hanging.
- **Context grows along a chain.** Each skill reads its inputs from GitHub,
  not from earlier conversation, so a chain resumed in a new session behaves
  the same.
- **A fix written in Test skips Build's confirmation.** It is limited to
  files the change already touches, never weakens a test, is recorded as a
  deviation, and is in the diff Review sees; anything larger goes back
  through Build, which still asks before publishing above `risk:low`.
- **Runs as evidence can go stale.** Each **Verified by** link points to a
  run on a fixture issue or this pull request, made with the skills as
  merged; the Test stage repeats any run made before a later change to the
  skill.
