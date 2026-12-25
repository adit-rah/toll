#!/bin/bash
# Runs the tests of every package that has some, or of those named, up to 4 at once.
#
#   ios/scripts/test-rules.sh [Package …]
set -uo pipefail
cd "$(dirname "$0")/../Packages"
[ $# -gt 0 ] || set -- $(for tests in */Tests; do echo "${tests%/Tests}"; done)
LOGS=$(mktemp -d); export LOGS
one() {
  local log="$LOGS/$1.log" said
  if swift test --package-path "$1" >"$log" 2>&1 && said=$(grep "Test run with" "$log"); then echo "$1: $said"; return 0; fi
  echo "::error::$1 failed, or ran no tests"
  grep -E "error:|✘|recorded an issue" "$log" | head -60 | grep . || tail -40 "$log"
  return 1
}
export -f one
printf '%s\n' "$@" | xargs -P 4 -I{} bash -c 'one {}'
