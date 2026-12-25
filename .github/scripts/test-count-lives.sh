#!/bin/bash
# The count of the long run still goes red when it should.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
kinds="real-good real-bad people phones"
expect() {
  "$here/count-lives.sh" 10 "$logs" $kinds >"$logs/said"
  got=$?
  [ $got = "$1" ] || { echo "::error::count-lives: $2 gave $got"; cat "$logs/said"; exit 1; }
}
expect 1 "no logs"
printf 'LIVES %s 10\n' real-good real-bad real-moving people phones >"$logs/a.log"
expect 0 "every life"
sed -i 's/LIVES phones 10/LIVES phones 9/' "$logs/a.log"
expect 1 "one life short"
sed -i 's/LIVES phones 9/LIVES phones 10/' "$logs/a.log"
printf 'FAILED people 3: shut\n    a step\nEND\n' >>"$logs/a.log"
expect 1 "a failed life"
grep -q "a step" "$logs/said" || { echo "::error::count-lives: the steps are missing"; exit 1; }
sed -i '/^FAILED/,/^END/d' "$logs/a.log"
kinds=""
expect 1 "a branch with no lives"
echo "ok: count-lives"
