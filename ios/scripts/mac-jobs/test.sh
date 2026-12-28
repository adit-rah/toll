#!/bin/bash
# Runs one package's tests in the worktree it's started in. FILTER holds words, each a filter of its own.
set -uo pipefail
# Lists the features and the app's parts, on commits where that list is made and not committed.
[ ! -f ios/scripts/write-found.sh ] || sh ios/scripts/write-found.sh || exit 1
# A manifest may read files beside it, which SwiftPM's memory of it doesn't notice.
flags=(--manifest-cache none)
# Built for speed, as in test-rules.sh, or their made-up lives take minutes.
case $PACKAGE in Windows | Proof | Lock | Screens) flags+=(-c release -Xswiftc -enable-testing) ;; esac
[ -z "${JOBS:-}" ] || flags+=(--jobs "$JOBS")
for word in ${FILTER:-}; do flags+=(--filter "$word"); done
# Swift's own sandbox can't start inside this one.
exec swift test --disable-sandbox --package-path "ios/Packages/$PACKAGE" \
  --scratch-path "$PWD/build/tests/$PACKAGE" "${flags[@]}"
