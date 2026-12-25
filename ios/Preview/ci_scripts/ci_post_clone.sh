#!/bin/sh
# Xcode Cloud runs this for the second app, whose project is one folder up (docs/preview-app.md). It
# gives a `next-*` tag build its number and its "What to test".
set -eu

if [ -z "${CI_TAG:-}" ]; then
  echo "Not a tag build; keeping Preview.xcconfig's numbers."
  exit 0
fi
case $CI_TAG in
  next-*) ;;
  *) echo "error: '$CI_TAG' isn't a next-* tag; this app is built from no other." >&2; exit 1 ;;
esac

cd "${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../../.." && pwd)}"
echo "CURRENT_PROJECT_VERSION = ${CI_BUILD_NUMBER:?Xcode Cloud sets CI_BUILD_NUMBER}" >ios/Preview/Version.xcconfig

# The clone is shallow, and the notes need the history back to the tag before. A missing note is no
# reason to lose a build.
remote=https://github.com/adit-rah/toll.git
git fetch --quiet --unshallow --tags "$remote" 2>/dev/null || git fetch --quiet --tags "$remote" ||
  echo "warning: couldn't fetch history"
mkdir -p ios/Preview/TestFlight
ios/Preview/ci_scripts/what-to-test.sh "$CI_TAG" >ios/Preview/TestFlight/WhatToTest.en-US.txt ||
  echo "Try what's on the list." >ios/Preview/TestFlight/WhatToTest.en-US.txt
cat ios/Preview/TestFlight/WhatToTest.en-US.txt
