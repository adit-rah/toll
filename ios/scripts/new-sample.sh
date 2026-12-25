#!/bin/bash
# Writes a sample of each saved file whose shape has changed (docs/saved-data.md). A sample that's in a
# released version stays, and the new one gets the next number. Otherwise the newest is replaced.
# train.sh runs it for each train, so a branch has no need to.
#
#   ios/scripts/new-sample.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
SAMPLES=ios/Packages/Start/Tests/KeptTests/Samples
git fetch -q --tags origin || echo "The newest release may be missing: it couldn't be fetched." >&2
newest=$(git tag --list 'v*' --sort=-v:refname | awk 'NR==1')
RELEASED_SAMPLES=$([ -z "$newest" ] || git ls-tree -r --name-only "$newest" -- $SAMPLES)
export RELEASED_SAMPLES
[ ! -x ios/scripts/write-found.sh ] || ios/scripts/write-found.sh
swift test --manifest-cache none ${SHARED_BUILD:+--scratch-path "$SHARED_BUILD"} \
  --package-path ios/Packages/Start --filter theNewestSampleIsTodaysShape
git status --short -- $SAMPLES
