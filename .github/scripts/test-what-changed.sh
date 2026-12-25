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
commit ios/a one; want "no release yet: build everything" "app=true model=true"
git tag v0.1.0
want "released, nothing new" "app=false model=false"
commit docs/a doc; want "a document alone" "app=false model=false"
if "$script" --released; then echo "FAIL a document alone would release" >&2; exit 1; fi
commit ios/a two; want "the app" "app=true model=false"
commit docs/a doc2; want "a document right after the app" "app=true model=false"
"$script" --released || { echo "FAIL a document hid a release" >&2; exit 1; }
git tag v0.1.1
releases() { # name, yes or no
  if "$script" --released; then got=yes; else got=no; fi
  [ "$got" = "$2" ] || { echo "FAIL $1: wanted $2, got $got" >&2; exit 1; }
  echo "ok: $1"
}
commit ios/Packages/Next/a x; want "an unfinished piece is still built and tested" "app=true model=false"
releases "an unfinished piece sends nobody a build" no
commit ios/Packages/Core/Tests/a x; commit ios/scripts/a x; releases "nor do tests and scripts" no
commit ios/Packages/Core/a x; releases "a package the app loads through another does" yes
git tag v0.1.2
commit ios/Packages/App/Package.swift '.package(path: "../Next")'; releases "finishing a piece does" yes
git tag v0.1.3
commit ios/Packages/Next/b x; releases "and from then on, so does changing it" yes
git tag v0.1.4
git update-ref refs/remotes/origin/main HEAD
git switch -qc piece
commit docs/b doc; want "a branch with a document" "app=false model=false"
commit ios/b app; commit docs/b doc; want "a branch with the app, then a document" "app=true model=false"
commit datascience/a m; want "a branch with the model" "app=true model=true"

# A second unfinished piece puts the list on more than one line.
printf 'let unfinishedPackages = [\n  .package(path: "../Next"),\n]\n.package(path: "../Core")\n' >ios/Packages/App/Package.swift
git commit -qam list && git tag v0.1.5
commit ios/Packages/Next/c x; releases "an unfinished piece in a list sends nobody a build" no

# The second app: its own tags, and nothing of it releases today's.
git tag v0.1.6
commit ios/Preview/Preview.xcodeproj/project.pbxproj 'relativePath = ../Packages/Next;'
releases "the second app sends today's nobody a build" no
previews() { # name, yes or no
  if "$script" --preview; then got=yes; else got=no; fi
  [ "$got" = "$2" ] || { echo "FAIL $1: wanted $2, got $got" >&2; exit 1; }
  echo "ok: $1"
}
previews "with no build of it yet, it's new" yes
git tag next-20260101-0900
previews "nothing new for the second app" no
commit docs/c doc; commit ios/b app2; previews "today's app alone doesn't send it" no
commit ios/Packages/Next/Tests/a x; previews "nor do tests" no
commit ios/Packages/Next/d x; previews "an unfinished part does" yes
git tag next-20260102-0900
commit ios/Packages/Core/d x; previews "so does a part that part loads" yes

# What to test: the commits' own words since the tag before, at most 5 lines.
notes=$(dirname "$script")/../../ios/Preview/ci_scripts/what-to-test.sh
says() { # name, tag, expected
  got=$("$notes" "$2" | tr '\n' '|')
  [ "$got" = "$3" ] || { echo "FAIL $1: wanted '$3', got '$got'" >&2; exit 1; }
  echo "ok: $1"
}
git tag next-20260103-0900
for n in 1 2 3; do commit ios/Packages/Next/n "change $n (#$n)"; done
commit ios/b "today's app only"; commit ios/Packages/Next/n "Failing tests: not news"
git tag next-20260104-0900
says "the merged words" next-20260104-0900 "change 3|change 2|change 1|"
for n in 1 2 3 4 5 6; do commit ios/Packages/Next/n "more $n"; done
git tag next-20260105-0900
says "never more than 5 lines" next-20260105-0900 "more 6|more 5|more 4|more 3|And 2 more changes.|"
