#!/bin/sh
# Xcode Cloud runs this after cloning (Apple's ci_scripts convention). Two kinds of tag build the app
# (docs/releasing.md):
#   vX.Y.Z        a founders' build, for TestFlight's internal testers only
#   store-vX.Y.Z  a store build, refused here while anything unfinished is in the app
# Either ships as version X.Y.Z, with Xcode Cloud's own run number as the build. When Apple never heard of
# a vX.Y.Z tag, .github/scripts/xcode-cloud.py asks for the same commit from `main`, and its tag is found
# here. Any other build keeps Base.xcconfig's values.
set -eu

root=${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../.." && pwd)}
"$root/ios/scripts/write-found.sh"

remote=https://github.com/adit-rah/toll.git
if [ -z "${CI_TAG:-}" ] && [ "${CI_BRANCH:-}" = main ]; then
  here=$(git -C "$root" rev-parse HEAD)
  CI_TAG=$(git ls-remote --tags "$remote" | sed -nE "s|^$here[[:space:]]+refs/tags/(v[0-9]+\\.[0-9]+\\.[0-9]+)\$|\\1|p" | head -1)
fi

if [ -z "${CI_TAG:-}" ]; then
  echo "Not a tag build; keeping Base.xcconfig's version."
  exit 0
fi

version=$(printf '%s' "$CI_TAG" | sed -nE 's/^(store-)?v([0-9]+\.[0-9]+\.[0-9]+)$/\2/p')
if [ -z "$version" ]; then
  echo "error: tag '$CI_TAG' is not vX.Y.Z or store-vX.Y.Z; refusing to upload a build with the wrong version." >&2
  exit 1
fi
case $CI_TAG in
  store-*) "$root/ios/scripts/check-unfinished.sh" --source ;;
esac

{
  echo "MARKETING_VERSION = $version"
  echo "CURRENT_PROJECT_VERSION = ${CI_BUILD_NUMBER:?Xcode Cloud sets CI_BUILD_NUMBER}"
} >"$root/ios/Config/Version.xcconfig"
echo "Version $version ($CI_BUILD_NUMBER) from tag $CI_TAG"

# "What to test", which Xcode Cloud reads from the folder beside the project. The clone is shallow, and
# the notes need the history back to the release before. A missing note is no reason to lose a build.
cd "$root"
git fetch --quiet --unshallow --tags "$remote" 2>/dev/null || git fetch --quiet --tags "$remote" ||
  echo "warning: couldn't fetch history"
mkdir -p ios/TestFlight
ios/ci_scripts/what-to-test.sh "$CI_TAG" >ios/TestFlight/WhatToTest.en-US.txt ||
  echo "Try what's on the first page." >ios/TestFlight/WhatToTest.en-US.txt
cat ios/TestFlight/WhatToTest.en-US.txt
