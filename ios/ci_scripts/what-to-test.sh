#!/bin/sh
# Prints TestFlight's "What to test" for a release tag, at most 5 lines: the merged commits' own words
# since the release before it.
set -eu
tag=${1:?which tag}
cd "$(git rev-parse --show-toplevel)"
previous=$(git tag -l 'v[0-9]*' --merged "$tag" | grep -vx "$tag" | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -1)
if [ -z "$previous" ]; then
  echo "Try what's on the first page."
  exit 0
fi
changes=$(git log --no-merges --format=%s "$previous..$tag" -- ios ':!ios/scripts' ':!ios/Packages/*/Tests' |
  grep -v '^Failing test' | sed 's/ (#[0-9]*)$//' | cut -c1-200)
if [ -z "$changes" ]; then
  echo "Nothing new to try since the last build."
  exit 0
fi
count=$(printf '%s\n' "$changes" | wc -l | tr -d ' ')
if [ "$count" -le 5 ]; then
  printf '%s\n' "$changes"
else
  printf '%s\n' "$changes" | head -4
  echo "And $((count - 4)) more changes."
fi
