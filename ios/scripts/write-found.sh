#!/bin/sh
# Writes the app's list of features from the files in Screens/Features (their format is in
# Screens/Package.swift). The list isn't committed, so no two features edit it. Whatever builds the
# pages runs this first: test-rules.sh, the workflows, render.sh and Xcode Cloud.
set -eu
export LC_ALL=C

# The app's own parts: one file each in StartKeepers/Parts, named for the type.
parts=$(cd "$(dirname "$0")/../Packages/Start/Sources/StartKeepers" && pwd)
made=$(
  echo "// Written by ios/scripts/write-found.sh from Parts/. Don't edit it, or commit it."
  printf 'import Start\n\nextension PartContext {\n  @MainActor public var found: [any HostedPart] {\n    [\n'
  for file in "$parts"/Parts/*.swift; do
    name=${file##*/}
    echo "      ${name%.swift}(self),"
  done
  printf '    ]\n  }\n}\n'
)
[ "$(cat "$parts/Found.swift" 2>/dev/null)" = "$made" ] || printf '%s\n' "$made" >"$parts/Found.swift"

cd "$(dirname "$0")/../Packages/Screens"
out=Sources/AllPages/Found.swift
new=$(
  echo "// Written by ios/scripts/write-found.sh from Features/. Don't edit it, or commit it."
  { echo Promises; for file in Features/*; do echo "${file##*/}Pages"; done; } | sort | sed 's/^/import /'
  printf '\nextension AllPages {\n  static let found: [any Feature.Type] = [\n'
  awk '$1 == "feature" { print "    " $2 ".self," }' Features/*
  printf '  ]\n}\n'
)
# Left alone when nothing changed, so it isn't compiled again.
[ "$(cat $out 2>/dev/null)" = "$new" ] || printf '%s\n' "$new" >$out
