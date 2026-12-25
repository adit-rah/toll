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
commit ios/a one; want "no release yet: build everything" "app=true model=true"
git tag v0.1.0
want "released, nothing new" "app=false model=false"
commit docs/a doc; want "a document alone" "app=false model=false"
if "$script" --released; then echo "FAIL a document alone would release" >&2; exit 1; fi
commit ios/a two; want "the app" "app=true model=false"
commit docs/a doc2; want "a document right after the app" "app=true model=false"
"$script" --released || { echo "FAIL a document hid a release" >&2; exit 1; }
git tag v0.1.1
git update-ref refs/remotes/origin/main HEAD
git switch -qc piece
commit docs/b doc; want "a branch with a document" "app=false model=false"
commit ios/b app; commit docs/b doc; want "a branch with the app, then a document" "app=true model=false"
commit datascience/a m; want "a branch with the model" "app=true model=true"
