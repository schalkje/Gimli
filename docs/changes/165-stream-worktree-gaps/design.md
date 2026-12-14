# Design: Close the stream worktree and Owns gaps left by #136

Part of the [change folders](../README.md).

- **Issue:** #165, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #165, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [task-routing](specs/task-routing/delta.md).

## Approach

Four narrow fixes to what #136 ([`135-parallel-build`](../135-parallel-build/design.md))
built, each closing a gap the last AI review round of PR #136 found. None
changes how Build chooses, runs, retries or escalates tasks.

`scripts/tasks.sh` stops treating an empty Owns value as `none`, which
ROUTE-5.7 already forbids. In `.claude/skills/build/SKILL.md`, the ref
record stops being re-read after Build's own commits: it changes only by
what Build itself does, so a ref an agent moves is never adopted as the
baseline. The record also notes that each stream worktree is detached, and
step 1 removes an entry at a stream worktree path only when it is a
detached worktree. ROUTE-3.2 gains the detached check and a new scenario
ROUTE-6.6 states the path rule.

## Decisions

1. **An empty Owns value is invalid.** `tasks.sh` exits 2 with
   `T<n> has an empty Owns; write none or paths in backticks`, the same form
   as the empty Depends on message, from the place it already rejects an
   empty Depends on. The Owns parse no longer exempts an empty value from
   `bad[]`. ROUTE-5.7 already lists "an Owns value that is neither `none`
   nor a path in backticks" as invalid, so the spec is unchanged; the test
   case z of `tasks_test.sh`, which expected `start T1`, now expects exit 2.
   No `tasks.md` on `main` has an empty Owns value.
2. **The record changes only by what Build does.** Build records the refs
   of step 4 once before the first agents start. After that it never reads
   them again to make a new record. It updates the record itself: after its
   own commit it sets the change branch and the change worktree's `HEAD` to
   the new commit; when it adds a stream worktree it adds that worktree's
   `HEAD`; when it removes one it drops it; after its own push it sets the
   remote copy. A ref an agent moved therefore always differs from the
   record at the next check, whenever it moved.
3. **Build checks right before and right after its own commit.** In step 9,
   before `git commit`, Build fetches and compares every ref of the record
   again, as step 5 does; a difference stops Build ("Stopping"). After the
   commit, it checks that `git rev-parse HEAD^` is the recorded change
   worktree `HEAD` and that the change worktree is still on the change
   branch; if not, a ref moved between the check and the commit, and Build
   stops the same way, naming the change branch. Only then does it update
   the record (decision 2). This closes the window AC2 names.
4. **A stream worktree must stay detached.** When Build adds a stream
   worktree it records it as detached. In step 5, and in the check of
   decision 3, `git -C <path> symbolic-ref -q HEAD` succeeding (the
   worktree is on a branch) counts as a moved ref: Build stops and names the
   worktree's path. ROUTE-3.2 says so. A branch the agent creates without
   switching to it is not caught by this; see Risks.
5. **Only a detached worktree at a stream path is a leftover.** In step 1,
   when `git worktree list --porcelain` lists the stream path, Build removes
   that entry (`git worktree remove --force`, then `git worktree prune`)
   only when its entry has a `detached` line. An entry with a `branch` line
   belongs to someone else, for example another session's branch named like
   `feature/x--b`: Build leaves it alone and takes the lowest free `-<n>`
   (from `-2`), recording a deviation that names both paths. A folder at the
   path with no worktree entry is not Build's either and is left alone the
   same way. A candidate `-<n>` path is free when it is neither listed nor a
   folder. ROUTE-6.6 states this.
6. **No ADR.** These decisions tighten ADR 0009's decisions on detached
   stream worktrees and the ref check without changing them;
   `docs/adr/README.md` asks for no ADR for that.
7. **Evidence by fixture runs, not text checks.** `skills_test.sh` checks
   the structure every skill shares (SKILL-2, SKILL-9.5, SKILL-10.2); a grep
   for a sentence in the Build skill would prove the sentence, not the
   behaviour. AC2 to AC4 are verified by fixture runs of `/build`, as #136's
   ROUTE-3.2 and ROUTE-6 scenarios were, with the conventions of
   [`135-parallel-build/test-design.md`](../135-parallel-build/test-design.md#fixture-runs-route-32-route-33-route-6-route-8).
   This replaces the issue's "`skills_test.sh` text checks" for AC2 to AC4;
   the plan asks the owner to confirm it.

## Where it lands

This section is the plan's Documentation entry.

- `docs/specs/task-routing/spec.md`: ROUTE-3.2 modified (a stream worktree
  that is no longer detached is a moved ref), ROUTE-6.6 added, ROUTE-6.3
  modified to count only the stream worktrees the run added (found by the
  review task T7).
- `scripts/tasks.sh`: decision 1.
- `scripts/tests/tasks_test.sh`: ROUTE-5.7 case z expects exit 2.
- `.claude/skills/build/SKILL.md`: step 1 (decision 5), step 4 (decision 2
  and the detached record of decision 4), step 5 (decision 4), step 9 and
  "Retry, escalation and deferral" (decisions 2 and 3), "Stopping" (the
  detached stop and the post-commit stop).
- `docs/architecture/agents.md`: "How Build uses an agent", item 4: a stream
  worktree no longer detached also stops Build, and a stream path held by
  another worktree is left alone.
- `docs/changes/README.md`: the index row for this folder.
- No change to `scripts/README.md` (it says a malformed `tasks.md` exits 2
  and points to ROUTE-5), `docs/lifecycle.md` (its stream worktree text
  stays true), `docs/changes/README.md`'s Owns rule (it already rejects any
  value but `none` or paths) or ADR 0009 (decision 6).

## Risks

- **A branch created without switching.** An agent that runs
  `git branch x` in its stream worktree leaves a branch while the worktree
  stays detached. Catching it means watching the branches that point at the
  stream tip, which other sessions may also create; ROUTE-3.2 deliberately
  ignores other branches. It stays out of scope; the agent rules already
  forbid branching.
- **The AC2 window is short.** The fixture must move a ref between Build's
  step 5 check and its commit. The test design settles how the harness hits
  that window (for example, watching the run's stream for the patch being
  applied); if no run hits it after three tries, the case is `not yet` with
  that reason.
- **Build of this change runs the old skill.** This change is built by the
  Build on `main`, which still has the gaps; the fixtures use the new skill
  from the change branch, as #136's did.
