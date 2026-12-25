#!/bin/sh
# Prints what a push has to prove, as `app=true|false` and `model=true|false` lines for $GITHUB_OUTPUT.
#
# A branch is compared with where it left main. Main is compared with its newest release, not with the
# push before: a document merged right after a change to the app then still builds and releases that change.
#
#   what-changed.sh             from the current branch (GITHUB_REF_NAME in a workflow)
#   what-changed.sh --released  exit 0 if HEAD's app differs from the newest release's
set -eu

newest_tag() { git describe --tags --abbrev=0 --match 'v[0-9]*' "$1" 2>/dev/null || true; }

changed() { # base, then paths. No base means everything changed.
  base=$1; shift
  [ -z "$base" ] && return 0
  ! git diff --quiet "$base" HEAD -- "$@"
}

if [ "${1:-}" = "--released" ]; then
  changed "$(newest_tag HEAD)" ios
  exit
fi

ref=${GITHUB_REF_NAME:-$(git branch --show-current)}
if [ "$ref" = main ]; then
  base=$(newest_tag HEAD)
else
  base=$(git merge-base origin/main HEAD 2>/dev/null || true)
fi

# A change to a check runs the checks it is part of.
if changed "$base" ios fixtures .github/workflows/ios.yml .github/scripts; then echo app=true; else echo app=false; fi
if changed "$base" datascience ios/Packages/SleepModel ios/scripts/sync-model.sh \
  ios/scripts/check-model-artifact.sh .github/workflows/model.yml; then echo model=true; else echo model=false; fi
