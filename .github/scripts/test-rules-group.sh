#!/bin/sh
# Tests rules-group.sh: every package is tested by one job, and by one only.
set -eu
dir=$(dirname "$0")
PACKAGES=$(for tests in "$dir"/../../ios/Packages/*/Tests; do name=${tests%/Tests}; echo "${name##*/}"; done)
PACKAGES="$PACKAGES ANewOne"
export PACKAGES
groups() { "$dir/rules-group.sh" needed | tr -d '[]"' | tr , ' '; }
jobs=$(groups)
tested=$(for group in $jobs; do "$dir/rules-group.sh" "$group"; done | tr ' ' '\n' | grep . | sort)
wanted=$(printf '%s\n' $PACKAGES | sort)
[ "$tested" = "$wanted" ] || { echo "FAIL: the jobs test '$(echo $tested)', not '$(echo $wanted)'" >&2; exit 1; }
echo "ok: every package is tested once"
# A group with nothing to test gets no job, and `rest` always does.
alone() { got=$(PACKAGES=$1; groups); [ "$got" = "$2" ] || { echo "FAIL: '$1' starts '$got', not '$2'" >&2; exit 1; }; }
alone "" "rest"
alone "Lock" "rest lock"
alone "Screens Windows" "rest drawn pages"
alone "ANewOne" "rest"
echo "ok: only groups with something to test get a job"
