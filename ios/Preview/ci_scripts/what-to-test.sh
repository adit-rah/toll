#!/bin/sh
# Prints TestFlight's "What to test" for a `next-*` tag, at most 5 lines: the merged commits' own words
# since the tag before it.
set -euf
tag=${1:?which tag}
changed=$(cd "$(dirname "$0")/../../../.github/scripts" && pwd)/what-changed.sh
cd "$(git rev-parse --show-toplevel)"
previous=$(git tag -l 'next-*' | sort | awk -v tag="$tag" '$0 < tag' | tail -1)
if [ -z "$previous" ]; then
  echo "The first build of this copy. Open a row on the list and try it."
  exit 0
fi
# shellcheck disable=SC2046
changes=$(git log --no-merges --format=%s "$previous..$tag" -- $("$changed" --preview-paths) |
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
