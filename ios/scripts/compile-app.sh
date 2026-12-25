#!/bin/bash
# Compiles the app and its extensions on a Mac and checks what only a built app can show. It's what a
# Mac does for a `[mac]` push and as the first part of a train's `build`, wherever that Mac is.
#
#   ios/scripts/compile-app.sh            every step, the output also in build/compile.log
#   ios/scripts/compile-app.sh <step>     one of: format version build privacy monitor store
#   ios/scripts/compile-app.sh app        where the built app is
#
#   POST=1     after every step, say how it went on the commit: a `compile` status, and if it failed
#              the end of the log on the branch renders/compile/<branch>
#   BRANCH     the branch being compiled (default: the current one)
#   RUN_URL    a page the status links to
#   DERIVED    where Xcode builds (default: build/derived)
set -euo pipefail
cd "$(dirname "$0")/../.."
derived=${DERIVED:-build/derived}
app=$derived/Build/Products/Debug-iphonesimulator/Toll.app
steps="format version build privacy monitor store"

format() {
  swift format lint --recursive --parallel ios/Packages ios/App ios/ShieldConfig ios/ShieldAction ios/Monitor
  # Today's app has a few old warnings, and goes. The new parts start with none.
  for package in ios/Packages/*/; do
    case ${package%/} in */Toll*|*/SleepModel) ;; *) swift format lint --strict --recursive --parallel "$package" ;; esac
  done
}

version() {
  git fetch --tags --quiet origin
  ios/scripts/next-version.sh --check
}

# arm64 only: every iPhone and every Mac runner is arm64, and a second architecture doubled the
# compile for nothing. No index store: only the editor reads it. Package resolution off, as
# Xcode Cloud has it, so a build that Xcode Cloud would refuse fails here first.
build() {
  mkdir -p build
  local status=0
  xcodebuild build -project ios/Toll.xcodeproj -scheme Toll \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    -skipPackagePluginValidation -skipMacroValidation -disableAutomaticPackageResolution \
    CODE_SIGNING_ALLOWED=NO ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO > build/xcodebuild.log 2>&1 || status=$?
  grep -E "(error|warning): " build/xcodebuild.log | grep -E "/ios/(App|ShieldConfig|ShieldAction|Monitor|Packages)/" | sort -u | head -200 || true
  tail -5 build/xcodebuild.log
  return $status
}

# Each target's folder is synchronized, so its PrivacyInfo.xcprivacy is copied by file type,
# with no line in project.pbxproj; a manifest that stopped being copied would otherwise show
# only as a warning after an upload (D131).
privacy() {
  test -d "$app" || { echo "::error::Toll.app not found"; return 1; }
  local count=0 status=0 bundle
  for bundle in "$app" "$app"/PlugIns/*.appex "$app"/Extensions/*.appex; do
    [ -d "$bundle" ] || continue
    count=$((count + 1))
    if plutil -lint -s "$bundle/PrivacyInfo.xcprivacy"; then echo "ok: ${bundle##*/}"
    else echo "::error::no privacy manifest in ${bundle##*/}"; status=1; fi
  done
  [ "$count" -eq 4 ] || { echo "::error::expected the app and 3 extensions, found $count"; status=1; }
  return $status
}

monitor() { ios/scripts/what-monitor-loads.sh "$app"; }

# The check a store build goes through: it has to see what's unfinished in this build.
store() {
  local said
  case " $(.github/scripts/what-changed.sh --loaded) " in
    *" Next "*) ;;
    *) ios/scripts/check-unfinished.sh; return ;;
  esac
  if said=$(ios/scripts/check-unfinished.sh); then echo "::error::the check missed Next"; return 1; fi
  sed 's/^::error::/refused: /' <<<"$said"
  grep -q "Next isn't finished" <<<"$said"
  grep -q "StandIns isn't finished" <<<"$said"
  grep -q "PhoneTest isn't finished" <<<"$said"
}

# Each step in its own shell, so that any command failing in it fails it.
every() {
  for step in $steps; do
    echo "== $step"
    "$BASH" ios/scripts/compile-app.sh "$step" || { echo "== $step failed"; return 1; }
  done
}

case ${1:-all} in
  app) echo "$app" ;;
  all)
    mkdir -p build
    status=0
    every 2>&1 | tee build/compile.log || status=1
    if [ "${POST:-}" = 1 ]; then
      if [ $status = 0 ]; then .github/scripts/report-compile.sh success build/compile.log
      else .github/scripts/report-compile.sh failure build/compile.log; fi
    fi
    exit $status ;;
  format|version|build|privacy|monitor|store) "$1" ;;
  *) echo "no step is called $1" >&2; exit 2 ;;
esac
