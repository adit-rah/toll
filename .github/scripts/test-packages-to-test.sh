#!/bin/sh
# Tests packages-to-test.sh in a throwaway repository: nothing that loads a change goes untested.
set -eu
script=$(cd "$(dirname "$0")" && pwd)/packages-to-test.sh
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
cd "$dir"
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset GITHUB_REF_NAME
git init -q -b main
file() { mkdir -p "$(dirname "$1")"; echo "$2" >>"$1"; }
for name in Base Middle Top Look Alone PostOffice SavedFiles; do file ios/Packages/$name/Tests/a x; done
file ios/Packages/Base/Package.swift '// nothing'
file ios/Packages/Middle/Package.swift '.package(path: "../Base")'
file ios/Packages/Top/Package.swift '.package(path: "../Middle")'
file ios/Packages/Look/Package.swift '// nothing'
file ios/Packages/Alone/Package.swift '// nothing'
file ios/Packages/PostOffice/Package.swift '// nothing'
file ios/Packages/SavedFiles/Package.swift '// nothing'
git add -A; git commit -qm first
git update-ref refs/remotes/origin/main HEAD
want() { # name, expected, then the files the branch changes
  name=$1; expected=$2; shift 2
  git checkout -q -B branch origin/main
  for path in "$@"; do file "$path" y; done
  git add -A; git commit -qm "$name"
  got=$("$script")
  [ "$got" = "$expected" ] || { echo "FAIL $name: wanted '$expected', got '$got'" >&2; exit 1; }
  echo "ok: $name"
}
every="Alone Base Look Middle PostOffice SavedFiles Top"
want "a package and all that loads it" "Base Middle Top" ios/Packages/Base/Sources/a
want "nothing loads the top" "Top" ios/Packages/Top/Tests/b
want "two at once" "Alone Middle Top" ios/Packages/Alone/a ios/Packages/Middle/a
want "a build setting is read by Look" "Look" ios/Config/Base.xcconfig
want "the app's own code is read by the list of files" "SavedFiles" ios/App/a.swift docs/a
want "a test script runs everything" "$every" ios/scripts/test-rules.sh
want "the workflow runs everything" "$every" .github/workflows/ios.yml
want "something unknown runs everything" "$every" fixtures/a
want "the server's change tests the phone's half" "PostOffice" post-office/src/a.ts
git checkout -q main
file ios/Packages/List/Package.swift '// Its tests read every package.'
file ios/Packages/List/Tests/a x
git add -A; git commit -qm list; git update-ref refs/remotes/origin/main HEAD
file ios/Packages/Top/Features/Shop 'needs Alone/Alone'
git add -A; git commit -qm features; git update-ref refs/remotes/origin/main HEAD
want "what a package loads by file counts" "Alone List Top" ios/Packages/Alone/a
git checkout -q main; git rm -rq ios/Packages/Top/Features; git commit -qm gone; git update-ref refs/remotes/origin/main HEAD
every="Alone Base List Look Middle PostOffice SavedFiles Top"
want "whatever reads them all runs too" "Alone List" ios/Packages/Alone/a
want "but not for a document" "" docs/b
got=$(GITHUB_REF_NAME=main "$script")
[ "$got" = "$every" ] || { echo "FAIL main runs everything: got '$got'" >&2; exit 1; }
echo "ok: main runs everything"
