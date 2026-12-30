#!/bin/sh
# Tests what-changed.sh in a throwaway repository: a document can't hide a change to the app.
set -eu
script=$(cd "$(dirname "$0")" && pwd)/what-changed.sh
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
cd "$dir"
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset GITHUB_REF_NAME GITHUB_EVENT_NAME
git init -q -b main
commit() { mkdir -p "$(dirname "$1")"; echo "$2" >>"$1"; git add -A; git commit -qm "$2"; }
want() { # name, expected
  got=$("$script" | tr '\n' ' ')
  [ "$got" = "$2 " ] || { echo "FAIL $1: wanted '$2', got '$got'" >&2; exit 1; }
  echo "ok: $1"
}
project=ios/Toll.xcodeproj/project.pbxproj
commit $project 'relativePath = Packages/App;'
commit ios/Packages/App/Package.swift 'dependencies: [.package(path: "../Core"), .package(path: "../Next")]'
commit ios/Packages/Core/Package.swift '// nothing'
commit ios/Packages/Next/Package.swift 'dependencies: [.package(path: "../Part")]'
commit ios/Packages/Part/Package.swift '// nothing'
commit ios/Packages/Loose/Package.swift '// nothing'
commit ios/a one; want "no release yet: build everything" "app=true model=true post=true"
git tag v0.1.0
want "released, nothing new" "app=false model=false post=false"
commit docs/a doc; want "a document alone" "app=false model=false post=false"
if "$script" --released; then echo "FAIL a document alone would release" >&2; exit 1; fi
commit ios/a two; want "the app" "app=true model=false post=false"
commit docs/a doc2; want "a document right after the app" "app=true model=false post=false"
"$script" --released || { echo "FAIL a document hid a release" >&2; exit 1; }
git tag v0.1.1
releases() { # name, yes or no
  if "$script" --released; then got=yes; else got=no; fi
  [ "$got" = "$2" ] || { echo "FAIL $1: wanted $2, got $got" >&2; exit 1; }
  echo "ok: $1"
}
commit ios/Packages/Loose/a x; want "a package the app doesn't load is still built and tested" "app=true model=false post=false"
releases "and sends nobody a build" no
commit ios/Packages/Core/Tests/a x; commit ios/scripts/a x; releases "nor do tests and scripts" no
commit ios/Packages/Next/a x; releases "the new app does" yes
git tag v0.1.2
commit ios/Packages/Part/a x; releases "and a part it loads" yes
git tag v0.1.3
git update-ref refs/remotes/origin/main HEAD
git switch -qc piece
commit docs/b doc; want "a branch with a document" "app=false model=false post=false"
commit ios/b app; commit docs/b doc; want "a branch with the app, then a document" "app=true model=false post=false"
commit datascience/a m; want "a branch with the model" "app=true model=true post=false"
git switch -qc server main
commit post-office/src/a x; want "a branch with the server" "app=true model=false post=true"
git switch -qc samples main
commit ios/Packages/Start/Tests/KeptTests/Samples/a x; commit docs/c doc
want "a branch with samples and words" "app=false model=false post=false"
GITHUB_REF_NAME=claude/train-1; export GITHUB_REF_NAME
want "a train never skips its samples" "app=true model=false post=false"
unset GITHUB_REF_NAME
GITHUB_EVENT_NAME=workflow_dispatch; export GITHUB_EVENT_NAME
want "nor does a run started by hand" "app=true model=false post=false"
unset GITHUB_EVENT_NAME
# However many files: all of them are looked at.
for n in $(seq 1 400); do echo x >"docs/many$n"; done; mkdir -p ios; echo x >ios/zz; git add -A; git commit -qm many
want "the app's file after 400 others" "app=true model=false post=false"

# What to test: the commits' own words since the release before, at most 5 lines.
notes=$(dirname "$script")/../../ios/ci_scripts/what-to-test.sh
says() { # name, tag, expected
  got=$("$notes" "$2" | tr '\n' '|')
  [ "$got" = "$3" ] || { echo "FAIL $1: wanted '$3', got '$got'" >&2; exit 1; }
  echo "ok: $1"
}
git switch -q main
git tag v0.1.9
for n in 1 2 3; do commit ios/Packages/Next/n "change $n (#$n)"; done
commit docs/n "a document only"; commit ios/Packages/Next/n "Failing tests: not news"
git tag v0.1.10
says "the merged words" v0.1.10 "change 3|change 2|change 1|"
for n in 1 2 3 4 5 6; do commit ios/Packages/Next/n "more $n"; done
git tag v0.1.11
says "never more than 5 lines" v0.1.11 "more 6|more 5|more 4|more 3|And 2 more changes.|"

# A store build is refused while the app holds anything unfinished, and when it can't tell.
store=$(dirname "$script")/../../ios/scripts/check-unfinished.sh
mkdir -p .github/scripts ios/scripts; cp "$script" .github/scripts/; cp "$store" ios/scripts/
refused() { # name, what it says
  if got=$(ios/scripts/check-unfinished.sh --source); then echo "FAIL $1: passed: $got" >&2; exit 1; fi
  case $got in *"$2"*) echo "ok: $1" ;; *) echo "FAIL $1: said '$got'" >&2; exit 1 ;; esac
}
printf '.package(path: "../AppRoot")\n' >ios/Packages/App/Package.swift
commit ios/Packages/AppRoot/Package.swift '.package(path: "../Next")'
refused "Next in a store build" "Next isn't finished"
echo '.product(name: "StandIns", package: "Promises")' >ios/Packages/AppRoot/Package.swift
refused "stand-ins in a store build" "StandIns isn't finished"
echo '.package(path: "../Start")' >ios/Packages/AppRoot/Package.swift
mkdir -p ios/Packages/Start/Sources/StartDevice
touch ios/Packages/Start/Package.swift
refused "no list of stand-ins" "stand in"
list=ios/Packages/Start/Sources/StartDevice/StandingIn.swift
echo 'static let parts: [AppPart] = [.lock]' >"$list"
refused "a part still standing in" "stand in"
echo 'static let parts: [AppPart] = []' >"$list"
place=ios/Packages/Start/Sources/StartDevice/PostPlace.swift
refused "nobody says where the post office is" "no address"
echo 'static let now: PostPlace? = nil' >"$place"
refused "a post office with no address" "no address"
echo 'static let now: PostPlace? = PostPlace(office: office, links: links)' >"$place"
ios/scripts/check-unfinished.sh --source >/dev/null || { echo "FAIL an empty list is refused" >&2; exit 1; }
echo '// nothing' >ios/Packages/AppRoot/Package.swift
ios/scripts/check-unfinished.sh --source >/dev/null || { echo "FAIL a finished app is refused" >&2; exit 1; }
echo "ok: a finished app passes"
list=ios/Packages/Screens/Features; mkdir -p $list
printf 'feature Shop\nlater shop\n' >$list/Shop
refused "a page that opens one nobody built" "isn't built"
echo 'feature Shop' >$list/Shop
ios/scripts/check-unfinished.sh --source >/dev/null || { echo "FAIL a finished app with pages is refused" >&2; exit 1; }
echo "ok: a finished app with pages passes"
rm -r ios/Packages/Screens
echo '.package(path: "../Trouble")' >ios/Packages/AppRoot/Package.swift
mkdir -p ios/Packages/Trouble ios/Packages/AppRoot/Sources/AppRootOnPhone
touch ios/Packages/Trouble/Package.swift
app=ios/Packages/AppRoot/Sources/AppRootOnPhone
refused "no way out to look at" "unlock with no timer"
echo 'let opened = BareWayOut().open(at: now, in: calendar)' >$app/BareLock.swift
echo 'openAll: { LockHere.openAll() } // BareWayOut()' >$app/RealLock.swift
refused "one way out without a timer" "RealLock.swift doesn't use BareWayOut"
cp $app/BareLock.swift $app/RealLock.swift
ios/scripts/check-unfinished.sh --source >/dev/null || { echo "FAIL a finished way out is refused" >&2; exit 1; }
echo "ok: a finished way out passes"
for part in Start RunningApp Diary; do mkdir -p ios/Packages/$part; echo "$part: Foundation Diary" >ios/Packages/$part/Walls; done
refused "the diary in another part" "Diary is for the developers' page, through RunningApp alone, and it is in ios/Packages/Start/Walls"
rm ios/Packages/Start/Walls
# What isn't finished is refused by what it is, so moving or renaming `Next` opens nothing.
touch ios/Packages/RunningApp/Package.swift
echo '.package(path: "../RunningApp")' >ios/Packages/AppRoot/Package.swift
refused "the diary in the running app, with no Next" "Diary isn't finished, and RunningApp loads it"
mkdir -p ios/Packages/PhoneTest; touch ios/Packages/PhoneTest/Package.swift
echo '.package(path: "../PhoneTest")' >ios/Packages/AppRoot/Package.swift
refused "the phone test with no Next" "PhoneTest isn't finished, and the app loads it"
echo '// nothing' >ios/Packages/AppRoot/Package.swift
ios/scripts/check-unfinished.sh --source >/dev/null || { echo "FAIL a diary that nobody loads is refused" >&2; exit 1; }
echo '// nothing' >ios/Packages/AppRoot/Package.swift
mkdir -p ios/Monitor ios/ShieldAction
for left in ios/Monitor/PhoneTestWake.swift ios/ShieldAction/PhoneTestLeft.swift; do
  echo 'enum PhoneTestLeft {}' >"$left"
  refused "the phone test left in ${left%/*}" "PhoneTest isn't finished"
  rm "$left"
done
echo '// gone' >ios/Toll.xcodeproj/project.pbxproj
refused "can't tell what's loaded" "can't tell"
