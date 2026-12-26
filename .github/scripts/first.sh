#!/bin/bash
# A train goes first. GitHub runs only so many of the repository's jobs at once, so branch runs of
# `ios` and `render` are cancelled, noted, and run again once the train's jobs have all started.
# Never main, a train, the lives, a train's samples or a release. It goes by the branch's name alone,
# so it holds for whoever pushed.
#
#   first.sh make-way            cancels and notes
#   first.sh seen <train> <sha>  until the train has a run, starting one if the push didn't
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

run_of() { # train, sha: the `ios` run for exactly that commit, or nothing
  gh api "repos/$repo/actions/workflows/ios.yml/runs?head_sha=$2&per_page=10" \
    --jq "[.workflow_runs[] | select(.head_branch == \"$1\")][0].id // empty"
}

# A push can start no run, and a train without one never gets its gate: after a minute with none,
# one is started by hand, and again each minute until a run is seen.
seen() { # train, sha
  local tries id
  for ((tries = 0; tries <= 36; tries++)); do
    if id=$(run_of "$1" "$2"); then
      [ -z "$id" ] || { echo "  its run: https://github.com/$repo/actions/runs/$id"; return 0; }
      if ((tries > 0 && tries % 6 == 0)); then
        echo "  no run for ${2::8} after $((tries / 6)) min: starting one by hand"
        gh api -X POST "repos/$repo/actions/workflows/ios.yml/dispatches" -f "ref=$1" --silent ||
          echo "  (GitHub refused)" >&2
      fi
    fi
    sleep "${FIRST_WAIT:-10}"
  done
  echo "NO RUN for $1 at $2: it has no gate. Start one: gh workflow run ios.yml -R $repo --ref $1" >&2
  return 1
}

started() { # train, sha
  local id
  id=$(run_of "$1" "$2") || return 1
  [ -n "$id" ] || return 1
  # Jobs after `changes` appear only when it's done. `gate` comes last of all.
  [ "$(gh api "repos/$repo/actions/runs/$id/jobs?per_page=100" --jq '[.jobs[] | select(.name != "gate")]
    | any(.name != "changes") and all(.status == "in_progress" or .status == "completed")')" = true ]
}

wait_for() { # train, sha
  local tries
  for ((tries = 0; tries < 60; tries++)); do
    ! started "$1" "$2" || return 0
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
  seen) seen "${2:?}" "${3:?}" ;;
  wait) wait_for "${2:?}" "${3:?}" ;;
  again) again ;;
  *) echo "first.sh make-way | seen <train> <sha> | wait <train> <sha> | again" >&2; exit 2 ;;
esac
