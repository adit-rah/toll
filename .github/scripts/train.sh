#!/bin/bash
# Builds a train in one command: from the newest main, merges each branch in the order named, checks the
# walls and pushes. A conflict or a broken wall is named and nothing is pushed. Your checkout isn't
# touched. Then it shows which runs hold or wait for a Mac, so you can choose what to stop: it cancels
# nothing itself.
#
#   .github/scripts/train.sh claude/train-<n> claude/<what> [claude/<what> …]
#   .github/scripts/train.sh line        only the Mac line
set -euo pipefail
repo=${REPO:-adit-rah/toll}

line() {
  echo "Runs on a Mac or waiting for one:"
  local status id found=""
  for status in in_progress queued; do
    for id in $(gh api "repos/$repo/actions/runs?status=$status&per_page=100" --jq '.workflow_runs[].id'); do
      found+=$(gh api "repos/$repo/actions/runs/$id/jobs?per_page=100" --jq '.jobs[]
        | select((.status == "in_progress" or .status == "queued") and any(.labels[]; startswith("macos")))
        | "  \(if .status == "queued" then "waiting" else "running" end) \(((now - (.created_at | fromdate)) / 60) | floor) min  \(.head_branch)  \(.name)  \(.html_url)"')$'\n'
    done
  done
  grep . <<<"$found" | sort -u || echo "  none"
}

[ "${1:-}" != line ] || { line; exit; }
[ $# -ge 2 ] || { echo "train.sh claude/train-<n> claude/<what> [claude/<what> …]" >&2; exit 2; }
train=$1; shift
case $train in claude/train-*) ;; *) echo "no: a train is named claude/train-…" >&2; exit 2 ;; esac

git fetch -q origin
! git rev-parse -q --verify "origin/$train" >/dev/null || { echo "no: $train is already there" >&2; exit 1; }
for branch in "$@"; do
  git rev-parse -q --verify "origin/$branch" >/dev/null || { echo "no: origin has no $branch" >&2; exit 1; }
done

top=$(git rev-parse --show-toplevel)
dir=$(mktemp -d)
trap 'cd "$top"; git worktree remove --force "$dir/train" 2>/dev/null || true; rm -rf "$dir"' EXIT
git worktree add -q --detach "$dir/train" origin/main
cd "$dir/train"
for branch in "$@"; do
  if ! said=$(git merge -q --no-ff -m "Merge $branch" "origin/$branch" 2>&1); then
    files=$(git diff --name-only --diff-filter=U)
    echo "no: $branch conflicts, nothing pushed" >&2
    echo "${files:-$said}" | sed 's/^/  /' >&2
    exit 1
  fi
  echo "merged $branch"
done
python3 ios/scripts/check-walls.py || { echo "no: the walls, nothing pushed" >&2; exit 1; }
git push -q origin "HEAD:refs/heads/$train"
echo "$train is $(git rev-parse --short=8 HEAD): merge.sh $train when its gate is green"
line || echo "  (GitHub didn't say)"
