# Releasing Gimli

Part of the [Gimli documentation](../README.md#documentation).

A release is a git tag `v<version>` on `main`, where `<version>` is the
`version` in [`.claude-plugin/plugin.json`](../.claude-plugin/plugin.json)
([Gimli's ADR 0010](adr/0010-gimli-as-a-plugin.md)). Repositories that use Gimli pin
that tag ([installing](installing.md)). Cutting a release is the owner's call.

1. In a pull request, set `version` in `.claude-plugin/plugin.json` to the new
   `x.y.z`. The pull request goes through the lifecycle like any change.
2. After it merges, tag the merge commit on `main` and push the tag:

   ```sh
   git tag v<version> <merge commit>
   git push origin v<version>
   ```

3. Write the release notes, which are what users read to see what changed:

   ```sh
   gh release create v<version> --generate-notes
   ```

   For the update, they link to
   [Pin, update and see what changed](installing.md#pin-update-and-see-what-changed):
   one run of the new release's setup script and one commit. They ask for no
   second run.

A tag is final: the ruleset [`protect-tags`](repository-settings.md#release-tags)
refuses to move or delete it. So check the commit before you push the tag. A
mistake is corrected with the next version.

The tag must equal `v` plus the `version` of the commit it points to;
`scripts/setup.sh` defaults its pin to that name.

The first tag, `v0.1.0`, is cut by the owner after
[#183](https://github.com/schalkje/Gimli/issues/183) merges.
