#!/bin/bash
# Runs the tests of every package that has some, or of those named, up to 4 at once.
#
#   ios/scripts/test-rules.sh [Package …]
#   ios/scripts/test-rules.sh <Package …> --filter <suite or test>
#
# Suites with a limit in real seconds run after the others, one by one (timed-tests.py says which).
# With --filter only what matches runs, all at once.
# With SHARED_BUILD=<folder> they take turns and compile into that one folder, so what they all load is
# compiled once. With PASSED=<file> the name of each package that passed is added to it.
set -uo pipefail
SCRIPTS=$(cd "$(dirname "$0")" && pwd); export SCRIPTS
"$SCRIPTS/write-found.sh" || exit 1
cd "$SCRIPTS/../Packages"
FILTER=""; named=()
while [ $# -gt 0 ]; do
  case $1 in
    --filter) [ -n "${2:-}" ] || { echo "--filter needs a name" >&2; exit 64; }; FILTER=$2; shift ;;
    -*) echo "Unknown option $1" >&2; exit 64 ;;
    *) named+=("$1") ;;
  esac
  shift
done
[ -z "$FILTER" ] || [ ${#named[@]} -gt 0 ] || { echo "Name the packages to filter in" >&2; exit 64; }
export FILTER
set -- ${named[@]+"${named[@]}"}
[ $# -gt 0 ] || set -- $(for tests in */Tests; do echo "${tests%/Tests}"; done)
LOGS=$(mktemp -d); export LOGS
by_itself() {
  [ -n "$alone" ] || return 0
  # One after the other: beside each other they'd take each other's time just the same.
  tests --skip-build --no-parallel --filter "$alone" >"$log.alone" 2>&1
  local passed=$?
  cat "$log.alone" >>"$log"
  [ $passed = 0 ] && said+=", then $(grep "Test run with [1-9]" "$log.alone")"
}
one() {
  local log="$LOGS/$1.log" said flags=""
  # The windows are drawn point by point, and the made-up lives are thousands of nights: built for speed,
  # they take a ninth and a third of the time. Setup's pages are held to eight nights of the real lock.
  case $1 in Windows | Proof | Lock | Screens) flags="-c release -Xswiftc -enable-testing" ;; esac
  local alone=""
  [ -n "$FILTER" ] || alone=$("$SCRIPTS/timed-tests.py" "$1") || { echo "::error::$1 has timed tests in no suite"; return 1; }
  tests() { swift test --manifest-cache none --package-path "$package" ${SHARED_BUILD:+--scratch-path "$SHARED_BUILD"} $flags "$@"; }
  local package=$1
  if tests ${alone:+--skip "$alone"} ${FILTER:+--filter "$FILTER"} >"$log" 2>&1 && said=$(grep "Test run with [1-9]" "$log") && by_itself; then echo "$1: $said"; grep "^::warning::" "$log"; [ -z "${PASSED:-}" ] || echo "$1" >>"$PASSED"; return 0; fi
  echo "::error::$1 failed, or ran no tests"
  # With the lines after each, which carry the seed and the steps.
  grep -E -A30 "error:|✘|recorded an issue" "$log" | head -150 | grep . || tail -40 "$log"
  return 1
}
export -f one by_itself
# Output is kept until a package ends, so a run that's cut off would say nothing of where it was. CI cuts
# one off at 30 minutes: shortly before, it says which tests haven't ended.
still_running() {
  local log
  for log in "$LOGS"/*.log; do
    comm -23 <(grep -a "Test .*) started\.$" "$log" | sed 's/.*Test \(.*)\) started.*/\1/' | sort) \
      <(grep -aE "Test .*\) (with [0-9]+ test cases )?(passed|failed) after" "$log" |
        sed -E 's/.*Test (.*\)) (with|passed|failed).*/\1/' | sort) |
      sed "s|^|still running in $(basename "$log" .log): |"
  done
}
(
  # In short sleeps: one long one would hold the output open after the tests are done.
  while [ $SECONDS -lt "${SAY_AFTER:-1560}" ]; do sleep 5; done
  echo "::warning::not done after $((SECONDS / 60)) minutes"
  still_running
) &
watcher=$!
trap 'kill $watcher 2>/dev/null' EXIT
at_once=4; [ -z "${SHARED_BUILD:-}" ] || at_once=1
printf '%s\n' "$@" | xargs -P $at_once -I{} bash -c 'one {}'
