#!/bin/bash
# Says how many made-up lives ran and which failed, from the logs of the long run. Says "passed" only
# when every part gave a result and every life and test in it passed.
#
#   .github/scripts/count-lives.sh <asked of each kind> <folder of logs> <kind…>
#
# Run from the repo. LIVES_ENDED, when given, is how the parts' jobs ended.
set -uo pipefail
asked=$1
[ $# -gt 2 ] || { echo "this branch has no lives to run"; exit 1; }
folder=$2
shift 2
mapfile -t logs < <(find "$folder" -name '*.log' 2>/dev/null | sort)
[ ${#logs[@]} -gt 0 ] || { echo "no logs: no life ran"; exit 1; }
parts=${LIVES_PARTS:-10}
wrong=()
[ "${LIVES_ENDED:-success}" = success ] || wrong+=("the parts' jobs ended: $LIVES_ENDED")

# A log with no last line was cut short: what it didn't reach neither passed nor failed.
look() {
  local log="$folder/lives-$1/$2" name="part $1, $2"
  [ -f "$log" ] || { wrong+=("$name: no result, no log"); return; }
  local failed
  failed=$(grep -a -E '^✘ (Test .* (failed after|recorded an issue)|Suite .* failed)' "$log" |
    grep -v -E '^✘ (Test run|Suite) ' |
    sed -E 's/ (failed after|at [A-Za-z0-9_+]+\.swift:).*//; s/^✘ //; s/ with [0-9]+ test cases//
      s/ recorded an issue with [0-9]+ argument /, /; s/ recorded an issue//' |
    sort -u)
  while IFS= read -r one; do [ -z "$one" ] || wrong+=("$name: $one"); done <<<"$failed"
  if grep -a -q -E '^✘ Test run with .* failed' "$log"; then
    [ -n "$failed" ] || wrong+=("$name: the run failed and names no test")
  elif ! grep -a -q -E '^✔ Test run with [1-9][0-9]* tests?( in [0-9]+ suites?)? passed' "$log"; then
    wrong+=("$name: no result, the tests didn't end")
  fi
}
for ((part = 0; part < parts; part++)); do
  [[ " $* " != *" real-"* ]] || look $part real.log
  [[ " $* " != *" people "* ]] || look $part lock.log
done
if [[ " $* " == *" people "* ]] && [ -f ios/Packages/Lock/Tests/LockRulesTests/ClockStepTests.swift ]; then
  look 0 steps.log
fi

counts=()
for kind in "$@"; do
  ran=$(cat "${logs[@]}" | awk -v k="$kind" '$1 == "LIVES" && $2 == k { n += $3 } END { print n + 0 }')
  failed=$(cat "${logs[@]}" | grep -a "^FAILED $kind " | awk '{ print $3 }' | sort -u | wc -l)
  counts+=("$kind: $ran of $asked lives ran, $failed failed")
  [ "$ran" -ge "$asked" ] || wrong+=("$kind: only $ran of $asked lives ran")
  [ "$failed" -eq 0 ] || wrong+=("$kind: $failed lives failed")
done

if [ ${#wrong[@]} -eq 0 ]; then
  echo "passed"
else
  echo "NOT PASSED"
  printf '  %s\n' "${wrong[@]}"
fi
printf '%s\n' "${counts[@]}"
cat "${logs[@]}" | awk '/^FAILED / { on = 1 } on { print } /^END$/ { on = 0 }'
[ ${#wrong[@]} -eq 0 ]
