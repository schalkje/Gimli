# Design: Agents stop only the processes they started

Part of the [change folders](../README.md).

- **Issue:** #75, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #75, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [task-routing](specs/task-routing/delta.md).

## Approach

The rule is stated once, as a new section "Processes" in
[`docs/architecture/agents.md`](../../architecture/agents.md), beside the
other rules Build relies on. Each agent that has Bash points to it in one
Rules line and ends its report with a `Processes started:` line, so Build
knows what to look for without guessing.

Build already checks an agent's work after it runs: the refs (ROUTE-3.2) and
the Owns list (ROUTE-3.3). The process check is one more step there, and a
new scenario, ROUTE-3.4, in the
[task routing spec](../../specs/task-routing/spec.md), so the spec keeps
describing everything Build checks after an agent run.

The Build and Test skills run commands in the main session too. Test already
has the rule for a process it did not start that holds a file or a port
(step 3: never stop it, name it, ask the owner). This change adds the other
half to both skills: a process the session starts itself is stopped by its
PID or process tree before the stage reports.

Enforcement by configuration is out of scope, by the owner's decision at
Refine.

## Decisions

1. **One rule, stated in the architecture.** `agents.md` holds the rule; the
   four agents and the two skills point to it in one line each, so it is
   changed in one place.
2. **The rule.** Stop only processes you started, by their PID or process
   tree: `taskkill /T /F /PID <pid>` on Windows, because `npx` and `npm run`
   start child processes; elsewhere start the server in its own process
   group and stop the group (`kill -- -<pid>`) only when
   `ps -o pgid= -p <pid>` prints that PID, otherwise the PID alone
   (`kill <pid>`), so a shell's group is never killed. Never stop a process by
   image name or with a blanket kill (`taskkill /IM`, `killall`, `pkill`,
   `Stop-Process -Name`). Leave nothing running when you report. A process
   you cannot stop goes in your report with its PID; do not escalate. A
   background server uses a fixed, task-specific port where the tool allows
   it. A tool that starts and stops its own server, such as Playwright's
   `webServer`, leaves nothing to stop.
3. **The report line.** Every agent with Bash ends its report with
   `Processes started:` followed by one line per process it started,
   `- <pid> <command line> stopped` or `running`, or
   `Processes started: none`; one entry per line, because command lines
   hold spaces and quotes. The PID is the root of the tree the agent
   started, on Windows a Windows PID, found by its fixed port
   (`netstat -ano`) and its parents. Not `/proc/$!/winpid` alone: in Git
   Bash it may name the `bash.exe` wrapper, whose command line every
   session's shell shares, so it is never an entry. The command is the process's command line as the system
   reports it, read with the commands of Decision 4, not as the agent typed
   it, so Build can compare the two exactly.
4. **Build's check.** After the Owns check, Build checks each PID in the
   line: `tasklist /FI "PID eq <pid>"` on Windows, `kill -0 <pid>`
   elsewhere. For a PID still running, Build reads its command line
   (`powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter
   'ProcessId=<pid>').CommandLine"` on Windows, `ps -o args= -p <pid>`
   elsewhere). If it is the reported command, the process is the session's
   own: Build stops it by its process tree and records a
   `## Build: deviation` naming it. If it differs, the number may have been
   reused, possibly by another process with the same image, such as the
   owner's own `node.exe`: Build leaves it alone and records the mismatch.
   If Build cannot stop its own process, it names it to the owner with the
   PID and command. A report without the line is recorded as a deviation; it
   does not fail the task. Build never stops a process by name or outside
   that process tree.
5. **Commands in the procedure, not a script.** The check is a few commands
   with no parsing worth testing; a script and its test are left for when a
   second skill needs them. Recommended; the owner may ask for a script.

## Where it lands

This section is the plan's Documentation entry.

- `docs/architecture/agents.md`: new section "Processes" with the rule;
  "How Build uses an agent" gets the process check after the Owns check.
- `docs/specs/task-routing/spec.md`: scenario ROUTE-3.4, from the delta.
- `.claude/agents/gimli-implement.md`, `gimli-test-unit.md`,
  `gimli-test-e2e.md`, `gimli-review.md`: a Rules line pointing to the rule
  and the `Processes started:` line in the Report section.
- `.claude/skills/build/SKILL.md`: the process check in "Delegating a task
  of a change folder", and the rule for processes Build starts itself.
- `.claude/skills/test/SKILL.md`: step 3 gets the rule for processes Test
  starts itself.
- `docs/changes/README.md`: this folder's row in the index.

No ADR: the rule follows the existing agent rules and the Test skill's
process rule, and decides nothing `docs/adr/README.md` asks an ADR for.

## Risks

- **An agent ignores the rule.** Only instruction guards it, by decision.
  Build's check catches a process left running, but not a blanket kill
  already done; the deviation record makes a breach visible, and
  enforcement can be revisited with #64.
- **A reused PID.** Build compares the full command line, not only the
  image name, before stopping anything, and otherwise only reports.
- **Wording drift.** The four agents' Rules sections are identical today;
  T4 keeps them identical.
