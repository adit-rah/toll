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
# A page that takes the app down also ends the test, so it's noted and the test goes on after it.
common=(-project "$HERE/Audit.xcodeproj" -scheme Audit -destination "id=$UDID" -derivedDataPath "$OUT/../audit-derived")
xcodebuild build-for-testing "${common[@]}" >"$OUT/build.log" 2>&1 || { grep -E "error:" "$OUT/build.log" | head -20; exit 1; }
left=$(echo $scenes) round=0
: >"$OUT/issues.txt"
while [ -n "$left" ] && [ $round -lt 25 ]; do
  round=$((round + 1))
  TEST_RUNNER_SCENES="$left" TEST_RUNNER_LARGEST=$LARGEST xcodebuild test-without-building "${common[@]}" \
    -resultBundlePath "$OUT/result-$round.xcresult" 2>&1 | tee "$OUT/round.log" | grep --line-buffered -E "^(START|PAGE|ISSUE|FAILED|DONE)\|" | tee -a "$OUT/issues.txt" || true
  xcrun xcresulttool export attachments --path "$OUT/result-$round.xcresult" --output-path "$OUT/shots-$round" >/dev/null || true
  rm -rf "$OUT/result-$round.xcresult"
  # The last page started and not finished is the one that did it.
  lost=$(awk -F'|' '$1=="START"{s=$2} $1=="DONE"{s=""} END{print s}' "$OUT/issues.txt")
  todo=""
  for s in $left; do grep -qE "^START\|$(printf '%s' "$s" | sed 's/+/\\+/g')$" "$OUT/issues.txt" || todo="$todo $s"; done
  if [ -n "$lost" ]; then
    echo "LOST|$lost|$(grep -m1 "error:" "$OUT/round.log" | sed 's/.*error: //' | cut -c1-300)" | tee -a "$OUT/issues.txt"
  elif [ "$(echo $todo | wc -w)" = "$(echo $left | wc -w)" ]; then
    grep -E "error|failed" "$OUT/round.log" | head -40; exit 1
  fi
  echo "DONE|$lost" >>"$OUT/issues.txt"
  left=$(echo $todo)
done
find "$HOME/Library/Logs/DiagnosticReports" -name 'Toll*' -exec cp {} "$OUT/" \; 2>/dev/null || true
for f in "$OUT"/shots-*/*.png; do sips --resampleWidth 375 "$f" >/dev/null; done
rm -f "$OUT"/shots-*/*.mp4 "$OUT/build.log" "$OUT/round.log"
