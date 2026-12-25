#!/bin/bash
# Asks the Mac to compile a commit, test a package or draw its screens (docs/local-mac.md, "Asking the Mac"). Needs only git.
#
#   ios/scripts/ask-mac.sh compile <branch> [options]
#   ios/scripts/ask-mac.sh render  <branch> [options]     prints the job's id
#   ios/scripts/ask-mac.sh test    <branch> <package> [--filter "<names>"] [options]
#   --commit <sha>      default: the branch's newest on GitHub
#   --scenarios <text>  one per line, as in docs/renders.md (default: all in render.sh)
#   --variants <text>   any of light dark ax5 dark-ax5 xxxl bold (default: light)
#   --device <name>     such as "iPhone SE (3rd generation)" (default: iPhone 17)
#   --by <name>         who asks
#   --wait [folder]     waits for the answer and puts it there (default: build/mac/<kind>)
# Ends with 0 if it passed, 1 if it failed, 2 if the Mac isn't there, 3 if a newer job took its place.
set -euo pipefail
usage() { sed -n '2,/^set /p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit 64; }
[ $# -ge 2 ] || usage
KIND=$1 BRANCH=$2; shift 2
PACKAGE="" FILTER=""
case $KIND in
  compile | render) ;;
  test) case ${1:-} in "" | -* | *[!A-Za-z0-9]*) usage ;; esac; PACKAGE=$1; shift ;;
  *) usage ;;
esac
COMMIT="" SCENARIOS="" VARIANTS=light DEVICE="" BY="" WAIT="" OUT=""
while [ $# -gt 0 ]; do
  case $1 in
    --wait) WAIT=1; shift; case ${1:-} in "" | --*) ;; *) OUT=$1; shift ;; esac; continue ;;
    --commit | --filter | --scenarios | --variants | --device | --by) [ $# -ge 2 ] || usage ;;
    *) usage ;;
  esac
  case $1 in
    --commit) COMMIT=$2 ;; --scenarios) SCENARIOS=$2 ;; --variants) VARIANTS=$2 ;;
    --filter) FILTER=$2 ;; --device) DEVICE=$2 ;; --by) BY=$2 ;;
  esac
  shift 2
done
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
g() { git -C "$ROOT" "$@"; }
# Each asker's own, because the worktrees of one clone share their refs.
MINE=refs/mac-ask/$(date +%s)-$$
INDEX=$(mktemp)
tidy() { rm -f "$INDEX"; for ref in here jobs answer; do g update-ref -d "$MINE/$ref" 2>/dev/null || true; done; }
trap tidy EXIT
PLACE=renders/mac/$BRANCH
[ "$KIND" = render ] || PLACE=renders/mac-compile/$BRANCH
[ "$KIND" != test ] || PLACE=renders/mac-test/$PACKAGE/$BRANCH
LINE="$KIND $BRANCH ${PACKAGE:+$PACKAGE }"
[ -n "$OUT" ] || OUT=$ROOT/build/mac/$KIND

# Whether the Mac said it's there in the last 11 minutes.
there() {
  local try why
  for try in 1 2 3; do
    why=$(g fetch -q --no-write-fetch-head origin "+refs/heads/renders/mac-here:$MINE/here" 2>&1) && break
    # Others may be fetching into this clone at the same moment.
    [ $try -lt 3 ] || { echo "$why" >&2; return 1; }
    [ -z "${ASK_MAC_DEBUG:-}" ] || echo "try $try: $why" >&2
    sleep $try
  done
  g show "$MINE/here:here.txt" | python3 -c '
import datetime, sys
said = dict(line.strip().split(": ", 1) for line in sys.stdin if ": " in line)
at = datetime.datetime.strptime(said["at"], "%Y-%m-%dT%H:%M:%SZ")
old = (datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None) - at).total_seconds()
print("The Mac: %s, %d min ago, %s waiting, about %s min of work" % (
    said["state"], max(0, old // 60), said["waiting"], said.get("minutes", "?")), file=sys.stderr)
sys.exit(0 if old < 660 and said["state"] not in ("away", "stopping") else 1)'
}
gone() { echo "The Mac isn't there. Push [render] or [mac] and GitHub does it (docs/renders.md)." >&2; exit 2; }
there || gone

ON_GITHUB=$(g ls-remote origin "refs/heads/$BRANCH" | cut -f1)
[ -n "$ON_GITHUB" ] || { echo "No branch $BRANCH on GitHub: push it first." >&2; exit 64; }
if [ -n "$COMMIT" ]; then COMMIT=$(g rev-parse --verify "$COMMIT^{commit}"); else COMMIT=$ON_GITHUB; fi
ID=$(date -u +%Y%m%dT%H%M%SZ)-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')
JOB=$(python3 -c '
import json, sys
print(json.dumps(dict(zip(("kind", "branch", "commit", "scenarios", "variants", "device", "by", "package", "filter"), sys.argv[1:]))))
' "$KIND" "$BRANCH" "$COMMIT" "$SCENARIOS" "$VARIANTS" "$DEVICE" "$BY" "$PACKAGE" "$FILTER")

# One file more on mac/jobs. If someone else pushed first, theirs is fetched and this goes on top.
sent=""
for _ in $(seq 10); do
  rm -f "$INDEX"
  parent=()
  if g fetch -q --no-write-fetch-head origin "+refs/heads/mac/jobs:$MINE/jobs" 2>/dev/null; then
    parent=(-p "$(g rev-parse "$MINE/jobs")")
    GIT_INDEX_FILE=$INDEX g read-tree "$MINE/jobs"
  elif [ -n "$(g ls-remote origin refs/heads/mac/jobs)" ]; then sleep 1; continue
  fi
  blob=$(printf '%s\n' "$JOB" | g hash-object -w --stdin)
  GIT_INDEX_FILE=$INDEX g update-index --add --cacheinfo "100644,$blob,jobs/$ID.json"
  tree=$(GIT_INDEX_FILE=$INDEX g write-tree)
  commit=$(g -c user.name="${BY:-ask-mac}" -c user.email=ask-mac@users.noreply.github.com \
    commit-tree "$tree" ${parent[@]+"${parent[@]}"} -m "$LINE${COMMIT:0:7}")
  if g push -q origin "$commit:refs/heads/mac/jobs" 2>/dev/null; then sent=1; break; fi
  sleep $((RANDOM % 3 + 1))
done
[ -n "$sent" ] || { echo "The job couldn't be pushed." >&2; exit 1; }
echo "$ID"
[ -n "$WAIT" ] || exit 0

checked=$SECONDS asked=$SECONDS told=""
while :; do
  if g fetch -q --no-write-fetch-head origin "+refs/heads/$PLACE:$MINE/answer" 2>/dev/null; then
    case $(g log -1 --format=%s "$MINE/answer") in *"$ID"*) break ;; esac
  fi
  if [ $((SECONDS - checked)) -ge 60 ]; then
    checked=$SECONDS
    there || gone
    if [ -z "$told" ] && [ $((SECONDS - asked)) -ge 300 ]; then
      told=1
      echo "Waited 5 minutes. If the Mac's estimate is too long, stop this and push [render] or [mac]:" \
        "GitHub does it then." >&2
    fi
    g fetch -q --no-write-fetch-head origin "+refs/heads/mac/jobs:$MINE/jobs" 2>/dev/null || true
    newer=$(g log --format=%s --name-only "$MINE/jobs" | awk -v want="$LINE" -v id="jobs/$ID.json" '
      /^jobs\// { if (hit && $0 > id) { print; exit } next } NF { hit = index($0, want) == 1 }')
    if [ -n "$newer" ]; then echo "Replaced by $newer" >&2; exit 3; fi
  fi
  sleep 10
done
rm -rf "$OUT" && mkdir -p "$OUT"
g archive "$MINE/answer" | tar -x -C "$OUT"
echo "$KIND of ${COMMIT:0:7} → $OUT" >&2
cat "$OUT/README.md"
[ "$(cat "$OUT/result.txt" 2>/dev/null || echo passed)" = passed ]
