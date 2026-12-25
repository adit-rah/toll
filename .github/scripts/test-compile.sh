#!/bin/sh
# Tests report-compile.sh and compile-app.sh's handling of a failing step, with GitHub and Xcode stood in.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d); trap 'cd /; rm -rf "$dir"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir "$dir/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >>"$SAID"\n' >"$dir/bin/gh"
printf '#!/bin/sh\nexit 0\n' >"$dir/bin/swift"
cat >"$dir/bin/xcodebuild" <<'X'
#!/bin/sh
echo "$PWD/ios/App/A.swift:3:1: error: no such name in /Users/someone/x"
exit 65
X
chmod +x "$dir"/bin/*
PATH="$dir/bin:$PATH"; export SAID="$dir/said"

git init -q --bare -b main "$dir/origin.git"
git clone -q "$dir/origin.git" "$dir/work" 2>/dev/null
cd "$dir/work"
mkdir -p ios/scripts .github/scripts ios/Packages/One
cp "$here/../../ios/scripts/compile-app.sh" ios/scripts/
cp "$here/report-compile.sh" .github/scripts/
printf '#!/bin/sh\nexit 0\n' >ios/scripts/next-version.sh; chmod +x ios/scripts/next-version.sh
git add -A; git commit -qm first; git push -q origin HEAD:main; git checkout -q -b claude/a

fail() { echo "FAIL: $1" >&2; exit 1; }
if POST=1 ios/scripts/compile-app.sh >/dev/null 2>&1; then fail "a build that failed passed"; fi
grep -qx 'state=failure' "$SAID" || fail "no failure was posted"
grep -qx 'context=compile' "$SAID" || fail "the status isn't named compile"
grep -q 'description=ios/App/A.swift:3:1: error: no such name in ~/x' "$SAID" || fail "the first error isn't said"
git fetch -q origin renders/compile/claude/a
log=$(git show FETCH_HEAD:log.txt)
case $log in *"error: no such name"*) ;; *) fail "the log isn't on its branch" ;; esac
case $log in *someone* | *"$dir"*) fail "a folder's name got out" ;; esac
case $log in *"== privacy"*) fail "steps went on after a failure" ;; esac
echo "ok: a failed compile is posted with its log, and stops there"

: >"$SAID"; echo fine >"$dir/log"; .github/scripts/report-compile.sh success "$dir/log" >/dev/null
grep -qx 'state=success' "$SAID" && grep -qx 'description=compiled' "$SAID" || fail "success isn't posted"
echo "ok: a compile that passed is posted"
