#!/bin/bash
# Puts a red nightly run where it's seen: one issue, opened when the run is red, commented on while it
# stays red, and closed by the next green one.
#
#   RUN=<url> FAILED="<job names>" nightly-issue.sh success|failure
set -euo pipefail
repo=${REPO:-adit-rah/toll}
title="The nightly run is red"
number=$(gh api "repos/$repo/issues?state=open&labels=team:software-engineering&per_page=100" \
  --jq "[.[] | select(.title == \"$title\" and (has(\"pull_request\") | not))][0].number // empty")

case ${1:?success or failure} in
  failure)
    said="Red: ${RUN:?}${FAILED:+
Jobs: $FAILED}"
    if [ -n "$number" ]; then
      gh api "repos/$repo/issues/$number/comments" -f body="$said" --silent
    else
      gh api "repos/$repo/issues" -f title="$title" -f body="$said" \
        -f "labels[]=team:software-engineering" -f "labels[]=P1" --silent
    fi ;;
  success)
    [ -n "$number" ] || exit 0
    gh api "repos/$repo/issues/$number/comments" -f body="Green again: ${RUN:?}" --silent
    gh api -X PATCH "repos/$repo/issues/$number" -f state=closed --silent ;;
  *) echo "nightly-issue.sh success|failure" >&2; exit 2 ;;
esac
