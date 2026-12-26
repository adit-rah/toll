#!/bin/bash
# Builds a train in one command: from the newest main, merges each branch in the order named, checks the
# walls and pushes. Where two branches only added to the same list, join.py keeps both. A branch that
# still conflicts, or breaks a wall, is left out and named for its owner; the rest go on. Samples of saved
# files are the train's own to write (keep_samples, write_samples). Your checkout isn't
# touched. Then it shows which runs hold or wait for a Mac, so you can choose what to stop: it cancels
# nothing itself.
#
#   .github/scripts/train.sh claude/train-<n> claude/<what> [claude/<what> …]
#   DRY=1 …                              says what would be merged, and pushes nothing
#   .github/scripts/train.sh line        only the Mac line
#   .github/scripts/train.sh join <ref>  merges <ref> into your own branch, joining the same lists
#   .github/scripts/train.sh hold        cancels the waiting picture runs of branches from before the
#                                        mac-side lines, which would take every Mac, and notes them
#   .github/scripts/train.sh release     runs the noted ones again, once the train's build has a Mac
set -euo pipefail
repo=${REPO:-adit-rah/toll}
here=$(cd "$(dirname "$0")" && pwd)

# git merge, with join.py for the files listed in .github/joins.
joining() {
  git -c merge.join.driver="python3 '$here/join.py' %O %A %B %P" -c core.attributesFile="$here/../joins" merge "$@"
}

samples=ios/Packages/Start/Tests/KeptTests/Samples
# Only a train writes the samples of saved files. Whatever a branch did to those of a file the train
# started with is dropped; those of a file that's new come in with it.
keep_samples() { # what the train was before the merge, what it started as
  { git diff --cached --name-only "$1" -- $samples; git diff --name-only --diff-filter=U -- $samples; } |
    sort -u | while read -r path; do
    name=${path#"$samples/"}
    if git cat-file -e "$2:$samples/${name%%/*}" 2>/dev/null; then
      if git cat-file -e "$1:$path" 2>/dev/null; then git checkout -q "$1" -- "$path"
      else git rm -q -f -- "$path" >/dev/null; fi
    elif [ -n "$(git ls-files -u -- "$path")" ]; then
      git checkout -q --theirs -- "$path" && git add -- "$path"
    fi
  done
}

# Writes the samples the finished train is missing, and commits them. GitHub's Linux does it, on a
# branch of its own, claude/samples/<the train's name>: nothing is built here.
write_samples() {
  local temp sha said="" tries
  [ -x ios/scripts/new-sample.sh ] || return 0
  if [ ! -f .github/workflows/samples.yml ]; then
    ios/scripts/new-sample.sh >/dev/null || return 1
    git add -A -- $samples
    git diff --cached --quiet || git commit -qm "The samples of what's saved, written for this train"
    return 0
  fi
  temp=claude/samples/${train#claude/}
  sha=$(git rev-parse HEAD)
  echo "writing the samples on GitHub (a few minutes)…"
  git push -q -f origin "HEAD:refs/heads/$temp" || return 1
  for ((tries = 0; tries < 90; tries++)); do
    said=$(gh api "repos/$repo/actions/workflows/samples.yml/runs?head_sha=$sha&per_page=1" \
      --jq '.workflow_runs[0] | select(.status == "completed") | "\(.conclusion) \(.html_url)"') || said=""
    [ -z "$said" ] || break
    sleep "${SAMPLES_WAIT:-10}"
  done
  case $said in
    success*) git fetch -q origin "$temp" && git merge -q --ff-only FETCH_HEAD ;;
    *) echo "  ${said:-the run did not end}" >&2 ;;
  esac
  case $said in success*) ;; *) return 1 ;; esac
}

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

case ${1:-} in
  line | hold | release) "$1"; exit ;;
  join) joining --no-edit "${2:?train.sh join <ref>}"; exit ;;
esac
[ $# -ge 2 ] || { echo "train.sh claude/train-<n> claude/<what> [claude/<what> …]" >&2; exit 2; }
train=$1; shift
case $train in claude/train-*) ;; *) echo "no: a train is named claude/train-…" >&2; exit 2 ;; esac

git fetch -q origin || git fetch -q origin # another session may be fetching
! git rev-parse -q --verify "origin/$train" >/dev/null || { echo "no: $train is already there" >&2; exit 1; }
for branch in "$@"; do
  git rev-parse -q --verify "origin/$branch" >/dev/null || { echo "no: origin has no $branch" >&2; exit 1; }
done

top=$(git rev-parse --show-toplevel)
dir=$(mktemp -d)
trap 'cd "$top"; git worktree remove --force "$dir/train" 2>/dev/null || true; rm -rf "$dir"' EXIT
git worktree add -q --detach "$dir/train" "${FROM:-origin/main}"
cd "$dir/train"
base=$(git rev-parse HEAD)
export JOINED="$dir/joined"
left=""
took=0
for branch in "$@"; do
  : >"$JOINED"
  before=$(git rev-parse HEAD)
  # A branch from before each feature had its own file says it in the shared lists: moved on the way in.
  if ! from=$(python3 "$here/move-lists.py" strip "origin/$branch" "$dir/moved" 2>"$dir/err"); then
    left+="  $branch: its lists couldn't be moved: $(tail -1 "$dir/err")"$'\n'
    continue
  fi
  said=$(joining -q --no-ff --no-commit -m "Merge $branch" "$from" 2>&1) && merged=1 || merged=""
  if git rev-parse -q --verify MERGE_HEAD >/dev/null; then
    keep_samples "$before" "$base"
    if [ -z "$(git ls-files -u)" ]; then git commit -q --no-edit && merged=1; else merged=""; fi
  fi
  if [ -z "$merged" ]; then
    files=$(git diff --name-only --diff-filter=U)
    git merge --abort 2>/dev/null || git reset -q --hard "$before"
    left+="  $branch: conflicts in $(echo ${files:-$said})"$'\n'
    continue
  fi
  if ! python3 "$here/move-lists.py" apply "$dir/moved" 2>"$dir/err"; then
    git reset -q --hard "$before"
    left+="  $branch: its lists couldn't be moved: $(tail -1 "$dir/err")"$'\n'
    continue
  fi
  git diff --cached --quiet || git commit -q --amend --no-edit
  # A joined list may need its lines broken again.
  joined=$(grep '\.swift$' "$JOINED" | sort -u || true)
  if [ -n "$joined" ] && command -v swift >/dev/null; then
    if ! swift format --in-place $joined >/dev/null 2>&1; then
      git reset -q --hard "$before"
      left+="  $branch: joined, these don't parse: $(echo $joined)"$'\n'
      continue
    fi
    git diff --quiet || git commit -qam "Merge $branch: joined lists laid out again"
  fi
  # Every manifest the merge touched has to load.
  broken=""
  for manifest in $(git diff --name-only "$before" HEAD -- 'ios/Packages/*/Package.swift'); do
    command -v swift >/dev/null && [ -f "$manifest" ] || continue
    swift package --manifest-cache none --package-path "${manifest%/*}" dump-package >/dev/null 2>&1 || broken+=" $manifest"
  done
  if [ -n "$broken" ]; then
    git reset -q --hard "$before"
    left+="  $branch: these don't load:$broken"$'\n'
    continue
  fi
  if ! said=$(python3 ios/scripts/check-walls.py 2>&1); then
    git reset -q --hard "$before"
    left+="  $branch: breaks a wall: $(grep -m1 error <<<"$said" | sed 's/^::error:://' || true)"$'\n'
    continue
  fi
  took=$((took + 1))
  echo "merged $branch$([ ! -s "$JOINED" ] || echo ", joining $(sort -u "$JOINED" | sed 's|.*/||' | tr '\n' ' ')")"
done
[ -z "$left" ] || printf 'left out, for their owners (merge the train or main into the branch):\n%s' "$left" >&2
[ $took -gt 0 ] || { echo "no: nothing to push" >&2; exit 1; }
[ -z "${DRY:-}" ] || { echo "not pushed, and no samples written: $(git rev-parse HEAD)"; exit 0; }
# The samples are written by a job too, so way is made before them. Whatever happens next, what was
# cancelled is run again.
trap 'bash "$here/first.sh" again || true; cd "$top"; git worktree remove --force "$dir/train" 2>/dev/null || true; rm -rf "$dir"' EXIT
bash "$here/first.sh" make-way || echo "  (GitHub didn't say what is running)" >&2
write_samples || echo "no samples were written: the train's gate will say which are missing" >&2
git push -q origin "HEAD:refs/heads/$train"
echo "$train is $(git rev-parse --short=8 HEAD): merge.sh $train when its gate is green"
bash "$here/first.sh" seen "$train" "$(git rev-parse HEAD)" || exit 1
bash "$here/first.sh" wait "$train" "$(git rev-parse HEAD)"
line || echo "  (GitHub didn't say)"
