#!/bin/bash
# Fails if the built app holds a module of an unfinished piece. A package adds those modules only when
# TOLL_UNFINISHED=1 (renders set it; Xcode Cloud and this check's build never do), so the list is what
# that switch adds, and there is no second list to forget.
#
#   ios/scripts/check-unfinished.sh [path/to/Toll.app]
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
APP=${1:-$(find ~/Library/Developer/Xcode/DerivedData -maxdepth 5 -type d -path '*/Debug-iphonesimulator/Toll.app' | head -1)}
[ -d "$APP" ] || { echo "::error::Toll.app not found"; exit 1; }

names() { # every module a package's targets name or depend on
  swift package --package-path "$1" dump-package | python3 -c '
import json, sys
p = json.load(sys.stdin)
for t in p["targets"]:
    for d in t["dependencies"]:
        for kind in ("byName", "target", "product"):
            if kind in d: print(d[kind][0])
'
}
unfinished=$(for package in "$ROOT"/ios/Packages/*/; do
  comm -13 <(env -u TOLL_UNFINISHED bash -c "$(declare -f names); names '$package'" | sort -u) \
    <(TOLL_UNFINISHED=1 bash -c "$(declare -f names); names '$package'" | sort -u)
done | sort -u)
[ -n "$unfinished" ] || { echo "ok: no unfinished pieces"; exit 0; }

# A debug build keeps its code in Toll.debug.dylib. Swift names every symbol after its module, with the
# name's length in front: $s7Friends…
binaries=$(find "$APP" -type f \( -name 'Toll' -o -name '*.dylib' -o -path '*.appex/*' \) -exec sh -c 'file -b "$1" | grep -q Mach-O && echo "$1"' _ {} \;)
holds() { # grep reads to the end: stopping at the first match kills nm, and pipefail calls that a miss
  local module=$1 binary found=1
  while IFS= read -r binary; do
    if nm "$binary" 2>/dev/null | grep "\$s${#module}${module}" >/dev/null; then echo "${binary##*/}"; found=0; fi
  done <<<"$binaries"
  return $found
}
# TollFeatures is always in the app, so not finding it means this check can't see, not that all is well.
holds TollFeatures >/dev/null || { echo "::error::TollFeatures not found in $APP, so this check is blind"; exit 1; }

status=0
for module in $unfinished; do
  if where=$(holds "$module"); then
    echo "::error::$module isn't finished, and it is in" $where; status=1
  fi
done
[ "$status" = 0 ] && echo "ok: left out:" $unfinished
exit $status
