# Delegating a task of a change folder

Read this file only for a change with a change folder, from step 3 of
`/gimli:build` (`SKILL.md`, in this folder). A step named without a file is a
step of the numbered list below.

This file is read, not loaded as a skill, so `${CLAUDE_PLUGIN_ROOT}` in it is
not filled in. Read it as the plugin root: the folder two levels above this
file, which `SKILL.md` names in its own paths. Write that path out in every
command you run from here.

Each task of a change folder is done by the agent the routing table gives,
as `${CLAUDE_PLUGIN_ROOT}/docs/specs/task-routing/spec.md` (ROUTE-3 to ROUTE-8, including ROUTE-6.5) and
`${CLAUDE_PLUGIN_ROOT}/docs/architecture/agents.md` describe. You stay the orchestrator: you choose
the tasks, hand them over, check each result and commit it. Tasks of
different streams may run at the same time, each in its own stream worktree
(ROUTE-6, Gimli's ADR 0009). A task that runs alone runs in the change's worktree
from step 2 of `SKILL.md`, so a change folder with one stream is built one task at a time,
exactly as before when no task fails (ROUTE-6.4).

**The plugin's scripts.** Build runs the scripts of the gimli plugin this
session loaded, not copies on the change branch. Before the first task, check
that `${CLAUDE_PLUGIN_ROOT}/scripts/tasks.sh` exists and that
`${CLAUDE_PLUGIN_ROOT}/scripts/route.sh` supports `--next` (for example
`grep -q -- '--next' "${CLAUDE_PLUGIN_ROOT}/scripts/route.sh"`). If either is
missing, the plugin predates parallel Build: start nothing and tell the user
to update the gimli plugin. In a non-interactive run change nothing and
report it.

**Something only one may use at a time.** Two tasks of different streams may
need the same single thing, such as an end-to-end suite with a fixed port or one
database; the project's `CLAUDE.md`, the tasks or the suite's configuration show
it. Such tasks run one after the other, because `tasks.sh` holds back a task that
owns a path of a running one. So before the first task, check that they all own
one same path, the suite's configuration or script. Where one does not, add that
path to its Owns in `tasks.md`, with the line "Owns `<path>` only to take its
turn; do not change it." in the task's text, commit that, and record it as a
deviation. Such a path is the task's for `tasks.sh`, and for a stray file in the
change's worktree (step 5, ROUTE-6.5). Only where step 5 checks what the agent may
change is it not in the task's Owns list. Run a
check of your own that uses the thing only when no other running task owns that path.

**Choose the tasks.** In the change's worktree run
`"${CLAUDE_PLUGIN_ROOT}/scripts/tasks.sh" ready <folder>/tasks.md [<running ID>...]` with the IDs of
the tasks still running (none at first). It prints `start T<n>` for each
task to start and `wait T<n> T<m> <path>` for a task held back because the
running or chosen task `T<m>` owns `<path>` too (ROUTE-5). Record each `wait`
pair as one deviation entry, however often it is printed. Run it at the
start and again each time a task leaves the running set, committed (step 9)
or deferred; not when a task is returned to its agent, which still runs.
When it prints no `start` line and no task runs, the tasks are over: a task
still `todo` depends on a `deferred` one, or the dependencies form a cycle;
defer it, as step 3 of `SKILL.md` says, naming which. If it exits with status 2, say what it
printed and stop, as for a dirty tree; when agents are running, stop as
"Stopping" below says.

For each task it names:

1. **The worktree.** When `tasks.sh` names one task and none runs, the task
   runs in the change's worktree. Check that it is clean
   (`git status --porcelain` in it is empty). Each task ends in a commit, so
   it is; if it is not, stop and say what is uncommitted. Otherwise each
   task it names gets a stream worktree: a detached checkout of the change
   branch's tip at `.claude/worktrees/<change worktree name>--<stream letter>`
   under the main worktree's root (the first `worktree` entry of
   `git worktree list --porcelain`), where `<change worktree name>` is the
   last component of the change worktree's path and the stream letter is in
   lowercase:

   ```sh
   git worktree add --detach <main root>/.claude/worktrees/<change worktree name>--<stream letter> <branch>
   ```

   If `git worktree list --porcelain` already lists that path, or something
   exists at it, read its entry (ROUTE-6.6). An entry with a `detached`
   line is Build's leftover:
   an earlier run left it, or a removal in this run failed (step 9); no
   agent uses it, since one task of a stream runs at a time. Remove it with
   `git worktree remove --force <path>` and run `git worktree prune` before
   adding it. An entry with a `branch` line is not Build's, for example
   another session's branch whose worktree is named like this one; nor is a
   folder at the path that `git worktree list` does not list. Leave either
   as it is. In those two cases, and when a detached leftover cannot be
   removed, for example on a locked file, append the lowest `-<n>` (from
   `-2`) that gives a free path: one `git worktree list --porcelain` does not
   list and with nothing on disk at it. Never remove or change anything at
   a candidate path; only the stream's own path is cleared. Record a removal
   as a deviation, and a `-<n>` path as one naming both paths. If
   `git worktree add` still fails, stop as "Stopping" says, naming the error.

   It holds no branch, so nothing is pushed, merged or deleted for it. A
   task running alone in the change's worktree never gets a neighbour:
   tasks start only when one leaves the running set.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/route.sh" <kind> <complexity>` with the task's Kind and
   Complexity. It prints `<agent> <model> <effort>`, where `<agent>` is
   `gimli:<kind>`. A task without a Kind
   or Complexity, a `route.sh` error, or no agent file
   `${CLAUDE_PLUGIN_ROOT}/agents/<kind>.md` for it cannot be routed: defer it as "Retry, escalation and
   deferral" below says. So can a task whose Agent call fails, for example
   because the platform rejects the model or effort, or that returns no
   report; that is not a failed attempt.
3. Build the context packet: the task's section of `tasks.md`, its Owns list,
   the Decisions section of `design.md`, the spec or delta sections for the
   scenario IDs in its Covers field, the folder's `test-design.md` when the
   task depends on a `test-design` task, directly or through other tasks, the Principles section of the
   working repository's own `docs/architecture/README.md` when it has one
   (none otherwise; in Gimli's repository it is Gimli's), and the absolute path of the worktree from
   step 1. Paste them into the prompt; do not tell the agent to
   read the whole folder. Tell the agent to work only in that worktree:
   absolute paths under it for every file, and every shell command run from
   it. For a stream worktree, add that it is a fresh checkout without
   gitignored files, such as dependency installs, and that other tasks run
   at the same time in other worktrees.

   On a return for a gap in an earlier fix (step 3 of `SKILL.md`), the packet of
   the final review task also holds the list of step 2 of section 8 of
   `../_shared/preamble.md`, with every earlier finding written out, each
   wrong case that a comment since this return names (`comments.sh all <n> "## Build: incomplete"`),
   the places where the rule now stands, and this request:

   ```text
   Try each rule that was written anew on cases. Take every case of the list,
   and add new ones that try to break the rule. Apply the words literally, as a
   reader who knows only the words. A stricter outcome is right. Before the line
   "Processes started:", give the line
   "Cases tried: <number>. <what they changed, or that all were right>."
   and below it every case as a list item, with its outcome and whether that
   is right. For more than one rule, give that line and its cases for each.
   ```
4. The first time you reach this step, run `git fetch origin` and record,
   in the change's worktree, its branch
   (`git symbolic-ref HEAD`, without `refs/heads/`) and `HEAD` (`git rev-parse HEAD`), the
   change branch and its remote copy with their commits
   (`git for-each-ref --format='%(refname) %(objectname)'
   refs/heads/<branch> refs/remotes/origin/<branch>`), and the `HEAD` of
   each stream worktree a running task works in
   (`git -C <path> rev-parse HEAD`), as detached. The record is a file in your
   scratchpad, which `task-commit.sh` (step 9) reads:

   ```text
   worktree <path of the change's worktree>
   branch <change branch>
   head <commit>
   remote <commit of origin's copy, or none>
   stream <commit> <path of the stream worktree>
   ```

   with one `stream` line per stream worktree. Record them once, before
   the first agents start; on later passes do not record again. From then on the record changes only by what you
   do, never by reading the refs again (ROUTE-3.2): after your own commit,
   the change branch and the change worktree's `HEAD` are the new commit
   (`task-commit.sh` writes the `head` line itself); when you add a stream
   worktree (step 1), add its `stream` line; when you remove one, drop the
   line; after your own push, set the `remote` line. A ref an agent moved therefore differs from the record at
   the next check, whenever it moved. Only these are checked. Other
   branches, tags and the stash are not: they are shared by every worktree
   of the repository, so a parallel session working on another change moves
   them, and that must not stop Build. Then call the Agent tool with
   `subagent_type` set to the agent, `model` set to the model, and `effort`
   set to the effort `route.sh` printed. This skill asks for that effort
   explicitly. Start every agent in the background (`run_in_background`), also
   for a task that runs alone, and tasks that run together all in one message.
   Handle each report as its completion arrives,
   one at a time, with steps 5 to 9. Never wait with a foreground `sleep`.
   An agent that waits for its own background command can stop meanwhile, and
   you get a notice in which it says so. That is not its report: the task still
   runs, and the next notice follows when the command has ended. Ask an agent that
   stopped without its report and without such a wait for the report once; still
   none is a call that returns no report (step 2): before you defer that task, stop
   the agent with `TaskStop` and its agent ID, so that the next task does not meet its
   command. That also stops every background command of the agent, so never look for
   its process yourself. A hung command gives no notice
   at all. So while agents run, keep one background `sleep 1800` going; when it ends
   and a task gave no notice since it started, ask its agent to look at its command,
   and to stop it and report when it hangs. Then start the `sleep` again. Keep this up
   until the last agent has ended, also while Build stops, and then stop the `sleep`.
   If the session cannot run agents in the background, start them in one
   message in the foreground, wait for all their reports, and record that
   as a deviation.
   Nothing wakes an agent that you called in the foreground, and a
   non-interactive session ends when every agent has stopped, which kills their
   background commands. In both cases tell the agent in its prompt to run long
   commands in the foreground. What it does when a command outlasts the longest
   timeout is in the section "Long commands" of
   `${CLAUDE_PLUGIN_ROOT}/docs/architecture/agents.md`.
5. Fetch and read the refs of step 4 again, and run
   `git -C <path> symbolic-ref -q HEAD` in each stream worktree of the
   record. Compare them with the record; do not record what you read. If
   any ref differs, or that command succeeds in a stream worktree (it is on
   a branch, even at the recorded commit), the agent committed, switched or
   pushed despite its rules, or someone else pushed to this branch: stop,
   as "Stopping" below says. Otherwise
   list what changed with `git status --porcelain --untracked-files=all` in
   the task's worktree; this sees tracked and untracked files in that
   worktree, not gitignored files or files outside it. An agent that reports
   the task done but changed nothing, on a task other than `review` whose
   Owns list is not `none`, has failed the attempt (step 7); not so an evidence
   task that ran and gave what is committed already.
   Every path must be in the task's Owns list. If one is not, revert the
   paths outside it yourself, in the task's worktree
   (`git restore --staged --worktree -- <file>` for a tracked file, delete
   an untracked one), then return the task to the agent once, with the Owns
   list and the paths you reverted. That return is not a failed attempt; its
   report goes through steps 5 to 9 in full. If it changes such a path
   again, revert it, which is a failed attempt (ROUTE-3.3), or keep it when
   the task really needs it and no other running task owns it, and record
   either as a deviation; never commit it without one of the two.
   When tasks run in stream worktrees, also read the change's worktree, after
   the ref check, with `git status --porcelain --untracked-files=all` in a
   command of its own: one worktree per command, or label each output, so one
   worktree's files are never reported as another's (ROUTE-6.5). Credit each
   path to the running task whose Owns list holds it (no two running tasks
   own the same path): restore or delete only that path in the change's
   worktree, never with a command on the whole tree (`git clean`,
   `git reset --hard`, `git restore .`, `git stash`), and do not stop. That task's attempt
   has failed (step 7), counted by "Retry, escalation and deferral", not a
   free return: when its report arrives, or now if it is the task whose
   report you are handling, return it naming the path as written in the
   change's worktree. A path no running task owns stops
   Build, as "Stopping" says.
6. Check the report's `Processes started:` line, after the Owns check.
   `none` needs no check. Each entry is a line
   `- <pid> <command line> stopped` or `running`. For each PID, run `tasklist /FI "PID eq <pid>"`
   on Windows, `kill -0 <pid>` elsewhere. A PID no longer running needs
   nothing. For a PID still running, read its command line
   (on Windows
   `powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter 'ProcessId=<pid>').CommandLine"`,
   elsewhere `ps -o args= -p <pid>`):
   - It is the reported command: the process is the session's own. Stop it
     by its process tree: `taskkill /T /F /PID <pid>` on Windows; elsewhere
     `kill -- -<pid>` when `ps -o pgid= -p <pid>` prints that PID, otherwise
     `kill <pid>`. Record a deviation naming it. If you cannot stop it,
     name it to the owner with its PID and command.
   - It differs: the number may have been reused, possibly by another
     process with the same image, such as the owner's own `node.exe`. Leave
     it alone and record the mismatch as a deviation.

   A report without the line is a deviation; it does not fail the task.
   Never stop a process by name or outside that process tree. The rule is
   the section "Processes" of `${CLAUDE_PLUGIN_ROOT}/docs/architecture/agents.md`.
7. Read the agent's report, and run every check it names for Build to run,
   in the task's worktree.
   A `review` task's findings are part of its result: fix each one yourself
   in this task's commit, recorded as a deviation, or record it in the
   deviation list as left open; none is dropped.
   Such a fix can make evidence outdated that an earlier task saved: see "Evidence
   saved in Build" in step 3 of `SKILL.md`.

   A case with a wrong outcome is never left open, and not fixed with an exception:
   write the rule anew, as step 3 of section 8 of `../_shared/preamble.md` says.
   Do this before you fix any other finding. Commit it with git, set the `head` line
   of the record of step 4 to the new commit, and call the review task again, until
   no case is wrong. Its packet then also holds every case of the earlier calls, with
   its outcome and what was changed for it: all of them are tried again, and the
   `Cases tried:` line is about all calls together. Such a call is no failed attempt.
   After the third call with a wrong case, stop as "Stopping" says and name the
   case. After the last call, both lines are about the final words, so the rule line
   is written again when the words changed.

   The attempt failed
   (ROUTE-8) when the report says the task is not done, a check failed,
   step 5 found nothing changed and counts that as failed, reverted a second stray change or found a
   path of the task in the change's worktree, or the
   report names no check on an `implement`, `test-unit` or `test-e2e` task
   whose Covers field lists a scenario. A path of the task in the change's
   worktree is never fixed by Build: it is counted as a failed attempt by
   "Retry, escalation and deferral" below, and the path is named when the
   task is returned (ROUTE-6.5, ROUTE-8). For the other failures, either fix it yourself in the
   task's worktree, recorded as a deviation, and go on with a
   `Fixed-by: build` line under the `Routed:` line, so the routing record
   does not count the task as the agent's success; or follow "Retry,
   escalation and deferral" below.
8. For a task in a stream worktree, bring its work over. There, stage the
   changed paths it keeps (`git add -A -- <paths>`) and write
   `git diff --cached --binary` to a file in your scratchpad. If it is empty
   (the task kept no path, as a `review` task or a task with Owns `none`),
   there is no patch: skip the rest of this step and go to step 9, which
   commits only the status in `tasks.md`. Otherwise, in the
   change's worktree, check that `git status --porcelain` is empty, in a
   command of its own. If it is not, an agent wrote there from its stream
   worktree: treat each path as step 5 says (ROUTE-6.5). A path a running
   task owns is restored or deleted and counts against that task; when that
   task is the one you are bringing over, its attempt failed: return it
   (step 7) instead of applying its patch. A path no running task owns stops
   Build, as "Stopping" says, naming the paths. Then
   run `git apply --index <file>`. Tasks that run together own different files,
   so the patch applies onto the newer tip; if it does not, stop, as
   "Stopping" says, rather than overwrite anything.
9. In the change's worktree, commit the agent's changes and the task's status
   in `tasks.md` as one commit, with the script, not with git commands of your
   own. It sets the status itself and refuses a `tasks.md` you edited:

   ```sh
   "${CLAUDE_PLUGIN_ROOT}/scripts/task-commit.sh" --record <record> --tasks <folder>/tasks.md --task T<n> --status done --subject "<what the task did>" --issue <issue> --routed "<agent> <model> <effort>" --attribution <file> -- <path>...
   ```

   `<path>...` are the files the task changed and keeps, a deleted one
   included, each named itself, from the worktree's root; none for a task
   without a patch. `--routed` is what `route.sh` printed, and `<file>` holds
   this session's attribution lines. For an escalated task `--routed` names the
   route that finished it, and `--escalated-from "<agent> <model> <effort>"` the
   routed one. After a fix of your own (step 7), add `--fixed-by-build`.

   The script checks the refs and that every stream worktree is still detached,
   as step 5 does, right before the commit, and the commit's parent and branch
   right after it. By its exit status:

   - **0:** it printed the new commit and updated the record. Files that it says a
     hook added are a deviation to record.
   - **1:** nothing was committed. For a ref or a stream worktree that
     differs, or a `tasks.md` with changes of its own, stop, as "Stopping" says.
     A staged or changed path beyond the task's is handled as step 5 says, or
     added to the call when the task keeps it; a path it says did not change is
     corrected in the call, and so is a wrong task or worktree. Then run it
     again.
   - **2:** the call is wrong: correct it.
   - **3:** git failed, for example because a hook rejected the commit, and
     nothing was committed: stop, as "Stopping" says, naming the error.
   - **4:** a ref moved during the commit, or the commit was made but lacks a file of
     the task or could not be recorded. Its message says which, and names the commit when it was made. Stop, as "Stopping" says,
     naming the change branch and that commit, or that there is none.
   - **5:** origin could not be fetched, or the index was locked, in three tries,
     and nothing was committed: run the same call again, once. On a second 5, stop, as
     "Stopping" says, naming the error.

   Then remove the task's stream worktree, if it
   has one, with `git worktree remove --force <path>`, and drop it from the
   record; if the removal fails, for
   example on a locked file, keep the path for the report (step 6 of `SKILL.md`); a later
   task of that stream gets a free path as step 1 says. Choose the tasks
   again.

**Retry, escalation and deferral (ROUTE-8).** Returning a task, here or in
step 5, is a new Agent call as in step 4, in the background,
in the same worktree, with the context packet and the failure (the
check and its output, the reverted paths, or what the report left undone).
Its report goes through steps 5 to 9 in full; the task keeps running
meanwhile.

- After a task's first failed attempt, return it to the same route.
- After its second, run `"${CLAUDE_PLUGIN_ROOT}/scripts/route.sh" --next <kind> <complexity>`. If it
  prints a route, return the task to that route once, and record the
  escalation with both routes as a deviation. If it prints nothing (status
  1), defer the task.
- After a failed escalated attempt, defer the task, and record the
  deferral as a deviation.

To defer a task, first write the record of step 4 when there is none yet.
Revert every change its agent made (remove its stream
worktree with `git worktree remove --force` and drop it from the record, or
in the change's worktree restore and delete what step 5 listed), and write a
deviation entry for it and for every task that depends on it. Then the call of
step 9 with `--task T<n>,T<m>`, `--status deferred`, and no `--routed` and no path
sets them all to `deferred` and commits that in the change's worktree, so the next
task starts from a clean tree; do not edit `tasks.md` yourself. Its exit status means what
step 9 says. Then choose the tasks again, as after
step 9.

**Stopping (ROUTE-3.2).** When a ref moved or a stream worktree is on a
branch (step 5, or before or after a commit of step 9 or a deferral), the change's worktree
held a path no running task owns, in step 5 or before a patch, or a patch
did not apply (step 8), `task-commit.sh` ended in a way that step 9 says to stop
for, in step 9 or a deferral, a
stream worktree could not be added (step 1), a third call of the final review had
a wrong case too, counted as step 7 does, or
`tasks.sh` exited with status 2 while agents ran: start
nothing more and return nothing to an agent; wait for the agents still
running, with the `sleep` of step 4 and its question to an agent whose command may
hang, checking each report's processes (step 6); commit nothing more and
change nothing in the change's worktree; remove every stream worktree this
run added with `git worktree remove --force`, also one on a branch, and
delete no branch; leave alone what step 1 left alone. Do not publish, push
or move the stage, in an
interactive or a non-interactive run. Post one `## Build: incomplete`
comment naming the ref that moved (a stream worktree's `HEAD`, or a stream
worktree on a branch, by the worktree's path; the change branch when a
commit's parent was not the recorded `HEAD`), the paths found in the change's worktree, or the task
whose patch did not apply, or the task whose commit `task-commit.sh` did not make or record, with its message, and the tasks whose work was discarded or left
uncommitted, which stay `todo`, and, when a commit's parent was not the
recorded `HEAD`, the commit Build made and its task, for the user to resolve. After a third call with a wrong
case it names that case. It also holds the deviation list so far, as step 5 of `SKILL.md` says,
without entries about work that was discarded. Then report, as
step 6 of `SKILL.md` says.
