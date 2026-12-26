#!/bin/bash
# The count of the long run still goes red when it should.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
export LIVES_PARTS=2
kinds="real-good real-bad people phones"
# Nothing of the repo is looked at from here, so there are no clock steps to ask for.
cd "$logs" || exit 1
expect() {
  "$here/count-lives.sh" 10 "$logs" $kinds >"$logs/said"
  got=$?
  [ $got = "$1" ] || { echo "::error::count-lives: $2 gave $got"; cat "$logs/said"; exit 1; }
}
says() {
  grep -q -- "$1" "$logs/said" || { echo "::error::count-lives: didn't say $1"; cat "$logs/said"; exit 1; }
}
green() {
  rm -rf "$logs"/lives-*
  for part in 0 1; do
    mkdir "$logs/lives-$part"
    for log in real lock; do
      printf '✔ Test run with 3 tests in 1 suite passed after 1.0 seconds.\n' >"$logs/lives-$part/$log.log"
    done
  done
  printf 'LIVES %s 5\n' real-good real-bad >>"$logs/lives-0/real.log"
  printf 'LIVES %s 5\n' real-good real-bad >>"$logs/lives-1/real.log"
  printf 'LIVES %s 5\n' people phones >>"$logs/lives-0/lock.log"
  printf 'LIVES %s 5\n' people phones >>"$logs/lives-1/lock.log"
}
expect 1 "no logs"
green
expect 0 "every life"
says "^passed"
sed -i 's/LIVES phones 5/LIVES phones 4/' "$logs/lives-1/lock.log"
expect 1 "one life short"
green
printf 'FAILED people 3: shut\n    a step\nEND\n' >>"$logs/lives-0/lock.log"
expect 1 "a failed life"
says "a step"
green
cat >>"$logs/lives-1/lock.log" <<'END'
✘ Test theClocksChange(group:) recorded an issue with 1 argument group → 7 at LifeTests.swift:92:5: Expectation failed
✘ Test theClocksChange(group:) with 20 test cases failed after 1.0 seconds with 1 issue.
✘ Suite LifeTests failed after 1.0 seconds with 1 issue.
✘ Test run with 3 tests in 1 suite failed after 1.0 seconds with 1 issue.
END
expect 1 "a failed test whose lives all ran"
says "part 1, lock.log: Test theClocksChange"
says "group → 7"
says "Test theClocksChange(group:), group"
green
rm "$logs/lives-1/real.log"
printf 'LIVES %s 5\n' real-good real-bad >>"$logs/lives-0/lock.log"
expect 1 "a part with no log"
says "part 1, real.log: no result"
green
sed -i '/^✔ Test run/d' "$logs/lives-0/real.log"
expect 1 "a part cut short"
says "part 0, real.log: no result"
green
LIVES_ENDED=cancelled expect 1 "a job that didn't succeed"
kinds=""
expect 1 "a branch with no lives"
echo "ok: count-lives"
