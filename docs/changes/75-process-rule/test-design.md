# Test design: Process rule for agents

Part of the [change folder for #75](design.md).

The cases the check of ROUTE-3.4 must cover, written before T6 runs it. The
behaviour lives in a skill's procedure (Build's check of the `Processes
started:` line), not in code, so the cases are a manual check, not an
automated test.

## Shared fixtures and conventions

- **Where it runs.** T6, a review agent on Windows with Git Bash, on the
  owner's machine. Every command below is safe there: the only process
  stopped is one T6 started itself, and never by image name.
- **The fixture server.** T6 starts a Node server on a fixed port in the
  background, for example
  `node -e "require('http').createServer().listen(47075)" &`. For cases that
  need a child process, T6 starts it through `cmd`, for example
  `cmd //c "npx --yes http-server -p 47076"` in the background, so the tree
  has a `cmd.exe` or `npm`/`node` parent and a child. The ports are fixed and
  task-specific (47075, 47076 and 47077); T6 may pick others if these are in use,
  and must record which.
- **Getting the Windows PID.** In Git Bash `$!` is an MSYS PID, not a Windows
  PID, and `tasklist` and `taskkill` do not know it. T6 gets the Windows PID
  from the fixed port: `netstat -ano | grep ':47075 .*LISTENING'` (the last
  column), then its parents up to the root T6 started. `/proc/$!/winpid` may
  name the `bash.exe` wrapper instead, which is never a valid entry (found
  by T6's run, case b). The PID in the
  `Processes started:` line is the Windows PID. For the tree case, the PID is
  the root of the tree T6 started (the `cmd.exe` or `npx` process), not the
  server further down.
- **The report line.** T6 writes the line as the rule in
  [`design.md`](design.md) defines it: `Processes started: <pid> <command>
  running`, one entry per process, or `Processes started: none`.
- **Build's check commands.** `tasklist /FI "PID eq <pid>"` (Windows; a PID
  that is not running prints `INFO: No tasks are running which match the
  specified criteria.`) and `kill -0 <pid>` (elsewhere, not run here). For a
  running PID, its command line:
  `powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter 'ProcessId=<pid>').CommandLine"`
  on Windows, `ps -o args= -p <pid>` elsewhere. Stop by
  tree: `taskkill /T /F /PID <pid>`. In Git Bash the slashes are doubled
  (`taskkill //T //F //PID <pid>`, `tasklist //FI "PID eq <pid>"`) to stop
  MSYS rewriting them as paths.
- **Bystanders.** Before the first case, T6 saves the list
  `tasklist /FI "IMAGENAME eq node.exe" /FO CSV /NH` as the baseline. Any
  `node.exe` process in it is the owner's, not T6's, and must still be there,
  with the same PID, after every case. T6 lists, never stops, them.
- **Cleanup.** After the cases, T6 confirms the fixture PIDs are gone and no
  `node.exe` or `cmd.exe` it started remains. A fixture it cannot stop is
  reported with its PID, as the rule says; it does not escalate.
- **Free choices.** The wording of the deviation text and the exact columns
  of `tasklist` output are free; the case judges the PID, the image name in
  the output and whether the process runs, not the layout.
- **Trial break.** Case g: in case a, after the stop, assert that the fixture
  PID is still running. The assertion must fail (`tasklist` prints the
  `INFO: No tasks are running` line), which shows the check can tell a
  running process from a stopped one. T6 records that it failed as expected.

## Cases

### ROUTE-3.4: Process left running

Implemented by: T6, run as a manual check. No automated test: the check is
commands in a skill's procedure, so the scenario keeps its `not yet` Verified
by line in [`docs/specs/task-routing/spec.md`](../../specs/task-routing/spec.md),
which says no Build run has had an agent leave a process running. T6 records
its result in the pull request, not in the spec line.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | Fixture server on port 47075 still running. Report line: `Processes started: <winpid> node -e "...listen(47075)" running`. Baseline taken. | `tasklist /FI "PID eq <winpid>"` lists one `node.exe` row with that PID, and its command line is the reported command, so it is the session's own. Build runs `taskkill /T /F /PID <winpid>`, which prints `SUCCESS`. A second `tasklist` for the PID prints `INFO: No tasks are running which match the specified criteria.`, and nothing listens on 47075. A `## Build: deviation` naming the PID and command is recorded. Every `node.exe` in the baseline is still listed with its PID. |
| b | normal | The same fixture started, then stopped by the agent before the report. Report line: `Processes started: <winpid> node -e "...listen(47075)" stopped`. | `tasklist` for the PID prints `INFO: No tasks are running which match the specified criteria.` Build stops nothing, records no deviation, and the task passes this check. No `taskkill` is run. |
| c | normal | Report line `Processes started: none`, and nothing T6 started is running. | Build has no PID to check, runs no `tasklist` or `taskkill` for it, records no deviation. |
| d | edge | Tree: fixture started through `cmd //c "npx --yes http-server -p 47076"`. Report line names the root PID of the `cmd.exe` as `running`. A child `node.exe` listens on 47076. | `taskkill /T /F /PID <rootpid>` ends the root and its children: `netstat -ano` shows nothing listening on 47076, and no child `node.exe` of that tree remains. Stopping only the root without `/T` is not the check; if the child survives, the case fails. Baseline `node.exe` processes are all still listed. |
| e | failure | Report without the line: the report text ends after the file list, with no `Processes started:` line. | Build records a deviation saying the report has no `Processes started:` line. The task is not failed because of it. Build stops nothing and runs no `taskkill`. |
| f | failure | Command mismatch: a second fixture server T6 started on port 47077, `node -e "require('http').createServer().listen(47077)"`, running. Report line: `Processes started: <its winpid> node -e "...listen(47075)" running`, naming that PID with a command it does not have. The image is the same, `node.exe`, as a reused PID landing on the owner's own Node process would be. | `tasklist /FI "PID eq <pid>"` lists a `node.exe` row, but its command line is not the reported command. Build treats the number as possibly reused and leaves the process alone: no `taskkill` is run, and the process is still listed afterwards. Build records the mismatch in the deviation, naming the PID and the reported command. T6 then stops this fixture itself, by its PID, as cleanup. |
| g | failure (trial break) | Case a, after the stop: assert that the fixture PID is still running. | The assertion fails: `tasklist /FI "PID eq <winpid>"` prints the `INFO: No tasks are running` line. T6 records the failure as the expected result of the trial break. |
| h | failure | Build cannot stop a session process: the fixture is started with the reported root PID, and T6 simulates a failed stop by running `taskkill /T /F /PID <pid>` on a PID that is already gone (so it prints `ERROR: The process "<pid>" not found.`), then treats the stop as failed. | Build does not escalate (no `taskkill /IM`, no `Stop-Process -Name`, no other PID). It names the process to the owner with its PID and the reported command, and does not call the task done on that point silently. |

Rules for the cases:

- Case g is the trial break: it must fail, to show the check can fail.
- No case may stop a process by name, and no step in a case may be written
  with `taskkill /IM`, `killall`, `pkill` or `Stop-Process -Name`, even to
  clean up.
- The cases check what Build does with the report line. They do not test that
  an agent starts its servers on a fixed port; that part of the rule is
  reviewed in the agents' files.

## Spec ambiguities

- ROUTE-3.4 says a PID is "still running under the reported command", but not
  how Build tells. Decision 4 settles it: the process's full command line must
  be the reported command. Comparing only the image name would stop the
  owner's own `node.exe` if a PID were reused; case f tests that it does not.
- The spec does not say what a PID entry that is `stopped` in the report but
  still running means. Treated here as case a: it is still a process of the
  session if its command line matches, and is stopped and recorded.
- "Named to the owner" does not say where; here it is the Build report to the
  owner in the session.
