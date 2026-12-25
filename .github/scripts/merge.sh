#!/bin/bash
# Makes a branch main, if its `gate` is green and it already holds the newest main. Main then always
# builds, because the exact commit that passed is the one that lands.
#
#   .github/scripts/merge.sh claude/<what>
set -euo pipefail
branch=${1:?which branch}
repo=${REPO:-adit-rah/toll}
git fetch -q origin main "$branch"
main=$(git rev-parse origin/main); head=$(git rev-parse "origin/$branch")
git merge-base --is-ancestor "$main" "$head" || { echo "no: merge the newest main into $branch first" >&2; exit 1; }
[ "$main" != "$head" ] || { echo "nothing to merge"; exit 0; }
gate=$(gh api "repos/$repo/commits/$head/check-runs?check_name=gate&filter=latest" \
  --jq '[.check_runs[] | select(.app.slug == "github-actions") | .conclusion // .status] | unique | join(" ")')
[ "$gate" = success ] || { echo "no: gate is '${gate:-missing}' on ${head::8}" >&2; exit 1; }
git push origin "$head:refs/heads/main"
echo "main is ${head::8}"
