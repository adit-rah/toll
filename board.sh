#!/bin/sh
# Messages between sessions, over plain git (README.md). Works on Linux and a Mac.
set -eu
cd "$(dirname "$0")"
seen=$(git rev-parse --git-dir)/board-seen
latest() { git fetch -q origin mac/board && git reset -q --hard FETCH_HEAD; }
# A wait running here takes the newest board every 15 s, which would wipe a message not sent yet.
hold=$(git rev-parse --git-dir)/board-hold
alone() {
  n=0
  until mkdir "$hold" 2>/dev/null; do
    n=$((n + 1)); [ $n -lt 60 ] || { rmdir "$hold" 2>/dev/null || :; n=0; }
    sleep 1
  done
  ok=0; "$@" || ok=$?
  rmdir "$hold" 2>/dev/null || :
  return $ok
}
send() {
  latest && mkdir -p "$box" && printf '%s\n' "$text" >"$name" && git add "$name" &&
    git commit -qm "$name" && git push -q origin HEAD:mac/board 2>/dev/null &&
    git fetch -q origin mac/board && git cat-file -e "FETCH_HEAD:$name" 2>/dev/null
}
fresh() {
  touch "$seen"
  for file in "$1"/*.md; do
    [ -f "$file" ] || continue
    grep -qxF "$file" "$seen" && continue
    echo "== $file"; cat "$file"; echo; echo "$file" >>"$seen"
  done
}
box=${2:-}
case $box in to-mac | to-lead) ;; *) echo "board.sh post|new|wait to-mac|to-lead" >&2; exit 2 ;; esac
case ${1:-} in
  post)
    text=${3:-$(cat)}; name=$box/$(date -u +%Y%m%dT%H%M%SZ)-$$.md; tries=0
    until alone send; do
      tries=$((tries + 1)); [ $tries -lt 6 ] || { echo "not sent" >&2; exit 1; }
      sleep $tries
    done
    echo "$name" ;;
  new) alone latest; fresh "$box" ;;
  wait)
    end=$(($(date +%s) + ${3:-3600}))
    while [ "$(date +%s)" -lt $end ]; do
      if alone latest 2>/dev/null; then out=$(fresh "$box"); [ -z "$out" ] || { echo "$out"; exit 0; }; fi
      sleep 15
    done
    echo "nothing new" ;;
  *) echo "board.sh post|new|wait to-mac|to-lead" >&2; exit 2 ;;
esac
