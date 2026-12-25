#!/bin/bash
# Runs one package's tests in the worktree it's started in. FILTER holds words, each a filter of its own.
set -uo pipefail
flags=()
# Built for speed, as in test-rules.sh, or their made-up lives take minutes.
case $PACKAGE in Windows | Proof | Lock) flags+=(-c release -Xswiftc -enable-testing) ;; esac
[ -z "${JOBS:-}" ] || flags+=(--jobs "$JOBS")
for word in ${FILTER:-}; do flags+=(--filter "$word"); done
# Swift's own sandbox can't start inside this one.
exec swift test --disable-sandbox --package-path "ios/Packages/$PACKAGE" \
  --scratch-path "$PWD/build/tests/$PACKAGE" ${flags[@]+"${flags[@]}"}
