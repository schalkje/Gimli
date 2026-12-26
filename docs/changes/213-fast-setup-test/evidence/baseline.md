# Baseline: setup_test.sh and setup.sh before the change

Part of the [change folder for #213](../design.md). Recorded on the owner's
Windows machine on 2026-12-26, with the scripts of `main` at `a1a5847`
(unchanged on the change branch at `0dc81d4`).

## Duration of setup_test.sh

The owner stopped the run after about 30 minutes; it had printed 74 of its 83
result lines, all `ok`. So a complete run takes longer than that. Four loops
that keep starting `sed` ran beside it (the load of AC1), and for part of the
time so did the recorder below and `trace_test.sh`, so the number is higher
than the agreed load alone would give. No complete time was measured.

## Result lines of setup_test.sh

In order. The first 74 are the output of that run. The last 9, INSTALL-2.7 g
to o, were not reached: they are taken from the text of the script, which
fixes them.

```text
ok INSTALL-2.1: a, the first run creates every item
ok INSTALL-2.1: b, run from a subfolder writes at the top level
ok INSTALL-2.1: c, a repository path with a space
ok INSTALL-2.1: d, CRLF sources are written without carriage returns
ok INSTALL-2.1: e, existing items are unchanged, the rest created
ok INSTALL-2.1: f, outside a repository exits 2 and writes nothing
ok INSTALL-2.1: g, a usage error exits 2 and writes nothing
ok INSTALL-2.1: h, an invalid ref exits 2 and writes nothing
ok INSTALL-2.1: i, a label that cannot be created fails alone
ok INSTALL-2.1: j, a failed label list fails all labels, not the files
ok INSTALL-2.1: k, setup refuses the repository its own scripts come from
ok INSTALL-2.1: l, setup refuses a linked worktree of its own repository
ok INSTALL-2.2: a, a second run changes nothing
ok INSTALL-2.2: b, files that differ only in carriage returns are a match
ok INSTALL-2.2: c, labels beyond the first 30 of the list are seen
ok INSTALL-2.2: d, a label name differing only in case matches
ok INSTALL-2.2: e, an edited workflow is put back and nothing else is touched
ok INSTALL-2.2: f, a removed file is created again and nothing else is touched
ok INSTALL-2.2: g, with --ruleset only the ruleset is written again
ok INSTALL-2.2: h, trial break: a touched file is found by its modification time
ok INSTALL-2.3: a, the block is appended to the project's own text
ok INSTALL-2.3: b, a new template replaces only the lines between the markers
ok INSTALL-2.3: c, a file without a final newline gets one before the block
ok INSTALL-2.3: d, an empty file becomes the block alone
ok INSTALL-2.3: e, a CRLF file with a matching block is left alone
ok INSTALL-2.3: f, a hand-edited block is put back and the rest kept
ok INSTALL-2.3: g, a matching block in the middle is unchanged
ok INSTALL-2.3: h, lines that only look like markers are not markers
ok INSTALL-2.3: i, a begin marker without an end marker fails
ok INSTALL-2.3: j, an end marker before the begin marker fails
ok INSTALL-2.3: j, two complete blocks fail
ok INSTALL-2.4: a, settings without the entries fail and are not touched
ok INSTALL-2.4: b, settings that hold the entries are left alone
ok INSTALL-2.4: c, settings with the entries for another ref and a second ref key fail
ok INSTALL-2.4: d, settings that disable the plugin fail
ok INSTALL-2.4: e, an empty settings file is never overwritten
ok INSTALL-2.4: f, the settings setup wrote, in CRLF, are unchanged
ok INSTALL-2.4: g, settings.local.json is never read or written
ok INSTALL-2.5: a, without --ruleset the ruleset is skipped and gh is not asked
ok INSTALL-2.5: b, --ruleset creates the ruleset through protect-main.sh
ok INSTALL-2.5: c, --ruleset updates an existing ruleset
ok INSTALL-2.5: d, the options in the other order
ok INSTALL-2.5: e, two rulesets of the name fail the ruleset item only
ok INSTALL-3.1: a, the default ref is v and the version of plugin.json
ok INSTALL-3.1: b, the default follows plugin.json
ok INSTALL-3.1: c, no --ref means the default, not the pin already there
ok INSTALL-3.1: d, a missing or malformed version exits 2 and writes nothing
ok INSTALL-3.1: e, plugin.json is read only for the default
ok INSTALL-3.2: a, a new ref updates the settings and the workflows that name it
ok INSTALL-3.2: b, the same new ref again changes nothing
ok INSTALL-3.2: c, going back to the old ref is an update too
ok INSTALL-3.2: d, a commit and a branch are written as given
ok INSTALL-3.2: e, a workflow without the ref is created and then left alone
ok INSTALL-3.3: a, the ref of settings setup did not write moves, and nothing else
ok INSTALL-2.6: a, no .gitignore is created with the entry, after CLAUDE.md
ok INSTALL-2.6: b, the entry is appended to a .gitignore without it
ok INSTALL-2.6: c, a .gitignore with the entry is left alone
ok INSTALL-2.6: d, the other forms of the entry are recognised
ok INSTALL-2.6: e, an entry on a last line without a newline is seen
ok INSTALL-2.6: f, a last line without a newline is ended before the entry
ok INSTALL-2.6: g, a CRLF .gitignore gets the entry in CRLF
ok INSTALL-2.6: h, a CRLF .gitignore without a last newline gets a CRLF first
ok INSTALL-2.6: i, a CR does not hide the entry
ok INSTALL-2.6: j, an empty .gitignore becomes the entry alone
ok INSTALL-2.6: k, rules that are not the entry are not taken for it
ok INSTALL-2.6: l, the ending of the first line decides
ok INSTALL-2.6: m, only the top-level .gitignore counts and is written
ok INSTALL-2.6: n, a .gitignore that is a directory fails alone
ok INSTALL-2.7: a, a CRLF file gets the block in CRLF
ok INSTALL-2.7: b, a matching CRLF block is unchanged
ok INSTALL-2.7: c, the file v0.1.0 wrote is repaired to CRLF once
ok INSTALL-2.7: d, a repaired file keeps the text after the block
ok INSTALL-2.7: e, a stale CRLF block is put back in CRLF
ok INSTALL-2.7: f, a CRLF file without a final newline is ended with CRLF
ok INSTALL-2.7: g, a CRLF file is CRLF throughout, its LF-only lines included
ok INSTALL-2.7: h, an LF file stays LF
ok INSTALL-2.7: i, an LF file with a matching block is untouched
ok INSTALL-2.7: j, a new CLAUDE.md is LF whatever the template holds
ok INSTALL-2.7: k, the ending of the first line decides (LF)
ok INSTALL-2.7: l, half a block fails and the file is not touched
ok INSTALL-2.7: m, one blank line is added after a file that ends with one
ok INSTALL-2.7: n, an empty file becomes the block in LF
ok INSTALL-2.7: o, trial break: ends_crlf and entry_count can fail
```

## Behaviour of setup.sh

A recorder script, kept outside the repository, runs `setup.sh` in fresh
repositories with a stub `gh` and an empty `HOME`. For each case it records the
exit status, both outputs, every `gh` call with its arguments and input, the
path and checksum of every file outside `.git`, and which files were written.
The 15 cases are:

- a first and a second run, and a second run at another ref;
- a label that cannot be created, and a failing label list;
- labels in another letter case, near names, and names with special characters;
- `--ruleset` with and without an existing ruleset, and the default ref;
- `CLAUDE.md`, `.gitignore` and settings files the project already has;
- usage errors, an invalid ref, no repository, and Gimli's own repository.

Two recordings of the unchanged script were identical (`diff -r`). A copy with
one label colour changed by one character was reported as different.

One complete first run starts about 166 processes, counted by reading the
script: 83 of them for the labels.

Not recorded: write failures, targets that are not files, broken `CLAUDE.md`
markers, a failing `protect-main.sh`, a linked worktree, macOS and Linux.
