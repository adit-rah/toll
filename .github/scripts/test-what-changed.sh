#!/bin/sh
# Tests what-changed.sh in a throwaway repository: a document can't hide a change to the app.
set -eu
script=$(cd "$(dirname "$0")" && pwd)/what-changed.sh
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
cd "$dir"
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset GITHUB_REF_NAME
git init -q -b main
commit() { mkdir -p "$(dirname "$1")"; echo "$2" >>"$1"; git add -A; git commit -qm "$2"; }
want() { # name, expected
  got=$("$script" | tr '\n' ' ')
  [ "$got" = "$2 " ] || { echo "FAIL $1: wanted '$2', got '$got'" >&2; exit 1; }
  echo "ok: $1"
}
project=ios/Toll.xcodeproj/project.pbxproj
commit $project 'relativePath = Packages/App;'
commit ios/Packages/App/Package.swift 'dependencies: [.package(path: "../Core")]'
commit ios/Packages/App/Package.swift 'let unfinished = [.package(path: "../Next")]'
commit ios/Packages/Core/Package.swift '// nothing'
commit ios/Packages/Next/Package.swift 'dependencies: [.package(path: "../Core")]'
commit ios/a one; want "no release yet: build everything" "app=true model=true post=true"
git tag v0.1.0
want "released, nothing new" "app=false model=false post=false"
commit docs/a doc; want "a document alone" "app=false model=false post=false"
if "$script" --released; then echo "FAIL a document alone would release" >&2; exit 1; fi
commit ios/a two; want "the app" "app=true model=false post=false"
commit docs/a doc2; want "a document right after the app" "app=true model=false post=false"
"$script" --released || { echo "FAIL a document hid a release" >&2; exit 1; }
git tag v0.1.1
releases() { # name, yes or no
  if "$script" --released; then got=yes; else got=no; fi
  [ "$got" = "$2" ] || { echo "FAIL $1: wanted $2, got $got" >&2; exit 1; }
  echo "ok: $1"
}
commit ios/Packages/Next/a x; want "an unfinished piece is still built and tested" "app=true model=false post=false"
releases "an unfinished piece sends nobody a build" no
commit ios/Packages/Core/Tests/a x; commit ios/scripts/a x; releases "nor do tests and scripts" no
commit ios/Packages/Core/a x; releases "a package the app loads through another does" yes
git tag v0.1.2
commit ios/Packages/App/Package.swift '.package(path: "../Next")'; releases "finishing a piece does" yes
git tag v0.1.3
commit ios/Packages/Next/b x; releases "and from then on, so does changing it" yes
git tag v0.1.4
# A second unfinished piece puts the list on more than one line.
printf 'let unfinishedPackages = [\n  .package(path: "../Next"),\n]\n.package(path: "../Core")\n' >ios/Packages/App/Package.swift
git commit -qam list && git tag v0.1.5
commit ios/Packages/Next/c x; releases "an unfinished piece in a list sends nobody a build" no
git update-ref refs/remotes/origin/main HEAD
git switch -qc piece
commit docs/b doc; want "a branch with a document" "app=false model=false post=false"
commit ios/b app; commit docs/b doc; want "a branch with the app, then a document" "app=true model=false post=false"
commit datascience/a m; want "a branch with the model" "app=true model=true post=false"
git switch -qc server main
commit post-office/src/a x; want "a branch with the server" "app=true model=false post=true"
