# Test design: Pin the review plugin and the template links

Part of the [change folder for #215](design.md).

The cases for `scripts/tests/setup_test.sh`. The test author and the code
author both work from this file.

## Shared fixtures and conventions

### The templates and their links

- "The templates" are every file in `.github/ISSUE_TEMPLATE/` and
  `.github/PULL_REQUEST_TEMPLATE.md`.
- In the sources, a link to Gimli is the full URL
  `https://github.com/schalkje/Gimli/blob/main/<path>`. They hold no
  `__GIMLI_REF__` and no version number.
- `work-item.yml` links `docs/lifecycle.md` and `docs/risk-assessment.md`.
  `PULL_REQUEST_TEMPLATE.md` links those two and `scripts/trace.sh`.
  `config.yml` has no link and does not change.
- A path under `docs/` or `scripts/` stands only inside such a URL. Link text
  and comments do not spell it: write `[Gimli's lifecycle](<URL>)` or the bare
  URL, never `[docs/lifecycle.md](<URL>)`.
- When it writes the templates, `setup.sh` replaces every
  `schalkje/Gimli/blob/main/` by `schalkje/Gimli/blob/<ref>/`, with `<ref>` as
  given. It does this in the templates only, not in the workflows,
  `CLAUDE.gimli.md` or the settings. No workflow template holds a `blob/`
  link today. `CLAUDE.gimli.md` keeps its link to `main`.

### A local path

A written template names a local path if `docs/` or `scripts/` is left after
every link at the ref is removed. The test's checker, for ref `v0.1.0`:

```sh
no_local_path() {
  ! sed 's|https://github\.com/schalkje/Gimli/blob/v0\.1\.0/[A-Za-z0-9._/#-]*||g' "$1" |
    grep -qE 'docs/|scripts/'
}
```

So a link to `main` or to another ref counts as a local path.

### The review workflow

`templates/workflows/claude-code-review.yml` holds these lines, in this order,
with this indentation. `<checkout>` is
`actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1`.

```yaml
    steps:
      - uses: <checkout>
        with:
          fetch-depth: 1

      - name: Check out Gimli at the pinned ref
        uses: <checkout>
        with:
          repository: schalkje/Gimli
          ref: "__GIMLI_REF__"
          path: .gimli
          fetch-depth: 1
          persist-credentials: false

      - uses: anthropics/claude-code-action@
```

The last line goes on with the action's pin, which does not change. The
marketplace line is exactly (ten spaces first):

```yaml
          plugin_marketplaces: "${{ github.workspace }}/.gimli"
```

- It is the only line of the file that holds `plugin_marketplaces:`.
- The file holds `schalkje/Gimli.git` nowhere, comments included.
- The wording of the header comment is free within these two rules.

The test's checker, `review_pinned <file>`, succeeds if the file holds the
block above, with `v0.1.0` for `__GIMLI_REF__`, as one substring (slurp and a
quoted `case` pattern), and the two marketplace rules hold. It reads
`<checkout>` from the first `- uses: actions/checkout@` line of
`$ROOT/templates/workflows/ci.yml`, so a pin update needs no test edit.

### Changes to the existing test

- `render`: for a source matching `*/.github/ISSUE_TEMPLATE/*` or
  `*/.github/PULL_REQUEST_TEMPLATE.md`, also replace
  `schalkje/Gimli/blob/main/` by `schalkje/Gimli/blob/<ref>/`. `files_ok`,
  `same_as_render` and the parent's `$P/rendered` then follow.
- New helper beside `refd`: list the templates of `$PL` whose source holds
  `schalkje/Gimli/blob/main/`, as paths from the top level. Today:
  `.github/ISSUE_TEMPLATE/work-item.yml` and `.github/PULL_REQUEST_TEMPLATE.md`.
- `exp_update` adds those templates as `updated`, and `upd_paths` adds them as
  `./` paths. INSTALL-3.1 c and INSTALL-3.2 a to e follow through these.
- `refd` finds `claude-code-review.yml` by itself once it holds the ref.
- INSTALL-2.1 e: write the existing PR template with
  `render "$ROOT/.github/PULL_REQUEST_TEMPLATE.md" v0.1.0`, not with `tr`.
  The plain source would now be `updated`.
- The messages and descriptions that say "settings and workflows" add the
  templates. The header comment adds INSTALL-2.8, INSTALL-3.4 and this file.
- The number of item lines stays 23.

## Cases

### INSTALL-2.8: Templates name only what the target has

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `first_run`: a fresh repository, so no `docs/` and `scripts/`, set up with `--ref v0.1.0` | `no_local_path` succeeds for every written template. `work-item.yml` holds `https://github.com/schalkje/Gimli/blob/v0.1.0/` followed by `docs/lifecycle.md` and by `docs/risk-assessment.md`; the PR template holds it followed by each of those and by `scripts/trace.sh`. No written template holds `blob/main/` |
| b | trial break | Three one-line files: `see docs/lifecycle.md`; a `blob/main/docs/lifecycle.md` URL; a `blob/v0.1.0/docs/lifecycle.md` URL | `no_local_path` fails for the first two and succeeds for the third |

### INSTALL-3.2: Update to another ref

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | The existing case a: `--ref v0.1.0`, then `--ref v0.2.0` | Status 0. `updated`: `.claude/settings.json`, `ci.yml`, `claude-code-review.yml`, `work-item.yml`, the PR template. Every other item `unchanged`, `config.yml` too; the ruleset `skipped`. Only those five files change. Add: `work-item.yml` and the PR template each hold `schalkje/Gimli/blob/v0.2.0/docs/lifecycle.md`, and no `v0.1.0` is left |

Cases b to e stay, with the changes of `exp_update` and `upd_paths`. Case d
covers a ref with `/` in the links.

### INSTALL-3.4: The review plugin follows the ref

Implemented by: T3.

| Case | Kind | Given (fixture) | Expected |
|---|---|---|---|
| a | normal | `first_run` | `review_pinned` succeeds for the written `.github/workflows/claude-code-review.yml` |
| b | trial break | A copy of that file with the marketplace value replaced by `"https://github.com/schalkje/Gimli.git"` | `review_pinned` fails |
