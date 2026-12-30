#!/usr/bin/env sh
# Protect the release tags: a tag v* cannot be moved or deleted, and no branch v*
# can be made or changed, as git takes a branch before a tag of the same name. No
# bypass for anyone. A new tag can still be made.
#
#   protect-tags.sh [<owner>/<repo>]   apply the two rulesets and print them
#
# Defaults to the repository of the current directory. Idempotent: a second
# run updates the rulesets protect-tags and protect-tag-names in place. Fails,
# before it changes anything, if a name is there more than once.
# See docs/repository-settings.md.

set -eu

. "$(dirname "$0")/lib.sh"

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

# id_of <name>: the id of the ruleset with this name defined on this repository (not
# inherited), or nothing.
id_of() {
  _ids=$(gh api --paginate "repos/$REPO/rulesets?includes_parents=false" \
    --jq ".[] | select(.name == \"$1\") | .id") || exit
  if [ "$(printf '%s\n' "$_ids" | grep -c .)" -gt 1 ]; then
    echo "$PROG: more than one ruleset named $1 in $REPO; delete the extras by hand first. Ids:" $_ids >&2
    exit 1
  fi
  printf '%s' "$_ids"
}

# apply <name> <id or nothing> <target> <refs> <rule> <rule>: create or replace the
# ruleset, and print it, so that a run is its own evidence.
apply() {
  if [ -n "$2" ]; then
    _done=Updated; _method=PUT; _to="repos/$REPO/rulesets/$2"
  else
    _done=Created; _method=POST; _to="repos/$REPO/rulesets"
  fi
  _id=$(gh api -X "$_method" "$_to" --input - --jq .id <<JSON
{
  "name": "$1",
  "target": "$3",
  "enforcement": "active",
  "conditions": {
    "ref_name": { "include": ["$4"], "exclude": [] }
  },
  "rules": [
    { "type": "$5" },
    { "type": "$6" }
  ],
  "bypass_actors": []
}
JSON
  )
  echo "$_done ruleset $1 (id $_id) on $REPO."
  echo "Ruleset:"
  gh api "repos/$REPO/rulesets/$_id" \
    --jq '{id, name, target, enforcement, conditions, rules, bypass_actors}'
}

TAGS=$(id_of protect-tags)
NAMES=$(id_of protect-tag-names)
apply protect-tags "$TAGS" tag 'refs/tags/v*' update deletion
apply protect-tag-names "$NAMES" branch 'refs/heads/v*' creation update
