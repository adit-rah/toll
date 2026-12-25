#!/bin/sh
# Prints what a push has to prove, as `app=true|false` and `model=true|false` lines for $GITHUB_OUTPUT.
#
# A branch is compared with where it left main. Main is compared with its newest release, not with the
# push before: a document merged right after a change to the app then still builds and releases that change.
#
#   what-changed.sh             from the current branch (GITHUB_REF_NAME in a workflow)
#   what-changed.sh --loaded    the packages the app loads
#   what-changed.sh --released  exit 0 if the app someone would get differs from the newest release's
#   what-changed.sh --preview   exit 0 if the second app differs from the newest `next-*` tag
#   what-changed.sh --preview-paths  what the second app is made of (docs/preview-app.md)
set -eu

newest_tag() { git describe --tags --abbrev=0 --match 'v[0-9]*' "$1" 2>/dev/null || true; }

changed() { # base, then paths. No base means everything changed.
  base=$1; shift
  [ -z "$base" ] && return 0
  ! git diff --quiet "$base" HEAD -- "$@"
}

# The packages the app loads, from the project and what each one names. The list called
# `unfinishedPackages` doesn't count, on one line or many, so a merge that only adds to an unfinished
# piece doesn't send anyone a new build.
finished() {
  awk '/^let unfinished/ { inside = 1 }
       !inside { print }
       inside { open += gsub(/\[/, "[") - gsub(/\]/, "]"); if (/=/) begun = 1; if (begun && open <= 0) { inside = begun = open = 0 } }' "$1"
}
loaded() { # of a project, by default the app's
  todo=$(sed -n 's|.*relativePath = [./]*Packages/\([A-Za-z0-9_-]*\)/*;.*|\1|p' "${1:-ios/Toll.xcodeproj/project.pbxproj}" 2>/dev/null)
  seen=""
  while [ -n "$todo" ]; do
    next=""
    for package in $todo; do
      case " $seen " in *" $package "*) continue ;; esac
      seen="$seen $package"
      next="$next $(finished "ios/Packages/$package/Package.swift" | grep -o 'path: *"\.\./[A-Za-z0-9_-]*/*"' | sed 's|.*"\.\./\([A-Za-z0-9_-]*\)/*"|\1|')"
    done
    todo=$(echo $next)
  done
  echo $seen
}

preview_paths() {
  echo ios/Preview
  for package in $(loaded ios/Preview/Preview.xcodeproj/project.pbxproj); do
    echo "ios/Packages/$package" ":!ios/Packages/$package/Tests"
  done
}

if [ "${1:-}" = "--loaded" ]; then loaded ${2:+"$2"}; exit; fi

if [ "${1:-}" = "--preview-paths" ]; then preview_paths; exit; fi

if [ "${1:-}" = "--preview" ]; then
  # The names are dates, so the last one sorted is the newest.
  base=$(git tag -l 'next-*' --merged HEAD | sort | tail -1)
  set -f
  changed "$base" $(preview_paths) && exit 0
  exit 1
fi

if [ "${1:-}" = "--released" ]; then
  base=$(newest_tag HEAD)
  changed "$base" ios ':!ios/Packages' ':!ios/scripts' ':!ios/Preview' && exit 0
  for package in $(loaded); do
    changed "$base" "ios/Packages/$package" ":!ios/Packages/$package/Tests" && exit 0
  done
  exit 1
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
