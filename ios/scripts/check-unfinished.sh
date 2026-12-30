#!/bin/bash
# The gate for a store build: it fails while the app holds `Next`, what can be tried and isn't the app,
# `StandIns`, what stands in for parts, `Diary`, the last steps for the developers' page, or `PhoneTest`,
# the pages that try a real iPhone and the few lines they need in the app and its extensions. Founders'
# TestFlight builds may hold them (docs/releasing.md).
#
#   ios/scripts/check-unfinished.sh [path/to/Toll.app]   looks in a built debug app
#   ios/scripts/check-unfinished.sh --source             looks at what the app loads, before a build
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
UNFINISHED="Next NextDevice StandIns PhoneTest Diary"

if [ "${1:-}" = "--source" ]; then
  cd "$ROOT"
  loaded=$(.github/scripts/what-changed.sh --loaded)
  # AppRoot is always loaded, so not seeing it means this check is blind, not that all is well.
  case " $loaded " in *" AppRoot "*) ;; *) echo "::error::can't tell what the app loads"; exit 1 ;; esac
  status=0
  # The parts the app starts with something standing in for them. A real release needs none.
  list=ios/Packages/Start/Sources/StartDevice/StandingIn.swift
  case " $loaded " in *" Start "*)
    if ! grep -qF 'static let parts: [AppPart] = []' "$list" 2>/dev/null; then
      echo "::error::parts still stand in, or their list is gone: $list"; status=1
    fi
    # Friends that can't be reached: a tab that only says so isn't for anyone who paid.
    place=ios/Packages/Start/Sources/StartDevice/PostPlace.swift
    if ! grep -qF 'static let now: PostPlace? =' "$place" 2>/dev/null ||
      grep -qF 'static let now: PostPlace? = nil' "$place"; then
      echo "::error::the post office has no address: $place"; status=1
    fi ;;
  esac
  # "It's urgent" when the lock can't answer: on the bare page, and in the app when it has no lock.
  # Anything but the lock's own way out opens apps with no timer that locks them again.
  case " $loaded " in *" Trouble "*)
    for file in BareLock RealLock; do
      file=ios/Packages/AppRoot/Sources/AppRootOnPhone/$file.swift
      if ! sed 's|//.*||' "$file" 2>/dev/null | grep -qF 'BareWayOut()'; then
        echo "::error::\"It's urgent\" can still unlock with no timer: $file doesn't use BareWayOut"; status=1
      fi
    done ;;
  esac
  for package in $loaded; do
    if [ "$package" = Next ]; then echo "::error::Next isn't finished, and the app loads it"; status=1; fi
    if [ "$package" = PhoneTest ]; then echo "::error::PhoneTest isn't finished, and the app loads it"; status=1; fi
    # By what it is, and not by the folder that held it: moving or renaming one opens nothing.
    if [ "$package" != Diary ] && grep -qsE '^[^#]*\bDiary\b' "ios/Packages/$package/Walls"; then
      echo "::error::Diary isn't finished, and $package loads it"; status=1
    fi
    if [ "$package" != Promises ] && grep -q 'name: "StandIns"' "ios/Packages/$package/Package.swift"; then
      echo "::error::StandIns isn't finished, and $package loads it"; status=1
    fi
  done
  # Start loads the diary for a test. What a part itself may load is in its Walls (check-walls.py).
  told=$(grep -lE '^[^#]*\bDiary\b' ios/Packages/*/Walls 2>/dev/null | grep -v '/\(RunningApp\|Diary\)/' || true)
  if [ -n "$told" ]; then echo "::error::Diary is for the developers' page, through RunningApp alone, and it is in" $told; status=1; fi
  # Doors to pages nobody has built.
  if grep -qs '^later ' ios/Packages/Screens/Features/*; then
    echo "::error::some pages open one that isn't built, listed in Screens/Features"; status=1
  fi
  # The phone test's lines outside its package are compiled whatever the app loads.
  left=$(grep -rliI "phonetest" ios/App ios/Monitor ios/ShieldAction ios/ShieldConfig ios/Widgets ios/Config \
    ios/Packages/AppRoot/Sources ios/Packages/Lock/Sources 2>/dev/null || true)
  if [ -n "$left" ]; then echo "::error::PhoneTest isn't finished, and it is in" $left; status=1; fi
  [ "$status" = 0 ] && echo "ok: nothing unfinished"
  exit $status
fi

APP=${1:-$(find ~/Library/Developer/Xcode/DerivedData -maxdepth 5 -type d -path '*/Debug-iphonesimulator/Toll.app' | head -1)}
[ -d "$APP" ] || { echo "::error::Toll.app not found"; exit 1; }

# A debug build keeps its code in Toll.debug.dylib. Swift names every symbol after its module, with the
# name's length in front: $s4Next…
binaries=$(find "$APP" -type f \( -name 'Toll' -o -name '*.dylib' -o -path '*.appex/*' \) -exec sh -c 'file -b "$1" | grep -q Mach-O && echo "$1"' _ {} \;)
holds() { # grep reads to the end: stopping at the first match kills nm, and pipefail calls that a miss
  local module=$1 binary found=1
  while IFS= read -r binary; do
    if nm "$binary" 2>/dev/null | grep "\$s${#module}${module}" >/dev/null; then echo "${binary##*/}"; found=0; fi
  done <<<"$binaries"
  return $found
}
# The root's module is always in the app, so not finding it means this check can't see (a stripped binary,
# say), not that all is well.
holds AppRootOnPhone >/dev/null || { echo "::error::AppRootOnPhone not found in $APP, so this check is blind"; exit 1; }

status=0
for module in $UNFINISHED; do
  if where=$(holds "$module"); then
    echo "::error::$module isn't finished, and it is in" $where; status=1
  fi
done
# Its types in the extensions carry the extension's module name, not the package's.
while IFS= read -r binary; do
  if nm "$binary" 2>/dev/null | grep "PhoneTest" >/dev/null; then
    echo "::error::PhoneTest isn't finished, and it is in ${binary##*/}"; status=1
  fi
done <<<"$binaries"
[ "$status" = 0 ] && echo "ok: nothing unfinished"
exit $status
