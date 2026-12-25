#!/bin/bash
# Builds a train in one command: from the newest main, merges each branch in the order named, checks the
# walls and pushes. A conflict or a broken wall is named and nothing is pushed. Your checkout isn't
# touched. Then it shows which runs hold or wait for a Mac, so you can choose what to stop: it cancels
# nothing itself.
#
#   .github/scripts/train.sh claude/train-<n> claude/<what> [claude/<what> …]
#   .github/scripts/train.sh line        only the Mac line
#   .github/scripts/train.sh hold        cancels the waiting picture runs of branches from before the
#                                        mac-side lines, which would take every Mac, and notes them
#   .github/scripts/train.sh release     runs the noted ones again, once the train's build has a Mac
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

# A run uses its own commit's workflow, so only cancelling keeps an old one out of the way.
hold() {
  local held id sha
  held=$(git rev-parse --git-common-dir)/held-renders
  git fetch -q origin
  gh api "repos/$repo/actions/workflows/render.yml/runs?status=queued&per_page=100" \
    --jq '.workflow_runs[] | "\(.id) \(.head_sha) \(.head_branch)"' |
    while read -r id sha branch; do
      # A commit that can't be read here is left alone.
      said=$(git show "$sha:.github/workflows/render.yml" 2>/dev/null) || continue
      case $said in *mac-side-*) continue ;; esac
      gh api -X POST "repos/$repo/actions/runs/$id/cancel" --silent || continue
      echo "$id" >>"$held"
      echo "held $id  $branch"
    done
}

release() {
  local held id left=""
  held=$(git rev-parse --git-common-dir)/held-renders
  [ -s "$held" ] || { echo "nothing is held"; return; }
  for id in $(sort -u "$held"); do
    if gh api -X POST "repos/$repo/actions/runs/$id/rerun" --silent; then echo "running again: $id"
    else echo "not run again: $id" >&2; left+="$id"$'\n'; fi
  done
  printf '%s' "$left" >"$held"
}

case ${1:-} in line | hold | release) "$1"; exit ;; esac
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
