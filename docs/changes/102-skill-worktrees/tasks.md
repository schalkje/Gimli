# Tasks: stage skills work in the change's worktree

Part of the [change folder for #102](design.md).

Build takes the next `todo` task whose dependencies are all `done`, and sets
its status in the commit that completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T3 | The spec changes and their test design |
| B | T4 | The preamble section, `/plan` and `/build` |
| C | T5 | `/test`, `/evidence`, `/assess`, `/review`, `/merge` |
| D | T6 | The SKILL-9.5 check |
| E | T7, T8 | Lifecycle rule, agents doc, ADR, `CLAUDE.md`, `.gitignore` |
| F | T9 | Review of the whole change |

### T1: Apply the stage skills delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/stage-skills/spec.md`
- **Covers:** SKILL-9.1, SKILL-9.2, SKILL-9.3, SKILL-9.4, SKILL-9.5
- **Status:** done

Add requirement SKILL-9 after SKILL-8 from the delta. SKILL-9.1 to 9.4 get
`**Verified by:** not yet: verified by a run in the Test stage of #102.`;
SKILL-9.5 is tested by `skills_test.sh` and gets no Verified by line. Add
ADR 0008 to the header's Decisions.

### T2: Apply the task routing delta

- **Stream:** A
- **Depends on:** none
- **Kind:** spec
- **Complexity:** low
- **Owns:** `docs/specs/task-routing/spec.md`
- **Covers:** ROUTE-3.1, ROUTE-3.2
- **Status:** done

Replace ROUTE-3.1 and ROUTE-3.2 with the delta's MODIFIED text, keeping
their IDs. Their Verified by lines become
`not yet: verified by the Build run of #102`, keeping the old links as
earlier evidence.

### T3: Design the cases

- **Stream:** A
- **Depends on:** T1, T2
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/102-skill-worktrees/test-design.md`
- **Covers:** SKILL-9.1, SKILL-9.2, SKILL-9.3, SKILL-9.4, SKILL-9.5, ROUTE-3.1, ROUTE-3.2
- **Status:** todo

Write one case table per scenario. For SKILL-9.5, the fixtures
`skills_test.sh` builds: a skill with `git checkout -b`, one with
`git switch`, one with `gh pr checkout`, one that names `git checkout` only
in a prohibition (as `/merge` does), and a branch-using skill that does not
cite the section; and the trial break. For SKILL-9.1 to 9.4 and ROUTE-3,
the recorded runs: what is captured before and after (`git worktree list`,
the starting checkout's `git branch --show-current` and `HEAD`).

### T4: The preamble section, /plan and /build

- **Stream:** B
- **Depends on:** T3
- **Kind:** implement
- **Complexity:** high
- **Owns:** `.claude/skills/_shared/preamble.md`, `.claude/skills/plan/SKILL.md`, `.claude/skills/build/SKILL.md`
- **Covers:** SKILL-9.1, SKILL-9.2, SKILL-9.3, SKILL-9.5, ROUTE-3.1, ROUTE-3.2
- **Status:** todo

Add the preamble section "The change's worktree" from decisions 1 to 5.
In `/plan` step 5, replace the checkout with the section and run the dirty
check in the worktree. In `/build` step 2, use the section in all three
cases (pull request, branch with commits, new branch). In `/build` step 3,
narrow the ref snapshot (decision 8) and put the worktree path in the
context packet (decision 9).

### T5: The later stage skills

- **Stream:** C
- **Depends on:** T4
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `.claude/skills/test/SKILL.md`, `.claude/skills/evidence/SKILL.md`, `.claude/skills/assess/SKILL.md`, `.claude/skills/review/SKILL.md`, `.claude/skills/merge/SKILL.md`
- **Covers:** SKILL-9.2, SKILL-9.3, SKILL-9.4, SKILL-9.5
- **Status:** todo

In each entry check, replace "check out the head branch, `git pull
--ff-only`" with the preamble section for the head branch, and run the dirty
check and the `headRefOid` check in the worktree. In `/merge`, rephrase the
"never run `git checkout`" list so SKILL-9.5's check passes without losing
its meaning, and name the worktree to remove in the report (decision 10).

### T6: Check SKILL-9.5

- **Stream:** D
- **Depends on:** T3
- **Kind:** test-unit
- **Complexity:** medium
- **Owns:** `scripts/tests/skills_test.sh`
- **Covers:** SKILL-9.5
- **Status:** todo

Add the SKILL-9.5 check and its fixture cases from `test-design.md` to
`skills_test.sh`, in the pattern of the SKILL-2 checks, and update its
header comment.

### T7: Lifecycle rule, agents doc, CLAUDE.md and .gitignore

- **Stream:** E
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/lifecycle.md`, `docs/architecture/agents.md`, `CLAUDE.md`, `.gitignore`
- **Covers:** none
- **Status:** todo

Add the section "Parallel sessions and worktrees" to `lifecycle.md`: one
issue, one worktree under `.claude/worktrees/`; never `git checkout` or
`git switch` in a shared checkout; branch from `origin/main` and update a
checkout on `main` only with `git pull --ff-only` in that checkout
(decision 7); remove the worktree and branch after merge only once the
branch tip equals the merged head. Say in the Build activity that the branch
is created in its own worktree. In `agents.md`, add the worktree to the
context packet table and name the narrowed refs in "How Build uses an
agent". Add a Working style line to `CLAUDE.md` pointing to the section.
Create `.gitignore` with `.claude/worktrees/`.

### T8: ADR 0008

- **Stream:** E
- **Depends on:** T7
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/adr/0008-one-change-one-worktree.md`, `docs/adr/README.md`
- **Covers:** none
- **Status:** todo

Write ADR 0008, status `Accepted`, from `docs/adr/template.md`: the Shifu
incident as context; one change, one worktree as the decision; plain
`git worktree` over Claude Code's `EnterWorktree`, `origin/main` over
`git fetch origin main:main`, and the narrowed ref check as the
alternatives weighed; manual cleanup as a consequence. Add it to the ADR
index.

### T9: Review the change

- **Stream:** F
- **Depends on:** T1, T2, T4, T5, T6, T8
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** SKILL-9.1, SKILL-9.2, SKILL-9.3, SKILL-9.4, SKILL-9.5, ROUTE-3.1, ROUTE-3.2
- **Status:** todo

Check every skill that touches the change branch against the preamble
section and design decisions 1 to 10, the docs against the skills, and run
`scripts/trace.sh`.
