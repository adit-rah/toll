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
  *status=queued*) echo 1 ;;
  */runs/1/jobs*) echo "  waiting 9 min  claude/other  render" ;;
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

if out=$("$script" claude/train-2 claude/c claude/d 2>&1); then fail "a conflict was pushed"; fi
case $out in *"claude/d conflicts"*shared*) ;; *) fail "the conflict isn't named: $out" ;; esac
! there claude/train-2 || fail "a conflicted train is on origin"
echo "ok: a conflict is named and nothing is pushed"

if "$script" claude/train-3 claude/a claude/wall >/dev/null 2>&1; then fail "a broken wall was pushed"; fi
! there claude/train-3 || fail "a train through a wall is on origin"
echo "ok: a broken wall stops the train"

if "$script" claude/train-1 claude/c >/dev/null 2>&1; then fail "a train was written over"; fi
[ "$(git branch --show-current)" = claude/a ] || fail "the caller's checkout moved"
[ "$(git worktree list | wc -l)" = 1 ] || fail "a worktree was left behind"
echo "ok: no train is written over, and the checkout is left as it was"
