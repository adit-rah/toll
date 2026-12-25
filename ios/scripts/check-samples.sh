#!/bin/bash
# A sample of a saved file that's in a released version may not change: phones have files like it.
#
#   ios/scripts/check-samples.sh [--test]
set -euo pipefail
SAMPLES=ios/Packages/Start/Tests/KeptTests/Samples

changed() {
  local newest
  newest=$(git tag --list 'v*' --sort=-v:refname | head -1)
  [ -z "$newest" ] || git diff --no-renames --diff-filter=a --name-only "$newest" HEAD -- $SAMPLES
}

if [ "${1:-}" = --test ]; then
  folder=$(mktemp -d); trap 'rm -rf "$folder"' EXIT; cd "$folder"
  git init -q; git config user.name test; git config user.email test@localhost
  save() { git add -A; git -c commit.gpgsign=false commit -qm x; }
  mkdir -p $SAMPLES/a.json; echo 1 >$SAMPLES/a.json/1.json; save
  echo 2 >$SAMPLES/a.json/1.json; save
  [ -z "$(changed)" ] || { echo "nothing was released yet"; exit 1; }
  git tag v0.9.0; echo 3 >$SAMPLES/a.json/1.json; save; git tag v0.10.0
  echo 1 >$SAMPLES/a.json/2.json; save
  [ -z "$(changed)" ] || { echo "a new one is fine"; exit 1; }
  echo 4 >$SAMPLES/a.json/1.json; save
  [ "$(changed)" = $SAMPLES/a.json/1.json ] || { echo "missed a change"; exit 1; }
  git rm -q $SAMPLES/a.json/1.json; save
  [ "$(changed)" = $SAMPLES/a.json/1.json ] || { echo "missed one that's gone"; exit 1; }
  echo "ok: the check on samples catches what it should"; exit
fi

cd "$(dirname "$0")/../.."
bad=$(changed)
[ -z "$bad" ] && { echo "ok: every released sample is as it was"; exit; }
echo "::error::Samples of released files changed. Put them back and run ios/scripts/new-sample.sh:"
echo "$bad"; exit 1
