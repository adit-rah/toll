#!/bin/sh
# Writes the app's list of features from the files in Screens/Features (their format is in
# Screens/Package.swift). The list isn't committed, so no two features edit it. Whatever builds the
# pages runs this first: test-rules.sh, the workflows, render.sh and Xcode Cloud.
set -eu
export LC_ALL=C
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
