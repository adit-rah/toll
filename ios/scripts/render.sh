#!/bin/bash
# Renders demo scenarios on an iOS simulator (docs/renders.md): for each scenario and variant, a
# screenshot, the accessibility tree, the app's log and any crash report, plus a README.md index.
# Needs macOS with Xcode 26+, python3 and AXe 2.2.0 (docs/renders.md).
#
#   ios/scripts/render.sh [out-dir]          default out-dir: build/renders
#   SCENARIOS  one per line: `<scenario>` or `<scenario>: <axe step>; <axe step>…`
#              (default: every scenario in ALL below). `motion <scenario>: <steps>` also films the
#              steps into motion.mp4, and `wait <seconds>` is a step there (docs/renders.md, "Motion").
#              `looks` and `one-look` are the sets in looks.txt and one-look.txt, on two iPhones
#              (docs/renders.md, "Looks").
#   VARIANTS   any of light dark ax5 dark-ax5 xxxl bold less-motion, space-separated (default: light).
#              xxxl is the largest size below the accessibility sizes. bold has iPhone's Bold Text on,
#              and joins the others, as in bold-ax5.
#   UDID       the simulator to use (default: render-device.sh picks and boots one)
#   XCODEBUILD_ARGS  extra xcodebuild arguments (CI passes its package cache)
#   BUILD_ONLY=1     build and stop
#   APP              a debug simulator build of this commit's Toll.app, to skip building
#   SETTLE     most seconds to wait for a screen to stop changing (default 12)
set -Eeuo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-$ROOT/build/renders}
case ${SCENARIOS:-} in looks | one-look) exec "$ROOT/ios/scripts/render-looks.sh" "$OUT" ;; esac
DERIVED=$ROOT/build/render-derived
BUNDLE=com.advan.toll
ALL="new-list new-lock new-type new-window-roofs-2030 new-window-roofs-2340 new-window-sea-2030 new-window-plain-2030 new-window-widgets new-window-friends"
SCENARIOS=${SCENARIOS:-$(cat "$ROOT/ios/scripts/walk.txt")}
VARIANTS=${VARIANTS:-light}
SETTLE=${SETTLE:-12}
TIMINGS=$OUT/timings.txt
rm -rf "$OUT" && mkdir -p "$OUT" "$DERIVED"
# Whatever stops the run, the published folder says so; fetch-renders.sh would otherwise wait in vain.
trap 'failed_line=$LINENO' ERR
finish() {
  local status=$?
  [ -n "${LOG_PID:-}" ] && kill "$LOG_PID" 2>/dev/null
  if [ "$status" -ne 0 ] && [ ! -f "$OUT/README.md" ]; then
    printf '# Renders\n\nrender.sh stopped at line %s (exit %s). See the workflow log.\n' "${failed_line:-?}" "$status" \
      >"$OUT/README.md"
  fi
}
trap finish EXIT

UDID=${UDID:-$(BOOT=0 "$ROOT/ios/scripts/render-device.sh")}

# Debug, one simulator architecture, no index store (only the editor reads it), the same flags as the
# `ios` workflow. The build folder is kept, so on a Mac the next run builds incrementally. The simulator
# boots afterwards: beside a boot, a runner took three times as long to compile.
started=$SECONDS
if [ -n "${APP:-}" ]; then
  echo "Taking the built app at $APP" >&2
else
  echo "Building..." >&2
  "$ROOT/ios/scripts/write-found.sh"
  # Screens' manifest reads files, and SwiftPM keeps what it read until the manifest itself changes.
  swift package --package-path "$ROOT/ios/Packages/Screens" purge-cache >/dev/null 2>&1 || true
  # shellcheck disable=SC2086
  if ! xcodebuild build -project "$ROOT/ios/Toll.xcodeproj" -scheme Toll -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DERIVED" \
    -skipPackagePluginValidation -skipMacroValidation -disableAutomaticPackageResolution \
    ${XCODEBUILD_ARGS:-} CODE_SIGNING_ALLOWED=NO ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO \
    >"$DERIVED.log" 2>&1; then
    { echo "# Renders"; echo; echo "The build failed. Errors:"; echo; echo '```'
      errors=$(grep -E "error: " "$DERIVED.log" | sort -u | head -100 || true)
      if [ -n "$errors" ]; then echo "$errors"; else tail -60 "$DERIVED.log"; fi
      echo '```'; } >"$OUT/README.md"
    cat "$OUT/README.md" >&2
    exit 1
  fi
  APP=$DERIVED/Build/Products/Debug-iphonesimulator/Toll.app
fi
compiled=$((SECONDS - started))
echo "compile: $compiled s" >"$TIMINGS"
[ -d "$APP" ] || { echo "no $APP" >&2; exit 1; }
if [ "${BUILD_ONLY:-0}" = 1 ]; then cat "$TIMINGS" >&2; exit 0; fi

# Ad hoc, like Xcode signs for the simulator. No entitlements: the simulator refuses restricted ones in a
# signature, so there's no App Group. Family Controls has no simulator support at all.
for inner in "$APP"/Frameworks/* "$APP"/PlugIns/*.appex; do
  if [ -e "$inner" ]; then codesign --force --sign - "$inner"; fi
done
codesign --force --sign - "$APP"

started=$SECONDS
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
booted=$((SECONDS - started))
echo "boot: $booted s" >>"$TIMINGS"
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3

# One log stream for the whole run, cut per capture by line number: a `log show` per screen cost seconds.
APPLOG=$OUT/.app.log
xcrun simctl spawn "$UDID" log stream --style compact --level debug \
  --predicate 'subsystem BEGINSWITH "com.advan.toll"' >"$APPLOG" 2>/dev/null &
LOG_PID=$!
lines() { wc -l <"$APPLOG" | tr -d ' '; }

trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}
  printf '%s' "${s%"${s##*[![:space:]]}"}"
}
# Whether an accessibility tree on stdin names anything. An empty shell names only the application.
labelled() {
  python3 -c '
import json, sys
def labelled(n):
    return bool(n.get("AXLabel")) and n.get("type") != "Application" or any(labelled(c) for c in n.get("children") or [])
try: sys.exit(0 if any(labelled(n) for n in json.load(sys.stdin)) else 1)
except Exception: sys.exit(1)'
}
# What the app is doing while it can't be read: a busy main thread is the app's fault, an idle one is
# the simulator's accessibility. A simulator app is a Mac process, so ps and sample see it.
probe() {
  local pid
  pid=$(sed -n 's/^.*: \([0-9][0-9]*\)$/\1/p' "$1/launch.txt" | head -1)
  [ -n "$pid" ] || return 0
  {
    echo "CPU %, once a second:"
    for _ in 1 2 3 4 5; do ps -o %cpu= -p "$pid" || echo "not running"; sleep 1; done
    echo
    sample "$pid" 3 2>&1 || true
  } >"$1/ax.txt"
}
# Waits until the accessibility tree has content and reads the same twice in a row: the screen has drawn
# and the local Worker has answered. While the app is still launching the tree is an empty shell, which
# is not a screen. Prints the seconds until the first tree with content.
settle() {
  local previous="" current deadline=$((SECONDS + SETTLE)) began=$SECONDS drawn=""
  while [ "$SECONDS" -lt "$deadline" ]; do
    sleep 0.7
    current=$(axe describe-ui --udid "$UDID" 2>/dev/null || true)
    if printf '%s' "$current" | labelled; then
      [ -z "$drawn" ] && drawn=$((SECONDS - began))
      if [ "$current" = "$previous" ]; then break; fi
      previous=$current
    fi
  done
  echo "${drawn:-never}"
}
slug() { printf '%s' "$1" | tr -cs 'A-Za-z0-9' '-' | sed 's/^-//; s/-$//' | cut -c1-60; }
# A `tap --label` may give the start of a label, with either apostrophe: a row or a choice is read as
# its name and what's under it. Rewritten to the one label on screen that fits; left alone otherwise.
resolve() {
  case $1 in "tap "*--label*) ;; *) printf '%s' "$1"; return ;; esac
  axe describe-ui --udid "$UDID" 2>/dev/null | python3 -c '
import json, shlex, sys
words = shlex.split(sys.argv[1])
at = words.index("--label") + 1
def plain(text): return text.replace("\u2019", chr(39))
def labels(nodes):
    for node in nodes:
        if node.get("AXLabel"): yield node["AXLabel"]
        yield from labels(node.get("children") or [])
try: found = list(labels(json.load(sys.stdin)))
except Exception: found = []
wanted = plain(words[at])
for fits in (lambda l: l == words[at], lambda l: plain(l) == wanted,
             lambda l: plain(l).startswith((wanted + ".", wanted + ","))):
    matching = sorted({l for l in found if fits(l)})
    if matching:
        if len(matching) == 1: words[at] = matching[0]
        break
print(shlex.join(words), end="")
' "$1" || printf '%s' "$1"
}
# A page left alone after the lock fades to black after 30 s, which a slow runner reaches between two
# steps. Brought back first, as a finger would: the step is meant for what's underneath.
wake() {
  local back="Tap to bring the screen back"
  case $2 in *"$back"*) return ;; esac
  if axe describe-ui --udid "$UDID" 2>/dev/null | grep -q "$back"; then
    printf 'woke the faded page\n' >>"$1/steps.txt"
    axe tap --label "$back" --udid "$UDID" >>"$1/steps.txt" 2>&1 || true
    sleep 1
  fi
}
# Runs one AXe step. "No input was sent" is safe to send again; any other failure isn't.
act() {
  local dir=$1 step=$2 said try
  for try in 1 2 3; do
    wake "$dir" "$step"
    if said=$(eval "axe $step --udid \"$UDID\"" 2>&1); then
      printf '%s\n' "$said" >>"$dir/steps.txt"
      return
    fi
    printf '%s\n' "$said" >>"$dir/steps.txt"
    case $said in *"No input was sent"*) sleep 2 ;; *) break ;; esac
  done
  echo "step failed: $step" | tee -a "$dir/steps.txt" >&2
}
# Whether a screenshot is one colour from under the status bar to above the home indicator: a launch
# screen, or nothing drawn yet.
blank() {
  local bmp=$1.bmp found=1
  sips -s format bmp --resampleWidth 200 "$1" --out "$bmp" >/dev/null 2>&1 || return 1
  python3 -c '
import struct, sys
data = open(sys.argv[1], "rb").read()
start = struct.unpack_from("<I", data, 10)[0]
width, height = struct.unpack_from("<ii", data, 18)
size = struct.unpack_from("<H", data, 28)[0] // 8
row = (width * size + 3) // 4 * 4
rows = [data[start + i * row : start + i * row + width * size] for i in range(abs(height))]
if height > 0: rows.reverse()
body = rows[len(rows) // 10 : len(rows) * 19 // 20]
sys.exit(0 if len({r[i : i + 3] for r in body for i in range(0, len(r), size)}) == 1 else 1)
' "$bmp" && found=0
  rm -f "$bmp"
  return $found
}
# Takes the picture once it has stopped changing. A page that keeps moving is taken as it is after
# SETTLE seconds; false if it is still blank.
shoot() {
  local png=$1 previous="" current deadline=$((SECONDS + SETTLE))
  while :; do
    xcrun simctl io "$UDID" screenshot "$png" >/dev/null 2>&1 || true
    current=$(shasum <"$png" 2>/dev/null || true)
    if [ "$current" = "$previous" ] && ! blank "$png"; then return 0; fi
    previous=$current
    [ "$SECONDS" -ge "$deadline" ] && break
    sleep 0.7
  done
  [ -f "$png" ] && ! blank "$png"
}
now() { python3 -c 'import time; print(f"{time.time():.3f}")'; }
since() { python3 -c "import time; print(f'{time.time() - $1:.2f}')"; }
# Films a motion line's steps (docs/renders.md, "Motion"): recording starts before the first step
# and stops 1.5 s after the last, with SIGINT so the file is finalised. The steps run back to back,
# without settling. motion.txt says when each started, in seconds from the recording's start.
film() {
  local dir=$1 steps=$2 step recorder began
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$dir/motion.mp4" >"$dir/record.txt" 2>&1 &
  recorder=$!
  for _ in $(seq 50); do
    if grep -q "Recording started" "$dir/record.txt" 2>/dev/null; then break; fi
    sleep 0.1
  done
  began=$(now)
  # A tap in the recording's first moments was sometimes lost.
  sleep 1
  IFS=';' read -r -a parts <<<"$steps"
  for step in "${parts[@]}"; do
    step=$(trim "$step")
    [ -z "$step" ] && continue
    case $step in
      wait\ *) printf '%s %s\n' "$(since "$began")" "$step" >>"$dir/motion.txt"; sleep "${step#wait }" ;;
      *)
        step=$(resolve "$step")
        printf '%s %s\n' "$(since "$began")" "$step" >>"$dir/motion.txt"
        act "$dir" "$step" ;;
    esac
  done
  sleep 1.5
  kill -INT "$recorder" 2>/dev/null || true
  wait "$recorder" 2>/dev/null || true
}

capture() {
  local variant=$1 line=$2 spec scenario steps dir step marker began=$SECONDS first drawn motion="" attempt
  spec=$line
  case $line in "motion "*) motion=1 spec=${line#motion } ;; esac
  scenario=$(trim "${spec%%:*}")
  steps=""
  case $spec in *:*) steps=${spec#*:} ;; esac
  dir=$OUT/$variant/$(slug "$line")
  mkdir -p "$dir"
  marker=$dir/.started
  touch "$marker"
  first=$(($(lines) + 1))
  # A screen that never drew gets one more try from a fresh install.
  for attempt in 1 2; do
    rm -f "$dir/steps.txt" "$dir/motion.txt"
    # A fresh install per capture, so no scenario sees another's data.
    xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    # One scenario that will not open is a finding, not a reason to lose the others.
    if ! { xcrun simctl install "$UDID" "$APP" &&
      xcrun simctl launch "$UDID" "$BUNDLE" -TollDemo "$scenario"; } \
      >"$dir/launch.txt" 2>&1; then
      echo "$variant/$(slug "$line"): did not launch" >&2
    fi
    drawn=$(settle)
    if [ -n "$motion" ]; then
      film "$dir" "$steps"
    elif [ -n "$steps" ]; then
      IFS=';' read -r -a parts <<<"$steps"
      for step in "${parts[@]}"; do
        step=$(trim "$step")
        [ -z "$step" ] && continue
        case $step in
          wait\ *) sleep "${step#wait }" ;;
          *) act "$dir" "$(resolve "$step")"; settle >/dev/null ;;
        esac
      done
    fi
    # Blank is judged by the pixels. An empty accessibility tree is its own finding, and also worth
    # one more try.
    if shoot "$dir/screen.png"; then
      rm -f "$dir/blank"
      if [ "$drawn" != never ]; then break; fi
      echo "$variant/$(slug "$line"): nothing to read, try $attempt" >&2
    else
      echo "$variant/$(slug "$line"): blank, try $attempt" >&2
      touch "$dir/blank"
    fi
  done
  # Half size keeps the renders branch small; FULL_SIZE=1 keeps the simulator's pixels for App Store Connect.
  [ "${FULL_SIZE:-0}" = 1 ] || sips --resampleWidth 600 "$dir/screen.png" >/dev/null
  # Kept for whoever looks into it, under a name nobody takes for the page.
  if [ -f "$dir/blank" ]; then mv "$dir/screen.png" "$dir/blank.png" 2>/dev/null || true; fi
  axe describe-ui --udid "$UDID" >"$dir/ui.json" 2>/dev/null || true
  rm -f "$dir/unread" "$dir/ax.txt"
  if ! labelled <"$dir/ui.json"; then
    touch "$dir/unread"
    probe "$dir"
  fi
  sed -n "${first},\$p" "$APPLOG" >"$dir/log.txt"
  find "$HOME/Library/Logs/DiagnosticReports" -name 'Toll*' -newer "$marker" -exec cp {} "$dir/" \; 2>/dev/null || true
  rm "$marker"
  echo "$variant/$(slug "$line"): $((SECONDS - began)) s, first frame after ${drawn} s" | tee -a "$TIMINGS" >&2
}

# One launch shows every scene that needs no steps, one after another (`new-walk`, RenderWalk.swift).
# A scene with steps or motion keeps a launch of its own, and so do the two that write files and the bare
# page, which isn't one of the walk's.
walks() {
  case $1 in
    "motion "* | *:* | new-bare* | new-list | new-phone-test*) return 1 ;;
  esac
}
WALKER="" WALK_DIR="" WALKED=0
stop_walking() {
  [ -z "$WALKER" ] || xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  WALKER=""
}
start_walking() {
  local launch=$OUT/.walk.txt
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl uninstall "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl install "$UDID" "$APP" >"$launch" 2>&1 || return 1
  WALK_DIR=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/tmp
  xcrun simctl launch "$UDID" "$BUNDLE" -TollDemo new-walk >>"$launch" 2>&1 || return 1
  WALKER=1
}
# The walker's picture of one scene. False if it never said it had drawn it, or drew nothing: the scene
# then gets a launch of its own, and whatever is wrong with it costs no other.
walk() {
  local variant=$1 line=$2 dir marker first deadline began=$SECONDS wait=20
  dir=$OUT/$variant/$(slug "$line")
  if [ -z "$WALKER" ]; then
    start_walking || return 1
    wait=90 # The first launch after a boot is slow.
  fi
  mkdir -p "$dir"
  marker=$dir/.started
  touch "$marker"
  first=$(($(lines) + 1))
  WALKED=$((WALKED + 1))
  mkdir -p "$WALK_DIR"
  printf '%s %s' "$WALKED" "$(trim "$line")" >"$WALK_DIR/walk-next"
  deadline=$((SECONDS + wait))
  until grep -q "drawn $WALKED " "$APPLOG"; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      echo "$variant/$(slug "$line"): never drawn in the walk" >&2
      rm -rf "$dir"
      stop_walking
      return 1
    fi
    sleep 0.1
  done
  xcrun simctl io "$UDID" screenshot "$dir/screen.png" >/dev/null 2>&1 || true
  if [ ! -f "$dir/screen.png" ] || blank "$dir/screen.png"; then
    rm -rf "$dir"
    stop_walking
    return 1
  fi
  cp "$OUT/.walk.txt" "$dir/launch.txt"
  # The first tree after a launch can take a while to fill. A window alone is a drawing with nothing
  # to read, so it isn't waited for.
  deadline=$((SECONDS + SETTLE))
  case $line in new-window-*) deadline=$SECONDS ;; esac
  while :; do
    axe describe-ui --udid "$UDID" >"$dir/ui.json" 2>/dev/null || true
    if labelled <"$dir/ui.json" || [ "$SECONDS" -ge "$deadline" ]; then break; fi
    sleep 0.5
  done
  if ! labelled <"$dir/ui.json" && [[ $line != new-window-* ]]; then
    touch "$dir/unread"
    probe "$dir"
  fi
  [ "${FULL_SIZE:-0}" = 1 ] || sips --resampleWidth 600 "$dir/screen.png" >/dev/null
  sed -n "${first},\$p" "$APPLOG" >"$dir/log.txt"
  find "$HOME/Library/Logs/DiagnosticReports" -name 'Toll*' -newer "$marker" -exec cp {} "$dir/" \; 2>/dev/null || true
  rm "$marker"
  echo "$variant/$(slug "$line"): $((SECONDS - began)) s" | tee -a "$TIMINGS" >&2
}

pages_began=$SECONDS
pictures=0
for variant in $VARIANTS; do
  case $variant in *dark*) appearance=dark ;; *) appearance=light ;; esac
  case $variant in
    *ax5*) size=accessibility-extra-extra-extra-large ;;
    *xxxl*) size=extra-extra-extra-large ;;
    *) size=large ;;
  esac
  xcrun simctl ui "$UDID" appearance "$appearance"
  xcrun simctl ui "$UDID" content_size "$size"
  # simctl has no switch for Bold Text; this is the setting's own key, read when the app launches.
  case $variant in *bold*) bold=true ;; *) bold=false ;; esac
  xcrun simctl spawn "$UDID" defaults write com.apple.Accessibility EnhancedTextLegibilityEnabled -bool "$bold"
  case $variant in *less-motion*) less=true ;; *) less=false ;; esac
  xcrun simctl spawn "$UDID" defaults write com.apple.Accessibility ReduceMotionEnabled -bool "$less"
  # The walk first: a launch of its own removes the app.
  while IFS= read -r line; do
    line=$(trim "$line")
    [ -n "$line" ] || continue
    if walks "$line"; then walk "$variant" "$line" </dev/null || capture "$variant" "$line" </dev/null; fi
  done <<<"$SCENARIOS"
  stop_walking
  while IFS= read -r line; do
    line=$(trim "$line")
    [ -n "$line" ] || continue
    pictures=$((pictures + 1))
    if ! walks "$line"; then capture "$variant" "$line" </dev/null; fi
  done <<<"$SCENARIOS"
done
rm -f "$APPLOG" "$OUT/.walk.txt"
pages=$((SECONDS - pages_began))
{
  echo "total compile: $compiled s"
  echo "total boot: $booted s"
  echo "total pages: $pages s for $pictures pictures"
  echo "seconds a page: $(python3 -c "print(round($pages / max($pictures, 1), 1))")"
} >>"$TIMINGS"

{
  echo "# Renders"
  echo
  echo "Commit \`$(git -C "$ROOT" rev-parse --short HEAD)\` · $(date -u '+%Y-%m-%d %H:%M UTC') ·" \
    "$(xcodebuild -version | sed -n 1p) · $(xcrun simctl list devices -j | python3 -c "
import json, sys
for runtime, ds in json.load(sys.stdin)['devices'].items():
  for d in ds:
    if d['udid'] == '$UDID': print(d['deviceTypeIdentifier'].split('.')[-1], runtime.split('.')[-1])")"
  echo
  echo "Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any"
  echo "crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has"
  echo "the app's CPU use and a sample of what it was doing."
  echo
  printf '| Scenario |'
  for v in $VARIANTS; do printf ' %s |' "$v"; done
  printf '\n|---|'
  for _ in $VARIANTS; do printf -- '---|'; done
  echo
  while IFS= read -r line; do
    [ -z "$(trim "$line")" ] && continue
    printf '| `%s` |' "$line"
    for v in $VARIANTS; do
      if [ -f "$OUT/$v/$(slug "$line")/blank" ]; then
        printf ' **failed: the screen stayed blank**'
      else
        printf ' ![](%s/%s/screen.png)' "$v" "$(slug "$line")"
      fi
      if [ -f "$OUT/$v/$(slug "$line")/unread" ]; then
        printf ' **nothing to read: VoiceOver may be silent here** (ax.txt)'
      fi
      if grep -q '^step failed' "$OUT/$v/$(slug "$line")/steps.txt" 2>/dev/null; then
        printf ' **a step failed: the picture is not after it** (steps.txt)'
      fi
      if [ -f "$OUT/$v/$(slug "$line")/motion.mp4" ]; then printf ' [motion](%s/%s/motion.mp4)' "$v" "$(slug "$line")"; fi
      printf ' |'
    done
    echo
  done <<<"$SCENARIOS"
} >"$OUT/README.md"
echo "Wrote $OUT/README.md" >&2
