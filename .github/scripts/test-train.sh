#!/bin/sh
# Tests train.sh in a throwaway repository: what it merges is pushed, and nothing is when it can't.
set -eu
script=$(cd "$(dirname "$0")" && pwd)/train.sh
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
# GitHub stands in: it has one run with a Mac job waiting.
mkdir "$dir/bin"
cat >"$dir/bin/gh" <<'G'
#!/bin/sh
case $2 in
  */render.yml/runs*) cat "$HELD_RUNS" ;;
  *status=queued*) echo 1 ;;
  */runs/1/jobs*) echo "  waiting 9 min  claude/other  render" ;;
  -X) echo "$4" >>"$HELD_RUNS.posted" ;;
esac
G
chmod +x "$dir/bin/gh"
PATH="$dir/bin:$PATH"

git init -q --bare -b main "$dir/origin.git"
git clone -q "$dir/origin.git" "$dir/work" 2>/dev/null
cd "$dir/work"
mkdir -p ios/scripts
echo 'import pathlib, sys; sys.exit(pathlib.Path("broken").exists())' >ios/scripts/check-walls.py
echo one >shared; git add -A; git commit -qm first; git push -q origin HEAD:main
branch() { git checkout -q -B "$1" origin/main; echo "$3" >"$2"; git add -A; git commit -qm "$1"; git push -q origin "$1"; }
branch claude/a a a
branch claude/b b b
branch claude/c shared two
branch claude/d shared three
branch claude/wall broken x
git checkout -q claude/a

fail() { echo "FAIL: $1" >&2; exit 1; }
there() { git ls-remote --exit-code origin "refs/heads/$1" >/dev/null; }

out=$("$script" claude/train-1 claude/a claude/b) || fail "two branches that merge were refused: $out"
git fetch -q origin
git cat-file -e origin/claude/train-1:a && git cat-file -e origin/claude/train-1:b || fail "the train lacks a branch"
case $out in *"waiting 9 min  claude/other"*) ;; *) fail "the Mac line wasn't shown: $out" ;; esac
echo "ok: a train holds every branch named, and the Mac line is shown"

out=$("$script" claude/train-2 claude/c claude/d claude/b 2>&1) || fail "the others didn't go on: $out"
case $out in *"claude/d: conflicts in shared"*) ;; *) fail "the conflict isn't named: $out" ;; esac
git fetch -q origin
git cat-file -e origin/claude/train-2:b && [ "$(git show origin/claude/train-2:shared)" = two ] || fail "the wrong branches are on it"
echo "ok: a conflicted branch is left out and named, and the others go on"

out=$("$script" claude/train-3 claude/a claude/wall 2>&1) || fail "a wall stopped everything: $out"
case $out in *"claude/wall: breaks a wall"*) ;; *) fail "the wall isn't named: $out" ;; esac
git fetch -q origin
! git cat-file -e origin/claude/train-3:broken 2>/dev/null || fail "a broken wall was pushed"
if "$script" claude/train-4 claude/wall >/dev/null 2>&1; then fail "an empty train was pushed"; fi
! there claude/train-4 || fail "an empty train is on origin"
echo "ok: a branch through a wall is left out"

if "$script" claude/train-1 claude/c >/dev/null 2>&1; then fail "a train was written over"; fi
[ "$(git branch --show-current)" = claude/a ] || fail "the caller's checkout moved"
[ "$(git worktree list | wc -l)" = 1 ] || fail "a worktree was left behind"
echo "ok: no train is written over, and the checkout is left as it was"

# Only a picture run from before the lines is held, and release runs it again.
render() { git checkout -q -B "$1" origin/main; mkdir -p .github/workflows; echo "$2" >.github/workflows/render.yml; git add -A; git commit -qm "$1"; git push -q origin "$1"; git rev-parse HEAD; }
old=$(render claude/old "group: render")
new=$(render claude/new "group: mac-side-1")
export HELD_RUNS="$dir/runs"
printf '7 %s claude/old\n8 %s claude/new\n' "$old" "$new" >"$HELD_RUNS"
"$script" hold >/dev/null
"$script" release >/dev/null
posted=$(sed 's|.*/runs/||' "$HELD_RUNS.posted" | tr '\n' ' ')
[ "$posted" = "7/cancel 7/rerun " ] || fail "held and released '$posted', not run 7"
[ "$("$script" release)" = "nothing is held" ] || fail "a released run is still noted"
echo "ok: old picture runs are held and run again, others left alone"

git checkout -q main 2>/dev/null || git checkout -q -B main origin/main
mkdir -p ios/scripts
printf 'ALLOWED = {\n    "A": {"x"},\n}\n' >ios/scripts/check-walls.py
git add -A; git commit -qm list; git push -q origin HEAD:main
branch claude/e ios/scripts/check-walls.py "$(printf 'ALLOWED = {\n    "A": {"x"},\n    "E": {"x"},\n}')"
branch claude/f ios/scripts/check-walls.py "$(printf 'ALLOWED = {\n    "A": {"x"},\n    "F": {"x"},\n}')"
git checkout -q claude/a
out=$("$script" claude/train-5 claude/e claude/f 2>&1) || fail "two additions to a list: $out"
git fetch -q origin
list=$(git show origin/claude/train-5:ios/scripts/check-walls.py)
case $list in *'"E"'*'"F"'*) ;; *) fail "an entry is missing: $list" ;; esac
echo "ok: two branches that added to a list are both kept"

git checkout -q main 2>/dev/null || git checkout -q -B main origin/main
git checkout -q claude/a
mkdir -p ios/Packages/M
branch claude/m ios/Packages/M/Package.swift 'let package = nonsense'
git checkout -q claude/a
if command -v swift >/dev/null; then
  out=$("$script" claude/train-6 claude/m 2>&1) && fail "a manifest that doesn't load was merged: $out"
  case $out in *"claude/m: these don't load"*) ;; *) fail "it isn't named: $out" ;; esac
  echo "ok: a manifest that doesn't load is left out"
fi

# Samples are the train's: what a branch did to those of a file the train has is dropped, a new file's
# are kept, and what's missing is written once, at the end.
git checkout -q -B main origin/main
samples=ios/Packages/Start/Tests/KeptTests/Samples
mkdir -p $samples/old.json ios/scripts
echo as-released >$samples/old.json/1.txt
printf '#!/bin/sh\necho written >%s/old.json/2.txt\n' $samples >ios/scripts/new-sample.sh
chmod +x ios/scripts/new-sample.sh
git add -A; git commit -qm samples; git push -q origin HEAD:main
sample() { git checkout -q -B "$1" origin/main; mkdir -p $samples/old.json $samples/"$2".json
  echo "$1" >$samples/old.json/1.txt; echo "$1" >$samples/old.json/2.txt; echo "$1" >$samples/"$2".json/1.txt
  echo "$1" >"${1#claude/}"; git add -A; git commit -qm "$1"; git push -q origin "$1"; }
sample claude/g new
sample claude/h other
git checkout -q claude/a
out=$("$script" claude/train-6 claude/g claude/h 2>&1) || fail "samples stopped the train: $out"
git fetch -q origin
is() { [ "$(git show "origin/claude/train-6:$samples/$1" 2>/dev/null)" = "$2" ] || fail "$1 isn't '$2': $out"; }
is old.json/1.txt as-released
is old.json/2.txt written
is new.json/1.txt claude/g
is other.json/1.txt claude/h
git cat-file -e origin/claude/train-6:g && git cat-file -e origin/claude/train-6:h || fail "a branch is missing: $out"
echo "ok: a branch's samples of known files are dropped, and the train writes what's missing"
