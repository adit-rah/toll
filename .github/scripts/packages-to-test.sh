#!/bin/sh
# Prints the packages whose tests a push has to run, on one line: those the branch changed and those
# that load them, however far up. Main runs them all, and so does anything this can't place.
#
#   packages-to-test.sh    from the current branch (GITHUB_REF_NAME in a workflow)
set -eu

all=$(for tests in ios/Packages/*/Tests; do name=${tests%/Tests}; echo "${name##*/}"; done)
every() { echo $all; exit; }

[ "${GITHUB_REF_NAME:-$(git branch --show-current)}" != main ] || every
base=$(git merge-base origin/main HEAD 2>/dev/null) || every
# Both ends of a move count.
files=$(git diff --name-only --no-renames "$base" HEAD)

changed=""
for file in $files; do
  case $file in
    ios/Packages/*/*) name=${file#ios/Packages/}; changed="$changed ${name%%/*}" ;;
    # Look's tests read the build settings and the project.
    ios/Config/* | ios/Toll.xcodeproj/*) changed="$changed Look" ;;
    # No package's tests read these.
    ios/App/* | ios/Monitor/* | ios/ShieldConfig/* | ios/ShieldAction/* | ios/Report/* | ios/ci_scripts/*) ;;
    # The checks on pictures and the phone sheet have their own step.
    ios/scripts/*.py | ios/scripts/*.md | docs/* | *.md) ;;
    *) every ;;
  esac
done

# And whatever loads one of those, until nothing new does.
found=""
while [ -n "$changed" ]; do
  next=""
  for name in $changed; do
    case " $found " in *" $name "*) continue ;; esac
    found="$found $name"
    for manifest in ios/Packages/*/Package.swift; do
      if grep -q "path: *\"\.\./$name/*\"" "$manifest"; then
        other=${manifest%/Package.swift}
        next="$next ${other##*/}"
      fi
    done
  done
  changed=$next
done

picked=""
for name in $all; do
  case " $found " in *" $name "*) picked="$picked $name" ;; esac
done
echo $picked
