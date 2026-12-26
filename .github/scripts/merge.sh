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
# The lock's code lands only as it was proven: .github/lock-proven names that tree of its sources.
lock=ios/Packages/Lock/Sources
if ! git diff --quiet "$main" "$head" -- $lock; then
  proven=$(git show "$head:.github/lock-proven" 2>/dev/null || true)
  [ "$(git rev-parse "$head:$lock")" = "$proven" ] ||
    { echo "no: $lock differs from main and from the proven tree" >&2; exit 1; }
fi
# The gate of the run on this branch. The same commit can have a run on another branch too, whose gate is
# skipped, and that one says nothing here.
run=$(gh api "repos/$repo/actions/workflows/ios.yml/runs?head_sha=$head&branch=$branch&per_page=50" \
  --jq '.workflow_runs | sort_by(.run_number) | last | .id // empty')
gate=
[ -z "$run" ] || gate=$(gh api "repos/$repo/actions/runs/$run/jobs?filter=latest&per_page=100" \
  --jq '[.jobs[] | select(.name == "gate") | .conclusion // .status] | unique | join(" ")')
[ "$gate" = success ] || { echo "no: gate is '${gate:-missing}' on ${head::8}" >&2; exit 1; }
git push origin "$head:refs/heads/main"
echo "main is ${head::8}"
