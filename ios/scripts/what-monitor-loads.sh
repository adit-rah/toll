#!/bin/bash
# Lists what the monitor is made of and what iPhone loads for it, and fails when that's more than the
# lock. It has about 6 MB, and a lock that iPhone kills locks nothing.
#
#   ios/scripts/what-monitor-loads.sh <Toll.app>
set -uo pipefail
monitor="$1/PlugIns/TollMonitor.appex"
# A debug build keeps its code in a library beside the program.
code="$monitor/TollMonitor.debug.dylib"; [ -f "$code" ] || code="$monitor/TollMonitor"
[ -f "$code" ] || { echo "::error::no monitor in $1"; exit 1; }
parts=$(nm "$code" 2>/dev/null | python3 -c '
import re, sys
found = re.finditer(r"\$s(\d+)(\w+)", sys.stdin.read())
print("\n".join(sorted({m[2][:int(m[1])] for m in found})))')
ours=$(ls "$(dirname "$0")"/../Packages/*/Sources)
echo "Ours:"; loaded=$(comm -12 <(sort -u <<<"$parts") <(sort -u <<<"$ours")); echo "$loaded"
echo "Apple's:"; frameworks=$(otool -L "$code" | grep -oE '[A-Za-z]+\.framework' | sort -u); echo "$frameworks"
stat -f "%z bytes" "$code"
status=0
grep -q '^LockDevice$' <<<"$loaded" || { echo "::error::the lock wasn't found in it, so this check sees nothing"; status=1; }
for part in $loaded; do
  case $part in LockDevice|LockRules|Promises) ;; *) echo "::error::the monitor loads $part"; status=1 ;; esac
done
for framework in $frameworks; do
  case $framework in UIKit.framework|SwiftUI.framework|FamilyControls.framework) echo "::error::the monitor loads $framework"; status=1 ;; esac
done
exit $status
