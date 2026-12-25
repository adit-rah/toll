#!/bin/sh
# Every job on a Mac is the app's own build or compile, which are short or what a merge waits for, or waits in one of the two `mac-side` lines, so pictures and
# experiments can't take every Mac from a train. A new workflow with a Mac job has to say which it is.
#
#   test-mac-lanes.sh [workflow folder]    with no folder, also tests itself
set -eu

# Prints the Mac jobs of one workflow that are in neither.
loose() {
  awk -v file="${1##*/}" '
    function close_job() {
      if (job != "" && mac && !(file == "ios.yml" && job == "build") && !(file == "compile.yml" && job == "compile") && !(lane && waits)) print file ": " job
      job = ""; mac = 0; lane = 0; waits = 0
    }
    /^[^ #]/ { close_job(); jobs = ($0 ~ /^jobs:/) }
    jobs && /^  [A-Za-z0-9_-]+:/ { close_job(); job = $1; sub(/:$/, "", job) }
    jobs && /^    runs-on:.*macos/ { mac = 1 }
    jobs && /^      group: mac-side-/ { lane = 1 }
    jobs && /^      queue: max$/ { waits = 1 }
    END { close_job() }
  ' "$1"
}

check() {
  found=$(for file in "$1"/*.yml; do loose "$file"; done)
  [ -z "$found" ] || { echo "FAIL: on a Mac and in no mac-side line: $found" >&2; return 1; }
}

if [ $# -gt 0 ]; then check "$1"; exit; fi

dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
printf 'jobs:\n  try:\n    runs-on: macos-26\n' >"$dir/try.yml"
if check "$dir" 2>/dev/null; then echo "FAIL: a loose Mac job passed" >&2; exit 1; fi
printf 'jobs:\n  try:\n    concurrency:\n      group: mac-side-1\n    runs-on: macos-26\n' >"$dir/try.yml"
if check "$dir" 2>/dev/null; then echo "FAIL: a line that drops waiting runs passed" >&2; exit 1; fi
printf 'jobs:\n  try:\n    concurrency:\n      group: mac-side-1\n      queue: max\n    runs-on: macos-26\n' >"$dir/try.yml"
check "$dir"
check "$(dirname "$0")/../workflows"
echo "ok: every Mac job is the app's build or waits its turn"
