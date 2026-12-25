#!/bin/sh
# Tests rules-group.sh: every package is tested by one job, and by one only.
set -eu
dir=$(dirname "$0")
PACKAGES=$(for tests in "$dir"/../../ios/Packages/*/Tests; do name=${tests%/Tests}; echo "${name##*/}"; done)
PACKAGES="$PACKAGES ANewOne"
export PACKAGES
jobs=$(sed -n 's/^ *group: \[\(.*\)\]$/\1/p' "$dir/../workflows/ios.yml" | tr -d ,)
[ -n "$jobs" ] || { echo "FAIL: ios.yml lists no groups" >&2; exit 1; }
for half in kit lives; do
  case " $(echo $jobs) " in *" $half "*) ;; *) echo "FAIL: no job runs Proof's $half" >&2; exit 1 ;; esac
done
# Proof runs in both, a half in each, so one of them is left out of the count.
tested=$(for group in $(printf '%s\n' $jobs | grep -vx lives); do "$dir/rules-group.sh" "$group"; done | tr ' ' '\n' | grep . | sort)
wanted=$(printf '%s\n' $PACKAGES | sort)
[ "$tested" = "$wanted" ] || { echo "FAIL: the jobs test '$(echo $tested)', not '$(echo $wanted)'" >&2; exit 1; }
echo "ok: every package is tested once"
