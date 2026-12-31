# Tests of `Stage`, filter `LightTests`

Failed. It didn't get as far as the end of the tests.

Commit `9a77783` · Xcode 27.2 · on macOS · 10 s · job 20261231T193847Z-b546eb3e

```
error: SwiftCompile normal arm64 ios/Packages/Stage/Sources/Stage/StageView.swift failed with a nonzero exit code. Command line:     cd ios/Packages
    builtin-SwiftPerFileCompile StageView.swift
ios/Packages/Stage/Sources/Stage/StageView.swift:219:8: error: 'statusBarHidden' is unavailable in macOS
217 |       .preferredColorScheme(darkWords(top, room) ? .light : .dark)
218 |       // Awake at night the clock at the top would be the brightest thing, and would say the time.
219 |       .statusBarHidden(context.light == .awake)
    |        `- error: 'statusBarHidden' is unavailable in macOS
220 |     }
221 | 

SwiftUI.View.statusBarHidden:7:51: note: 'statusBarHidden' has been explicitly marked unavailable here
5 |   @available(watchOS, unavailable)
6 |   @available(visionOS, introduced: 1.0, deprecated: 100000.0, message: "Has no effect on visionOS")
7 |   @export(implementation) nonisolated public func statusBarHidden(_ hidden: Bool = true) -> some View
  |                                                   `- note: 'statusBarHidden' has been explicitly marked unavailable here
8 |   }
9 | 
error: Build failed
error: fatalError

```
