# Tasks: let a project choose which systems its CI runs on

Part of the [change folder for #339](design.md). Statuses are `todo`, `done`
and `deferred`; Build updates a task's status in the same commit that
completes it. The format is in
[`docs/changes/README.md`](../README.md#tasksmd).

| Stream | Tasks | Concern |
|---|---|---|
| A | T1, T2, T4 | the cases, the script and the final review |
| B | T3 | the spec and the guides |

### T1: Test design

- **Stream:** A
- **Depends on:** none
- **Kind:** test-design
- **Complexity:** medium
- **Owns:** `docs/changes/339-ci-systems/test-design.md`
- **Covers:** INSTALL-2.9, INSTALL-2.10, INSTALL-2.11, INSTALL-2.12, INSTALL-2.13
- **Status:** done

The cases of `setup_test.sh` with exact `os:` lines, messages and statuses, a CRLF `ci.yml` included.

### T2: The option in setup

- **Stream:** A
- **Depends on:** T1
- **Kind:** implement
- **Complexity:** medium
- **Owns:** `scripts/setup.sh`, `scripts/tests/setup_test.sh`, `templates/workflows/ci.yml`
- **Covers:** INSTALL-2.9, INSTALL-2.10, INSTALL-2.11, INSTALL-2.12, INSTALL-2.13
- **Status:** todo

Writes the option, the reading back and their tests, and corrects the header of the template.

### T3: The spec and the guides

- **Stream:** B
- **Depends on:** none
- **Kind:** docs
- **Complexity:** medium
- **Owns:** `docs/specs/installation/spec.md`, `docs/installing.md`, `scripts/README.md`, `skills/setup/SKILL.md`
- **Covers:** INSTALL-2.9, INSTALL-2.10, INSTALL-2.11, INSTALL-2.12, INSTALL-2.13
- **Status:** todo

Applies the delta and describes the option, that it is kept, and what to do with a required check of a dropped system.

### T4: Final review

- **Stream:** A
- **Depends on:** T2, T3
- **Kind:** review
- **Complexity:** medium
- **Owns:** none
- **Covers:** none
- **Status:** todo

Reads the whole change against the spec and the design: that no run narrows or widens the systems without being asked.
