#!/bin/bash
# crash.sh <Toll.app> <out> <scene>: opens one scene 40 times at the usual text size (the largest is done), audited each time.
set -euo pipefail
APP=$1 OUT=$2 SCENE=$3
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
mkdir -p "$OUT"
UDID=$(RENDER_DEVICE="iPhone SE (3rd generation)" BOOT=0 "$ROOT/ios/scripts/render-device.sh")
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" "$APP"
common=(-project "$HERE/Audit.xcodeproj" -scheme Audit -destination "id=$UDID" -derivedDataPath "$OUT/../audit-derived")
xcodebuild build-for-testing "${common[@]}" >"$OUT/build.log" 2>&1
t0=$SECONDS
for largest in 0; do
  left=40 lost=0 rounds=0
  while [ $left -gt 0 ] && [ $rounds -lt 15 ] && [ $((SECONDS - t0)) -lt 300 ]; do
    rounds=$((rounds + 1))
    list=$(for _ in $(seq $left); do printf '%s ' "$SCENE"; done)
    TEST_RUNNER_SCENES="$list" TEST_RUNNER_LARGEST=$largest xcodebuild test-without-building "${common[@]}" >"$OUT/round.log" 2>&1 || true
    started=$(grep -c "^START|" "$OUT/round.log" || true)
    finished=$(grep -c "^DONE|" "$OUT/round.log" || true)
    [ "$started" -gt 0 ] || { grep -E "error" "$OUT/round.log" | head; exit 1; }
    [ "$started" = "$finished" ] || lost=$((lost + started - finished))
    left=$((left - started))
    find "$HOME/Library/Logs/DiagnosticReports" -name 'Toll*' -exec cp {} "$OUT/" \;
    echo "largest=$largest so far: opened=$((40 - left)) lost=$lost"
  done
  echo "largest=$largest opened=$((40 - left)) lost=$lost" | tee -a "$OUT/result.txt"
done
find "$HOME/Library/Logs/DiagnosticReports" -name 'Toll*' -exec cp {} "$OUT/" \;
ls "$OUT" | grep -c ips | sed 's/^/crash reports: /' | tee -a "$OUT/result.txt"
rm -f "$OUT/build.log" "$OUT/round.log"
