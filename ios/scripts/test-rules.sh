#!/bin/bash
# Runs the tests of every package that has some, or of those named, up to 4 at once.
#
#   ios/scripts/test-rules.sh [Package …]
#
# With SHARED_BUILD=<folder> they take turns and compile into that one folder, so what they all load is
# compiled once. With PASSED=<file> the name of each package that passed is added to it.
set -uo pipefail
"$(dirname "$0")/write-found.sh" || exit 1
cd "$(dirname "$0")/../Packages"
[ $# -gt 0 ] || set -- $(for tests in */Tests; do echo "${tests%/Tests}"; done)
LOGS=$(mktemp -d); export LOGS
one() {
  local log="$LOGS/$1.log" said flags=""
  # The windows are drawn point by point, and the made-up lives are thousands of nights: built for speed,
  # they take a ninth and a third of the time.
  case $1 in Windows | Proof | Lock) flags="-c release -Xswiftc -enable-testing" ;; esac
  # Start times someone's way out in real seconds, so its walk of every page runs apart from that.
  local runs=all only ok=yes
  [ "$1" != Start ] || runs="--skip=NeedsTests --filter=NeedsTests"
  : >"$log"
  for only in $runs; do
    [ "$only" != all ] || only=""
    swift test --manifest-cache none --package-path "$1" ${SHARED_BUILD:+--scratch-path "$SHARED_BUILD"} $flags $only >>"$log" 2>&1 || { ok=""; break; }
  done
  if [ -n "$ok" ] && said=$(grep "Test run with" "$log"); then echo "$1: $said"; grep "^::warning::" "$log"; [ -z "${PASSED:-}" ] || echo "$1" >>"$PASSED"; return 0; fi
  echo "::error::$1 failed, or ran no tests"
  # With the lines after each, which carry the seed and the steps.
  grep -E -A30 "error:|✘|recorded an issue" "$log" | head -150 | grep . || tail -40 "$log"
  return 1
}
export -f one
at_once=4; [ -z "${SHARED_BUILD:-}" ] || at_once=1
printf '%s\n' "$@" | xargs -P $at_once -I{} bash -c 'one {}'
