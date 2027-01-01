# Tests of `Stage`, filter `UnseenDrawnTests InEveryStepDrawnTests`

Failed. It didn't get as far as the end of the tests.

Commit `d7c54cd` · Xcode 27.2 · on macOS · 3 s · job 20270101T041845Z-15ecb3bc

```
error: SwiftCompile normal arm64 ios/Packages/Stage/Tests/StageTests/InEveryStepDrawnTests.swift failed with a nonzero exit code. Command line:     cd ios/Packages
    builtin-SwiftPerFileCompile InEveryStepDrawnTests.swift
ios/Packages/Stage/Tests/StageTests/InEveryStepDrawnTests.swift:20:28: error: cannot find type 'PageID' in scope
 18 | 
 19 |       /// The page it ends on, when it isn't the one that was on its way.
 20 |       @MainActor var ends: PageID? {
    |                            `- error: cannot find type 'PageID' in scope
 21 |         switch self {
 22 |         case .back, .motionAndBack: .tonight

ios/Packages/Stage/Tests/StageTests/InEveryStepDrawnTests.swift:45:50: error: cannot find 'TimeOfDay' in scope
 43 |           try await Task.sleep(for: .milliseconds(40))
 44 |           phone.turns(to: Phone.evening)
 45 |         case .hour: phone.turns(to: .standIn(at: TimeOfDay(8, 0), state: .open))
    |                                                  `- error: cannot find 'TimeOfDay' in scope
 46 |         case .motion: now.lessMotion = false
 47 |         case .motionAndBack:

ios/Packages/Stage/Tests/StageTests/InEveryStepDrawnTests.swift:71:18: error: cannot find 'PageID' in scope
 69 |       await Turns.take()
 70 |       defer { Turns.give() }
 71 |       for to in [PageID.list, .question] {
    |                  `- error: cannot find 'PageID' in scope
 72 |         let phone = Phone(at: .tonight, lessMotion: true)
 73 |         _ = try await phone.still()

ios/Packages/Stage/Tests/StageTests/InEveryStepDrawnTests.swift:71:32: error: reference to member 'question' cannot be resolved without a contextual type
 69 |       await Turns.take()
 70 |       defer { Turns.give() }
 71 |       for to in [PageID.list, .question] {
    |                                `- error: reference to member 'question' cannot be resolved without a contextual type
 72 |         let phone = Phone(at: .tonight, lessMotion: true)
 73 |         _ = try await phone.still()
error: Build failed
error: fatalError

```
