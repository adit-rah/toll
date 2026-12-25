#!/bin/sh
# Tests remember.sh in a throwaway repository: only what passed on the same files, within a day, is left
# out.
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'cd /; rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset GITHUB_REF_NAME BASE
git init -q -b main "$tmp/repo"; cd "$tmp/repo"
file() { mkdir -p "$(dirname "$1")"; echo "$2" >>"$1"; }
for name in Base Top Alone; do file ios/Packages/$name/Tests/a x; done
file ios/Packages/Base/Package.swift '// nothing'
file ios/Packages/Top/Package.swift '.package(path: "../Base")'
file ios/Packages/Alone/Package.swift '// nothing'
git add -A; git commit -qm first
git checkout -q -b claude/a
commit() { file "$1" x; git add -A; git commit -qm "$1"; }

fail() { echo "FAIL: $1" >&2; exit 1; }
asks() { got=$(NOW=$2 "$dir/remember.sh" filter "$tmp/kept" Alone Base Top 2>"$tmp/said"); [ "$got" = "$3" ] || fail "$1: to run '$got', not '$3'"; echo "ok: $1"; }

asks "nothing passed yet, so everything runs" 1000 "Alone Base Top"
printf 'Alone\nBase\n' >"$tmp/passed"
NOW=1000 "$dir/remember.sh" record "$tmp/kept" "$tmp/passed" >/dev/null
asks "what never passed still runs" 2000 "Top"
grep -q "remembered, not run: Alone" "$tmp/said" || fail "it isn't said"
asks "a day later everything runs" 90000 "Alone Base Top"
commit ios/Packages/Base/Sources/a
asks "a change runs what it's in" 2000 "Base Top"
commit docs/a.md
asks "a document changes nothing" 2000 "Base Top"
commit ios/scripts/test-rules.sh
asks "a changed test script runs everything" 2000 "Alone Base Top"
printf 'Alone\n' >"$tmp/passed"
NOW=2000 "$dir/remember.sh" record "$tmp/kept" "$tmp/passed" >/dev/null
commit .github/workflows/ios.yml
asks "a changed workflow runs everything" 3000 "Alone Base Top"
printf 'Alone %s 2000\n' 0123456789012345678901234567890123456789 >"$tmp/kept/list"
asks "a commit that's gone runs everything" 3000 "Alone Base Top"
