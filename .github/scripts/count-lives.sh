#!/bin/bash
# Says how many made-up lives ran and which failed, from the logs of the long run. Fails when one
# failed, or fewer lived than asked.
#
#   .github/scripts/count-lives.sh <asked of each kind> <folder of logs> <kind…>
set -uo pipefail
asked=$1
[ $# -gt 2 ] || { echo "this branch has no lives to run"; exit 1; }
folder=$2
shift 2
mapfile -t logs < <(find "$folder" -name '*.log' 2>/dev/null | sort)
[ ${#logs[@]} -gt 0 ] || { echo "no logs: no life ran"; exit 1; }
status=0
for kind in "$@"; do
  ran=$(cat "${logs[@]}" | awk -v k="$kind" '$1 == "LIVES" && $2 == k { n += $3 } END { print n + 0 }')
  failed=$(cat "${logs[@]}" | grep "^FAILED $kind " | awk '{ print $3 }' | sort -u | wc -l)
  echo "$kind: $ran of $asked lives ran, $failed failed"
  [ "$ran" -ge "$asked" ] && [ "$failed" -eq 0 ] || status=1
done
cat "${logs[@]}" | awk '/^FAILED / { on = 1 } on { print } /^END$/ { on = 0 }'
exit $status
