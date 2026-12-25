# PhoneTest

A build to throw away. One page for each thing only a real iPhone can answer. Each page says what to
do, and the phone writes down what happened. "Share results" gives a text file that holds the phone's
model, its iOS version, times, counts, the battery level and the answers tapped: no names, no places,
no apps. It shows whether Health has data, and nothing that's in it.

    swift run --package-path ios/Packages/PhoneTest phone-test-answers phone-test.txt

The first row of the app's list opens its setup page, with the other tests behind it. A render opens
one page as `new-phone-test-<question>`. It's in founders' builds and never in a store build:
`ios/scripts/check-unfinished.sh` refuses one while anything of it is left.

## The lock

It has no lock of its own, and nothing in an extension that could shield an app. The questions about
locking ask the app's lock, with the commands its screens send, and read the nights it records. One
of them shows what the lock holds, to check that a lock from before an update came over; the results
file gets its counts, not its times. The
setup page sets one timer to see whether the monitor wakes (`ios/Monitor/PhoneTestWake.swift`), and
it shields nothing. Widget taps are counted from the notification `widget.tapped`, posted after each
button with `asked`, `answer`, `locked`, `closed`, `uptime` and `ms`.

Each time the app comes to the front, and at every one of the lock's wakes, the clock, a count that
ignores the clock, the system version, the time zone and what iPhone lists are written down. The rows
that say "read by itself" are judged from those.

## Also in the app for these pages

`NSAlarmKitUsageDescription` and the URL scheme `phonetest` in `ios/Config/App-Info.plist`, and two
push callbacks in `TollAppDelegate`. They go when the phone test goes.

## Not here

Recording an alarm's Stop may need the app to declare an `AppIntentsPackage`; until then, tap "rang
on time". Also not here: universal links, a note pushed from a server, and how the real widgets draw.
