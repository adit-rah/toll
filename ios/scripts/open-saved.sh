#!/bin/bash
# Opens each version on the same saved files for 70 seconds, and says whether its main thread is ever free.
set -uo pipefail
# Kept elsewhere, since every version brings its own folder.
if [ -z "${MOVED:-}" ]; then cp "$0" "$RUNNER_TEMP/open-saved.sh"; MOVED=$(cd "$(dirname "$0")/../.." && pwd) exec bash "$RUNNER_TEMP/open-saved.sh"; fi
ROOT=$MOVED; TOOLS=$(mktemp -d); cp -R "$ROOT/ios/scripts/open-saved.py" "$ROOT/ios/scripts/render-device.sh" "$TOOLS/"
cp -R "$ROOT/ios/Packages/TollCore/Tests/TollCoreTests/Fixtures" "$TOOLS/Fixtures"; cd "$ROOT"
sudo xcode-select -s "$(ls -d /Applications/Xcode_26*.app | sort -V | tail -1)"; xcodebuild -version
UDID=$("$TOOLS/render-device.sh"); xcrun simctl bootstatus "$UDID" -b >/dev/null; xcrun simctl list devices booted | grep -B1 Booted
sed -i '' "s#root / \"ios/Packages/TollCore/Tests/TollCoreTests/Fixtures\"#root / \"Fixtures\"#" "$TOOLS/open-saved.py"
SAVED="$TOOLS/saved"; mkdir "$SAVED"; python3 "$TOOLS/open-saved.py" "$TOOLS" "$SAVED" || exit 1
root=ios/Packages/TollFeatures/Sources/TollFeatures/App/RootView.swift
look() {
  sample "$1" 1 -file "$TOOLS/s.txt" >/dev/null 2>&1
  python3 - "$TOOLS/s.txt" <<'P'
import re, sys
text = open(sys.argv[1]).read()
main = re.split(r"\n    \d+ Thread_", text.split("Call graph:", 1)[-1].split("Total number", 1)[0])
main = main[1] if len(main) > 1 else ""
total = max([int(n) for n in re.findall(r"\+ (\d+) start  \(in dyld\)", main)] or [0])
idle = max([int(n) for n in re.findall(r"(\d+) (?:mach_msg2_trap|__CFRunLoopServiceMachPort)", main)] or [0])
first = "first commit" if "_firstCommitBlock" in main else "layout" if "layoutSubviews" in main else "-"
print(f"idle {idle}/{total} {first} timeline={'UpdateFilter' in main}", end="")
P
}
try() { # name, what to check out, a change to make
  # The whole folder goes first: a file only another version had would be built too.
  git rm -rq --cached ios; rm -rf ios; git checkout -q "$2" -- ios || { echo "== $1: no $2"; return; }
  [ -z "${3:-}" ] || python3 -c "$3" "$root" || return
  rm -rf build/dd/Build/Products
  xcodebuild build -project ios/Toll.xcodeproj -scheme Toll -configuration Release -destination "id=$UDID" -derivedDataPath build/dd \
    -skipPackagePluginValidation -skipMacroValidation ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO >build.log 2>&1 \
    || { echo "== $1: didn't build"; grep -E "error: " build.log | sort -u | head -8; return; }
  local app=build/dd/Build/Products/Release-iphonesimulator/Toll.app
  local id; id=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Info.plist")
  for inner in "$app"/Frameworks/* "$app"/PlugIns/*.appex; do [ -e "$inner" ] && codesign --force --sign - "$inner" 2>/dev/null; done
  codesign --force --sign - "$app" 2>/dev/null
  echo "== $1 ($(date -u +%H:%M:%S))"
  for set in ${SETS:-recent-bought raw-v15}; do
    local args=(); case "$set" in new-*) args=(-TollDemo "$set") ;; esac
    xcrun simctl uninstall "$UDID" "$id" 2>/dev/null; xcrun simctl install "$UDID" "$app"
    local files; files="$(xcrun simctl get_app_container "$UDID" "$id" data)/tmp/group.com.advan.toll"
    mkdir -p "$files"; cp "$SAVED/$set"/* "$files"/ 2>/dev/null
    local pid; pid=$(xcrun simctl launch "$UDID" "$id" ${args[@]+"${args[@]}"} | sed 's/.*: //')
    local began=$SECONDS
    for at in ${TIMES:-8 30 70}; do
      while (( SECONDS - began < at )); do sleep 1; done
      kill -0 "$pid" 2>/dev/null || { echo "  $set ${at}s: gone"; break; }
      echo "  $set ${at}s: $(look "$pid"), cpu and memory $(ps -o time=,rss= -p "$pid" | tr -s ' ')"
    done
    xcrun simctl terminate "$UDID" "$id" 2>/dev/null
  done
}
outer=$(echo 'import sys;p=sys.argv[1];s=open(p).read();a="""    TimelineView(.everyMinute) { context in
      content.tollPalette(night: night(at: context.date), scheme: scheme)
    }"""
assert a in s;open(p,"w").write(s.replace(a,"    content.tollPalette(night: night(at: Date()), scheme: scheme)"))')
inner='import sys;p=sys.argv[1];s=open(p).read();a="TimelineView(.everyMinute) { _ in"
assert a in s;open(p,"w").write(s.replace(a,"Group {"))'
try "v0.3.8" v0.3.8
try "v0.3.8 without the outer clock" v0.3.8 "$outer"
try "v0.3.8 without the inner clock" v0.3.8 "$inner"
try "v0.3.2" v0.3.2
try "v0.3.3" v0.3.3
try "v0.3.11" v0.3.11
SETS="recent-bought raw-v15 00-new" TIMES="8 30" try "main" origin/main
moving='import sys
def change(p, a, b):
  s=open(p).read();assert a in s, a;open(p,"w").write(s.replace(a,b))
p="ios/Packages/Next/Sources/Next/NextRoot.swift"
change(p,"{ Date(timeIntervalSince1970: 1_798_068_000) }","{ Date() }")
change(p,"clock: now, runs: false","clock: now, runs: true")
change(p,"WindowScene(other)","WindowScene(other, runs: true)")'
SETS="new-page-tonight new-page-tonight+locked new-window-lake-2030 new-window-rain-0114" TIMES="8 30" try "main, its pages moving" origin/main "$moving"
xcrun simctl shutdown "$UDID"
