#!/bin/bash
# Opens the released app twice on each set of saved files and says whether its main thread is free.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); cd "$ROOT"
sudo xcode-select -s "$(ls -d /Applications/Xcode_26*.app | sort -V | tail -1)"; xcodebuild -version; ls -d /Applications/Xcode_*.app
UDID=$(ios/scripts/render-device.sh); echo "device $UDID"
xcodebuild build -project ios/Toll.xcodeproj -scheme Toll -configuration Release -destination "id=$UDID" -derivedDataPath build/dd \
  -skipPackagePluginValidation -skipMacroValidation ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO >build.log 2>&1 \
  || { grep -E "error: " build.log | sort -u | head -30; tail -20 build.log; exit 1; }
APP=build/dd/Build/Products/Release-iphonesimulator/Toll.app
for inner in "$APP"/Frameworks/* "$APP"/PlugIns/*.appex; do [ -e "$inner" ] && codesign --force --sign - "$inner" 2>/dev/null; done
codesign --force --sign - "$APP" 2>/dev/null
ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist"); echo "id $ID"
xcrun simctl bootstatus "$UDID" -b >/dev/null; xcrun simctl list devices booted
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch "$UDID" "$ID" >/dev/null; sleep 20; xcrun simctl terminate "$UDID" "$ID"
DATA=$(xcrun simctl get_app_container "$UDID" "$ID" data)
FILES=$(dirname "$(find "$DATA" -name state.json | head -1)"); echo "files: ${FILES#"$DATA"}"
mkdir -p saved out; python3 ios/scripts/open-saved.py "$ROOT" saved
for set in saved/*; do
  name=$(basename "$set"); rm -rf "${FILES:?}"/*; cp "$set"/* "$FILES"/ 2>/dev/null
  for turn in 1 2; do
    pid=$(xcrun simctl launch "$UDID" "$ID" | sed 's/.*: //'); sleep 6
    if ! kill -0 "$pid" 2>/dev/null; then echo "$name $turn: GONE"; continue; fi
    before=$(ps -o time= -p "$pid" | tr -d ' ')
    sample "$pid" 2 -file "out/$name-$turn.txt" >/dev/null 2>&1
    # How many of the main thread's looks found it waiting for something to do.
    python3 - "out/$name-$turn.txt" "$name $turn cpu $before" <<'P'
import re, sys
text = open(sys.argv[1]).read()
graph = text.split("Call graph:", 1)[-1].split("Total number", 1)[0]
main = re.split(r"\n    \d+ Thread_", graph)[1] if "Thread_" in graph else ""
total = int((re.search(r"\n    (\d+) Thread_", graph) or [0, 0])[1])
idle = max([int(n) for n in re.findall(r"(\d+) (?:mach_msg2_trap|__CFRunLoopServiceMachPort)", main)] or [0])
print(f"{sys.argv[2]}: idle {idle} of {total}" + ("" if total and idle > total * 0.5 else "   <-- BUSY"))
if not (total and idle > total * 0.5): print(main[:6000])
P
    xcrun simctl terminate "$UDID" "$ID" 2>/dev/null
  done
  ls "$FILES" | tr '\n' ' '; echo
done
ls -t ~/Library/Logs/DiagnosticReports | grep -i toll
for r in $(ls -t ~/Library/Logs/DiagnosticReports/Toll* 2>/dev/null | head -3); do PYTHONPATH=. python3 -c "print(open('$r').read()[:6000])"; done
xcrun simctl shutdown "$UDID"
