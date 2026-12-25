#!/bin/bash
# A sample of a saved file that's in a released version may not change: phones have files like it.
#
#   ios/scripts/check-samples.sh [--test]
set -euo pipefail
SAMPLES=ios/Packages/Start/Tests/KeptTests/Samples

# A checkout may have no tags and no history, and only the newest release is needed. Where the history is
# whole it's left whole.
fetched() {
  local newest shallow=
  newest=$(git ls-remote --tags --refs --sort=-v:refname origin 'v*' | awk 'NR==1 {sub("refs/tags/", "", $2); print $2}')
  [ -n "$newest" ] || return 0
  git rev-parse -q --verify "refs/tags/$newest" >/dev/null && return
  [ "$(git rev-parse --is-shallow-repository)" = false ] || shallow=--depth=1
  git fetch -q $shallow origin "refs/tags/$newest:refs/tags/$newest"
}
changed() {
  local newest
  newest=$(git tag --list 'v*' --sort=-v:refname | awk 'NR==1')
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
  # As CI has it: the last commit, and no tags.
  git clone -q --depth=1 --no-tags "file://$folder" "$folder/shallow"; cd "$folder/shallow"
  fetched
  [ "$(git tag)" = v0.10.0 ] || { echo "the newest release wasn't fetched"; exit 1; }
  [ "$(changed)" = $SAMPLES/a.json/1.json ] || { echo "missed a change in a shallow checkout"; exit 1; }
  echo "ok: the check on samples catches what it should"; exit
fi

cd "$(dirname "$0")/../.."
fetched
bad=$(changed)
[ -z "$bad" ] && { echo "ok: every released sample is as it was"; exit; }
echo "::error::Samples of released files changed. Put them back and run ios/scripts/new-sample.sh:"
echo "$bad"; exit 1
