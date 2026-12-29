#!/usr/bin/env sh
# Protect the release tags: a tag v* cannot be moved or deleted, with no bypass
# for anyone. A new tag can still be made.
#
#   protect-tags.sh [<owner>/<repo>]   apply the ruleset and print it
#
# Defaults to the repository of the current directory. Idempotent: a second
# run updates the ruleset named protect-tags in place. Fails if more than one
# ruleset in the repository carries that name.
# See docs/repository-settings.md.

set -eu

. "$(dirname "$0")/lib.sh"

NAME=protect-tags

[ $# -le 1 ] || usage
case "${1:-}" in
  -h|--help) usage ;;
esac

REPO=${1:-}
if [ -z "$REPO" ]; then
  REPO=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
fi
case "$REPO" in
  */*/*|/*|*/|*[!A-Za-z0-9._/-]*) echo "$PROG: expected <owner>/<repo>, got '$REPO'" >&2; exit 2 ;;
  */*) ;;
  *) echo "$PROG: expected <owner>/<repo>, got '$REPO'" >&2; exit 2 ;;
esac

# Rulesets defined on this repository (not inherited) with this name.
IDS=$(gh api --paginate "repos/$REPO/rulesets?includes_parents=false" \
  --jq ".[] | select(.name == \"$NAME\") | .id")
COUNT=$(printf '%s\n' "$IDS" | grep -c . || true)

if [ "$COUNT" -gt 1 ]; then
  echo "$PROG: $COUNT rulesets named $NAME in $REPO; delete the extras by hand first. Ids:" $IDS >&2
  exit 1
fi

if [ "$COUNT" -eq 1 ]; then
  METHOD=PUT
  ENDPOINT="repos/$REPO/rulesets/$IDS"
else
  METHOD=POST
  ENDPOINT="repos/$REPO/rulesets"
fi

ID=$(gh api -X "$METHOD" "$ENDPOINT" --input - --jq .id <<JSON
{
  "name": "$NAME",
  "target": "tag",
  "enforcement": "active",
  "conditions": {
    "ref_name": { "include": ["refs/tags/v*"], "exclude": [] }
  },
  "rules": [
    { "type": "update" },
    { "type": "deletion" }
  ],
  "bypass_actors": []
}
JSON
)

if [ "$METHOD" = POST ]; then
  echo "Created ruleset $NAME (id $ID) on $REPO."
else
  echo "Updated ruleset $NAME (id $ID) on $REPO."
fi

# Print the result, so that a run is its own evidence.
echo "Ruleset:"
gh api "repos/$REPO/rulesets/$ID" \
  --jq '{id, name, target, enforcement, conditions, rules, bypass_actors}'
