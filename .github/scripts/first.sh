#!/bin/bash
# A train goes first. GitHub runs only so many of the repository's jobs at once, so branch runs of
# `ios` and `render` are cancelled, noted, and run again once the train's jobs have all started.
# Never main, a train, the lives, a train's samples or a release. It goes by the branch's name alone,
# so it holds for whoever pushed.
#
#   first.sh make-way            cancels and notes
#   first.sh wait <train> <sha>  until the train's jobs have all started, 10 minutes at most
#   first.sh again               runs the noted ones again; safe to repeat
set -euo pipefail
repo=${REPO:-adit-rah/toll}
noted=$(git rev-parse --path-format=absolute --git-common-dir)/cancelled-runs

make_way() {
  local workflow status id sha branch
  for workflow in ios.yml render.yml; do
    for status in pending queued in_progress; do
      gh api "repos/$repo/actions/workflows/$workflow/runs?status=$status&per_page=100" \
        --jq '.workflow_runs[] | "\(.id) \(.head_sha) \(.head_branch)"' || true
    done
  done | sort -u | while read -r id sha branch; do
    case $branch in "" | main | claude/train-* | claude/lives-* | claude/samples/*) continue ;; esac
    gh api -X POST "repos/$repo/actions/runs/$id/cancel" --silent || continue
    echo "$id $sha $branch" >>"$noted"
    echo "  made way: $branch, run again when the train has started"
  done
}

started() { # train, sha
  local id
  id=$(gh api "repos/$repo/actions/workflows/ios.yml/runs?head_sha=$2&per_page=10" \
    --jq "[.workflow_runs[] | select(.head_branch == \"$1\")][0].id // empty") || return 1
  [ -n "$id" ] || return 1
  # Jobs after `changes` appear only when it's done. `gate` comes last of all.
  [ "$(gh api "repos/$repo/actions/runs/$id/jobs?per_page=100" --jq '[.jobs[] | select(.name != "gate")]
    | any(.name != "changes") and all(.status == "in_progress" or .status == "completed")')" = true ]
}

wait_for() { # train, sha
  local tries
  for ((tries = 0; tries < 60; tries++)); do
    ! started "$1" "$2" || return 0
    # A push that changed nothing the workflow looks at starts no run, and a train needs its gate.
    if [ $tries = 6 ] && [ "$(gh api "repos/$repo/actions/runs?head_sha=$2&branch=$1" \
      --jq '[.workflow_runs[] | select(.name == "ios")] | length')" = 0 ]; then
      gh api -X POST "repos/$repo/actions/workflows/ios.yml/dispatches" -f "ref=$1" --silent || true
    fi
    sleep "${FIRST_WAIT:-10}"
  done
  echo "  the train's jobs haven't all started after 10 minutes" >&2
}

again() {
  [ -s "$noted" ] || return 0
  local id sha branch head left="" tries
  while read -r id sha branch; do
    head=$(gh api "repos/$repo/git/ref/heads/$branch" --jq .object.sha) || head=""
    # Pushed since: the newer run stands, and this one would cancel it.
    [ -z "$head" ] || [ "$head" = "$sha" ] || continue
    # A run takes a moment to end after it's cancelled.
    for ((tries = 0; tries < 6; tries++)); do
      if [ -n "$head" ] && { gh api -X POST "repos/$repo/actions/runs/$id/rerun-failed-jobs" --silent ||
        gh api -X POST "repos/$repo/actions/runs/$id/rerun" --silent; } 2>/dev/null; then
        echo "  running again: $branch"
        continue 2
      fi
      sleep "${FIRST_WAIT:-10}"
    done
    echo "  not run again: $branch (first.sh again)" >&2
    left+="$id $sha $branch"$'\n'
  done <"$noted"
  printf '%s' "$left" >"$noted"
}

case ${1:-} in
  make-way) make_way ;;
  wait) wait_for "${2:?}" "${3:?}" ;;
  again) again ;;
  *) echo "first.sh make-way | wait <train> <sha> | again" >&2; exit 2 ;;
esac
