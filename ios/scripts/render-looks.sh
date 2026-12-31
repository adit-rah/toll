#!/bin/bash
# A set of pages (ios/scripts/looks.txt or one-look.txt) on the iPhone 15 and the smallest iPhone, so that
# two commits give two sets that can be laid side by side. `SCENARIOS=looks ios/scripts/render.sh` comes
# here, and so does `SCENARIOS=one-look`.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-$ROOT/build/renders}
SET=${SCENARIOS:-looks}
list=$ROOT/ios/scripts/$SET.txt
# A `view ` line is only drawn on the iPhone 15.
all=$(sed -e '/^#/d' -e '/^$/d' -e 's/^big //' -e 's/^view //' "$list")
pages=$(sed -e '/^#/d' -e '/^$/d' -e '/^view /d' -e 's/^big //' "$list")
big=$(sed -n 's/^big //p' "$list")

# Built once: render.sh empties the folder it's given, so the app is kept outside it.
if [ -z "${APP:-}" ]; then
  BUILD_ONLY=1 SCENARIOS=$all "$ROOT/ios/scripts/render.sh" "$ROOT/build/looks-build"
  APP=$ROOT/build/render-derived/Build/Products/Debug-iphonesimulator/Toll.app
fi
export APP
rm -rf "$OUT" && mkdir -p "$OUT"
printf '# Renders: %s\n\nCommit `%s`. Each folder has its own index.\n\n' "$SET" "$(git -C "$ROOT" rev-parse --short HEAD)" \
  >"$OUT/README.md"
for device in "iPhone 15:iphone" "iPhone SE (3rd generation):smallest"; do
  udid=$(RENDER_DEVICE=${device%:*} "$ROOT/ios/scripts/render-device.sh")
  name=${device##*:}
  shown=$all
  [ "$name" = iphone ] || shown=$pages
  UDID=$udid SCENARIOS=$shown VARIANTS=light "$ROOT/ios/scripts/render.sh" "$OUT/$name"
  UDID=$udid SCENARIOS=$big VARIANTS=ax5 "$ROOT/ios/scripts/render.sh" "$OUT/$name-largest"
  printf -- '- [%s](%s/README.md) · [largest text](%s-largest/README.md)\n' "${device%:*}" "$name" "$name" >>"$OUT/README.md"
  # One booted at a time: two would slow each other.
  xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
done
