# Delta: installation

Part of the [change folder for #215](../../design.md). Changes to
[`docs/specs/installation/spec.md`](../../../../specs/installation/spec.md).

## ADDED

#### Scenario INSTALL-2.8: Templates name only what the target has

- **GIVEN** a git repository without `docs/` and `scripts/`
- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** the issue and pull request templates it writes name no path under
  `docs/` or `scripts/` except in a link to Gimli's repository at `v0.1.0`

#### Scenario INSTALL-3.4: The review plugin follows the ref

- **WHEN** `scripts/setup.sh --ref v0.1.0` runs
- **THEN** the review workflow checks out `schalkje/Gimli` at `v0.1.0` into
  `.gimli`, after the checkout of the repository itself
- **AND** its `plugin_marketplaces` is that folder and nothing else

## MODIFIED

### Requirement INSTALL-3: Pin and update a release

The settings `setup.sh` writes SHALL pin the `gimli` marketplace to the
`--ref` given, by default the `version` in `plugin.json` as `v<version>`, and
a run with another `--ref` SHALL change only the pinned ref in the settings,
the workflows and the links to Gimli in the issue and pull request templates,
also in settings it did not write that hold the Gimli entries with one `"ref"` key. The review plugin
SHALL come from Gimli at the same ref.

#### Scenario INSTALL-3.2: Update to another ref

- **GIVEN** a repository set up with `--ref v0.1.0`
- **WHEN** `scripts/setup.sh --ref v0.2.0` runs
- **THEN** the settings, and the workflows and the issue and pull request
  templates that name the ref, are
  reported `updated` and pin `v0.2.0`
- **AND** every other item is reported `unchanged`

## REMOVED

None.

## Retired by this change

None.
