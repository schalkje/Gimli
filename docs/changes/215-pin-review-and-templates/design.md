# Design: Pin the review plugin and the template links in a target repository

Part of the [change folders](../README.md).

- **Issue:** #215, the proposal: goal, scope and acceptance criteria.
- **Plan:** the `## Plan` comment on #215, with the Tests table and the
  risk assessment.
- **Tasks:** [`tasks.md`](tasks.md).
- **Spec deltas:** [installation](specs/installation/delta.md).

## Approach

`setup.sh` fills in the ref in the workflows it writes. Two things it writes
do not follow the ref: the review workflow's marketplace, which is Gimli's
default branch, and the issue and pull request templates, which name Gimli's
files by a path the target does not have.

The review action accepts a marketplace as an `https` URL that ends in `.git`,
or as a local path. A URL with `#<ref>` is refused
(`base-action/src/install-plugins.ts` at the pinned `cc98b3a`). So the review
workflow does what the CI workflow does: it checks out Gimli at the ref into
`.gimli/`, and gives the action that folder.

The templates serve Gimli's own repository too, so they cannot hold
`__GIMLI_REF__`. They link to Gimli's files on `main`, and setup replaces
`schalkje/Gimli/blob/main/` by `schalkje/Gimli/blob/<ref>/` when it writes
them.

## Decisions

1. **A checkout at the ref, given as an absolute path.** The step has the
   same form as in `templates/workflows/ci.yml`, after the checkout of the
   pull request, so a pull request that brings a `.gimli/` of its own cannot
   replace the plugin: the checkout empties the folder first. The value is
   `${{ github.workspace }}/.gimli`. Tried by hand: `claude plugin
   marketplace add <path>` on a clone of v0.3.0 and
   `claude plugin install code-review@gimli` install the vendored plugin.
2. **An update of the ref changes the review workflow.** The action skips a
   pull request that changes its own workflow file, so the pull request that
   moves the ref is reviewed locally, as Review already does for such a
   change. That is the price of the pin, and the installing guide says it.
3. **Links to `main` in the source, pinned on writing.** One source stays for
   both uses, and a reader of Gimli's own templates gets working links.

## Where it lands

- `templates/workflows/claude-code-review.yml`: the checkout step, the
  marketplace path and the header comment.
- `.github/ISSUE_TEMPLATE/work-item.yml`, `.github/PULL_REQUEST_TEMPLATE.md`:
  links to Gimli's documents and `trace.sh` instead of local paths.
- `scripts/setup.sh`: pins those links; its header says so.
- `docs/specs/installation/spec.md`: the [delta](specs/installation/delta.md).
- `docs/workflow-dependencies.md`: "What the review loads", for a target.
- `docs/installing.md`: "Pin, update and see what changed" and "What the
  target workflows do".

## Risks

- The workflow holds the review token. The new step keeps no credentials and
  reads one public repository at the ref the target already trusts for CI.
- A ref older than the vendored plugin would leave the review without it.
  Every release, v0.1.0 included, has it.
- The workflow cannot run on Gimli's own pull requests. The first run in a
  target repository after the next release is the first real one; the limit
  goes in the pull request body.
