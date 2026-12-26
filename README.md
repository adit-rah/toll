# Tests of `SavedFiles`

Failed. It didn't get as far as the end of the tests.

Commit `7c12454` · Xcode 27.2 · on macOS · 18 s · job 20261226T030144Z-676dd59f

```
error: SwiftCompile normal arm64 failed with a nonzero exit code. Command line:     cd ios/Packages
    
ios/Packages/SavedFiles/Sources/SavedFiles/SavedList.swift:173:11: error: cannot find 'waitingPlan' in scope
171 |     plan, zones, messages, evening, nights, setup, health, night, sunday, leaving, keptTimes,
172 |     zoneSaid, alarm, roughDay, trials, day, friendsList, settings, startNote, erasing, eraseReady,
173 |     told, waitingPlan, waitingMessages, upkeep, opening, whichPhone, widgetDay, widgetDrawing,
    |           `- error: cannot find 'waitingPlan' in scope
174 |     friendsWidget, friendsDrawing,
175 |     Saved(

ios/Packages/SavedFiles/Sources/SavedFiles/SavedList.swift:173:24: error: cannot find 'waitingMessages' in scope
171 |     plan, zones, messages, evening, nights, setup, health, night, sunday, leaving, keptTimes,
172 |     zoneSaid, alarm, roughDay, trials, day, friendsList, settings, startNote, erasing, eraseReady,
173 |     told, waitingPlan, waitingMessages, upkeep, opening, whichPhone, widgetDay, widgetDrawing,
    |                        `- error: cannot find 'waitingMessages' in scope
174 |     friendsWidget, friendsDrawing,
175 |     Saved(

ios/Packages/SavedFiles/Sources/SavedFiles/SavedList.swift:9:28: error: cannot infer key path type from context; consider explicitly specifying a root type
  7 | extension Saved {
  8 |   public static let all =
  9 |     ours + ours.compactMap(\.waiting) + lock + friends + windows + phoneTest + earlier
    |                            `- error: cannot infer key path type from context; consider explicitly specifying a root type
 10 | 
 11 |   static let ours = app + found
error: Build failed
error: fatalError

```
