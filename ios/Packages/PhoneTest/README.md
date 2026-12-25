# PhoneTest

A build to throw away. One page for each thing only a real iPhone can answer. Each page says what to
do, and the phone writes down what happened. "Share results" gives a text file that holds the phone's
model, its iOS version, times, counts, the battery level and the answers tapped: no names, no places,
no apps, nothing from Health.

    swift run --package-path ios/Packages/PhoneTest phone-test-answers phone-test.txt

The first row of the app's list opens its setup page, with the other tests behind it. A render opens
one page as `new-phone-test-<question>`. It's in founders' builds and never in a store build:
`ios/scripts/check-unfinished.sh` refuses one while anything of it is left.

## The locks

Every lock a page makes ends by itself within 15 minutes, and "End all test locks" ends them at
once (`TestLock` says how, and where it can't be sure). It's a store of its own, `phonetest`. The monitor extension ends it
(`ios/Monitor/PhoneTestWake.swift`), and the shield action extension records taps
(`ios/ShieldAction/PhoneTestTap.swift`). Those two files and `TestLock` share names and formats.

## Also in the app for these pages

`NSAlarmKitUsageDescription` and the URL scheme `phonetest` in `ios/Config/App-Info.plist`, two push
callbacks in `TollAppDelegate`, and `OtherTimers` in the lock, which keeps its tidying off these
timers. They go when the phone test goes.

## Not here

The widget's two pages need a widget extension whose bundle holds `PhoneTestWidget()`, and say so
until there is one. Recording an alarm's Stop may need the app to declare an `AppIntentsPackage`
that includes `PhoneTestIntents`; until then, tap "rang on time". Also not here: universal links, a
note pushed from a server, and how the real widgets draw.
