#!/bin/bash
# Writes a sample of each saved file whose shape has changed (docs/saved-data.md). A sample that's in a
# released version stays, and the new one gets the next number. Otherwise the newest is replaced.
#
#   ios/scripts/new-sample.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
SAMPLES=ios/Packages/Start/Tests/KeptTests/Samples
git fetch -q --tags origin || echo "The newest release may be missing: it couldn't be fetched." >&2
newest=$(git tag --list 'v*' --sort=-v:refname | awk 'NR==1')
RELEASED_SAMPLES=$([ -z "$newest" ] || git ls-tree -r --name-only "$newest" -- $SAMPLES)
export RELEASED_SAMPLES
ios/scripts/write-found.sh
swift test --package-path ios/Packages/Start --filter theNewestSampleIsTodaysShape
git status --short -- $SAMPLES
