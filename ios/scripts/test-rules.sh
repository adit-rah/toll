#!/bin/bash
# Runs the tests of every package that has some, or of those named, up to 4 at once.
#
#   ios/scripts/test-rules.sh [Package …]
set -uo pipefail
cd "$(dirname "$0")/../Packages"
[ $# -gt 0 ] || set -- $(for tests in */Tests; do echo "${tests%/Tests}"; done)
LOGS=$(mktemp -d); export LOGS
one() {
  local log="$LOGS/$1.log" said flags=""
  # The made-up lives are thousands of nights: built for speed, they take a third of the time.
  case $1 in Proof | Lock) flags="-c release -Xswiftc -enable-testing" ;; esac
  # The lives on the real lock are the slow half: CI runs them beside the rest.
  case "$1 ${PROOF_PART:-}" in
    "Proof lives") flags="$flags --filter Real" ;;
    "Proof kit") flags="$flags --skip Real" ;;
  esac
  if swift test --package-path "$1" $flags >"$log" 2>&1 && said=$(grep "Test run with" "$log"); then echo "$1: $said"; return 0; fi
  echo "::error::$1 failed, or ran no tests"
  # With the lines after each, which carry the seed and the steps.
  grep -E -A30 "error:|✘|recorded an issue" "$log" | head -150 | grep . || tail -40 "$log"
  return 1
}
export -f one
printf '%s\n' "$@" | xargs -P 4 -I{} bash -c 'one {}'
