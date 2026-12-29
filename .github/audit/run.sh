#!/bin/bash
# run.sh <Toll.app> <out> <0|1 largest text>: audits every made-up scene on the smallest iPhone.
set -euo pipefail
APP=$1 OUT=$2 LARGEST=$3
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
mkdir -p "$OUT"
pages=$(grep -rhoE 'PageID\("[A-Za-z0-9_-]+"\)' "$ROOT"/ios/Packages/{Screens,Promises,Stage}/Sources |
  sed -E 's/.*\("(.*)"\)/new-page-\1/' | sort -u)
demos="list lock type bare bare-open parts parts2 parts3 parts4 parts5 parts6 parts7 parts8 letters goodnight \
home day locked question keeps plan yourplan friends cantsleep unlock settings \
window-roofs-2030 window-roofs-2340 window-sea-2030 window-plain-2030 window-widgets window-friends"
scenes="$(for d in $demos; do echo "new-$d"; done) $pages"
# States a page only shows when asked.
scenes="$scenes new-page-tonight+locked new-page-tonight+0114+locked new-page-tonight+new new-page-unlock+none-left"
UDID=$(RENDER_DEVICE="iPhone SE (3rd generation)" BOOT=0 "$ROOT/ios/scripts/render-device.sh")
xcrun simctl list devices | grep "$UDID" | tee "$OUT/device.txt"
xcrun simctl list devices -j | grep -B8 -A3 "$UDID" | grep deviceTypeIdentifier >>"$OUT/device.txt" || true
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" "$APP"
TEST_RUNNER_SCENES="$(echo $scenes)" TEST_RUNNER_LARGEST=$LARGEST xcodebuild test \
  -project "$HERE/Audit.xcodeproj" -scheme Audit -destination "id=$UDID" \
  -resultBundlePath "$OUT/result.xcresult" >"$OUT/build.log" 2>&1 || true
grep -E "^(PAGE|ISSUE|FAILED)\|" "$OUT/build.log" >"$OUT/issues.txt" || { grep -E "error|failed" "$OUT/build.log" | head -40; exit 1; }
xcrun xcresulttool export attachments --path "$OUT/result.xcresult" --output-path "$OUT/shots" || true
for f in "$OUT"/shots/*.png; do sips --resampleWidth 375 "$f" >/dev/null; done
rm -rf "$OUT/result.xcresult"
tail -c 20000 "$OUT/build.log" >"$OUT/tail.log" && rm "$OUT/build.log"
