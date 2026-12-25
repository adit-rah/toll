#!/bin/sh
# Runs the gate of ios.yml on made-up results: a train or main without a green `build` can't merge. A
# `compile` status is no part of it.
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
ios=$dir/../workflows/ios.yml
script=$(awk '/^  gate:/{g=1} g && /^        run: \|$/{r=1; next} r' "$ios" | sed 's/^          //')
[ -n "$script" ] || { echo "FAIL: no gate found" >&2; exit 1; }

gate() { # app, build, proved
  CHANGES=success APP=$1 BUILD=$2 PROVED=$3 RULES=success MODEL_CHANGED=false MODEL=skipped \
    POST_CHANGED=false POST=skipped bash -ec "$script" >/dev/null 2>&1
}
fail() { echo "FAIL: $1" >&2; exit 1; }
gate true success "" || fail "a green build was refused"
for build in skipped failure cancelled ""; do
  ! gate true "$build" "" || fail "the gate passed with build '$build'"
  ! gate true "$build" false || fail "the gate passed unproved with build '$build'"
done
gate true skipped true || fail "main, already proved as a train, was refused"
# Trains, main and runs by hand always build: nothing about a message or another workflow decides it.
build=$(awk '/^  build:/{b=1} b && /runs-on:/{exit} b' "$ios")
case $build in *"full == 'true'"*) ;; *) fail "build no longer runs on every full run" ;; esac
case $build in *"[mac]"*) fail "build still depends on a commit message" ;; esac
for name in refs/heads/main refs/heads/claude/train- workflow_dispatch; do
  grep -q "^      full: .*$name" "$ios" || fail "'$name' is no longer a full run"
done
echo "ok: no train or main merges without a green build"
