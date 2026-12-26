#!/bin/bash
# Times what a tap waits for, with a made-up person's 90 nights, and draws it. Linux, with `perf`
# (`apt-get install linux-tools-generic`). It can't see drawing: "What happened" notes that on an iPhone.
#
#   ios/scripts/profile-taps.sh out.html ["Before=62=earlier.txt"]
#
# What perf wrote stays beside the page, as out.txt, to compare a later one with.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); page=$(realpath -m "$1"); stacks=${page%.html}.txt
perf=$(ls /usr/lib/linux-tools/*/perf | head -1)
cd "$here/../Packages/Start"
swift build --build-tests -c release -Xswiftc -enable-testing -Xswiftc -g --manifest-cache none \
  --scratch-path .build/profile | tail -1
tests=(.build/profile/release/StartPackageTests.xctest --testing-library swift-testing --filter TapCostTests/profile)
said=$(LOOKS=1500 "$perf" record -e cpu-clock -F 499 --call-graph fp -o "$stacks.data" "${tests[@]}" 2>/dev/null)
grep COST <<<"$said"
ms=$(sed -nE 's/^COST snapshot: ([0-9.e-]+) seconds.*/\1/p' <<<"$said" | awk '{print $1 * 1000}')
"$perf" script -i "$stacks.data" 2>/dev/null | swift demangle --simplified >"$stacks"
rm "$stacks.data"
"$here/flame.py" "$page" ${2:+"$2"} "Now=$ms=$stacks"
