#!/bin/sh
# Writes the lists that are made from the parts' own files: the app's features (Screens/Features, the
# format is in Screens/Package.swift), each part's saved files, writers and filled-in values
# (SavedList+*.swift, Writers+*.swift, Filled+*.swift), and the parts in two Parts/ folders. The lists aren't committed, so no two parts edit them. Whatever builds runs this
# first: test-rules.sh, the workflows, render.sh and Xcode Cloud.
set -eu
export LC_ALL=C
packages=$(cd "$(dirname "$0")/../Packages" && pwd)
cd "$packages"

# Left alone when nothing changed, so it isn't compiled again.
keep() { [ "$(cat "$1" 2>/dev/null)" = "$2" ] || printf '%s\n' "$2" >"$1"; }

# rows <file to write> <type> <suffix> <header> <files…>: `found` is every `static let …<suffix>: [<type>]`.
rows() {
  out=$1 type=$2 suffix=$3 import=$4
  shift 4
  names=$(cat "$@" 2>/dev/null | sed -n "s/^ *static let \([A-Za-z0-9]*$suffix\): \[$type\].*/\1/p" | tr '\n' ' ')
  sum=$(echo $names | sed 's/ / + /g')
  keep "$out" "$(
    echo "// Written by ios/scripts/write-found.sh. Don't edit it, or commit it."
    [ -z "$import" ] || echo "$import"
    printf '\nextension %s {\n  static let found: [%s] = %s\n}\n' "$type" "$type" "${sum:-[]}"
  )"
}

list=SavedFiles/Sources/SavedFiles
rows $list/Found.swift Saved Rows "" $list/SavedList+*.swift
audit=SavedFiles/Tests/SavedFilesTests/Audit
rows $audit/FoundWriters.swift Writer Writers "@testable import SavedFiles" $audit/Writers+*.swift


# The app's own parts: one file each in StartKeepers/Parts, named for the type.
parts=Start/Sources/StartKeepers
made=$(
  echo "// Written by ios/scripts/write-found.sh from Parts/. Don't edit it, or commit it."
  printf 'import Start\n\nextension PartContext {\n  @MainActor public var found: [any HostedPart] {\n    [\n'
  for file in "$parts"/Parts/*.swift; do
    name=${file##*/}
    echo "      ${name%.swift}(self),"
  done
  printf '    ]\n  }\n}\n'
)
keep "$parts/Found.swift" "$made"

# The stand-ins pages are tried with: one file each in TryPages' Parts, named for the type.
tries=TryPages/Sources/TryPages
keep "$tries/Found.swift" "$(
  echo "// Written by ios/scripts/write-found.sh from Parts/. Don't edit it, or commit it."
  printf 'enum TryParts {\n  static var types: [any TryPart.Type] {\n    [\n'
  for file in "$tries"/Parts/*.swift; do
    name=${file##*/}
    echo "      ${name%.swift}.self,"
  done
  printf '    ]\n  }\n}\n'
)"

# Filled-in values of what's saved: each `static func …Filled()` in a KeptTests/Filled+….swift.
kept=Start/Tests/KeptTests
names=$(cat $kept/Filled+*.swift | sed -n 's/^ *static func \([A-Za-z0-9]*Filled\)() .*/\1/p')
keep "$kept/FoundFilled.swift" "$(
  echo "// Written by ios/scripts/write-found.sh from Filled+*.swift. Don't edit it, or commit it."
  printf 'extension Made {\n  static func found() throws -> [[String: [Filled]]] {\n'
  if [ -z "$names" ]; then echo "    []"; else
    echo "    try ["
    for name in $names; do echo "      $name(),"; done
    echo "    ]"
  fi
  printf '  }\n}\n'
)"

cd Screens
out=Sources/AllPages/Found.swift
new=$(
  echo "// Written by ios/scripts/write-found.sh from Features/. Don't edit it, or commit it."
  { echo Promises; for file in Features/*; do echo "${file##*/}Pages"; done; } | sort | sed 's/^/import /'
  printf '\nextension AllPages {\n  static let found: [any Feature.Type] = [\n'
  awk '$1 == "feature" { print "    " $2 ".self," }' Features/*
  printf '  ]\n}\n'
)
keep $out "$new"
