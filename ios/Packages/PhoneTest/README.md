# PhoneTest

A build to throw away. One page for each thing only a real iPhone can answer. Each page says what to
do, and the phone writes down what happened. "Share results" gives a text file that holds the phone's
model, its iOS version, times, counts, the battery level and the answers tapped: no names, no places,
no apps, nothing from Health.

    swift run --package-path ios/Packages/PhoneTest phone-test-answers phone-test.txt

It opens as `NextRoot` scene `new-phone-test` (`new-phone-test-<question>` opens one page).

## What the app that holds it needs

| For | Needs |
| --- | --- |
| Alarms | `NSAlarmKitUsageDescription` |
| Health, daylight | the HealthKit capability and `NSHealthShareUsageDescription` |
| Places | both location usage strings |
| The link | the URL scheme `phonetest` |
| Alarms and places with the app closed | `PhoneTestLaunch.resume()` in the app's `init` |
| Alarm and widget buttons | the app declares an `AppIntentsPackage` that includes `PhoneTestIntents` |
| Anything that locks | the Family Controls capability (development is enough from Xcode) |
| Extensions writing results | an App Group on every target, named in `PhoneTestAppGroup` in each Info.plist |
| Unlock for 5 minutes, update, memory | a monitor extension: `final class Monitor: PhoneTestMonitor {}` |
| Which app, widget redraw | a shield action extension: `final class ShieldAction: PhoneTestShieldAction {}` |
| The widget | a widget extension whose bundle holds `PhoneTestWidget()` |

The extensions load `PhoneTestSharedDevice` (and the widget `PhoneTestWidgetDevice`), never the pages.
A page whose part is missing says so.

Not here: universal links (they need a web address), a note pushed from a server, and how the real
widgets draw.
