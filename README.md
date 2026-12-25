# Renders

The build failed. Commit `41469f8` · Xcode 27.2 · iOS simulator, Debug · job 20261225T212512Z-ec142fa9

4 errors:

```
ios/Packages/TollFeatures/Sources/TollFeatures/App/BareLock.swift:69:16: error: type 'AllPages' has no member 'bare'
67 |     let evening = Date(timeIntervalSince1970: 1_798_068_000)
68 |     return BareApp(
69 |       AllPages.bare, at: AllPages.barePage,
   |                `- error: type 'AllPages' has no member 'bare'
70 |       door: DrawnLock(isLocked: asked[flag + 1] == "new-bare"), phone: PlainPhone(),
71 |       snag: .didntOpen(

ios/Packages/TollFeatures/Sources/TollFeatures/App/BareLock.swift:69:35: error: type 'AllPages' has no member 'barePage'
67 |     let evening = Date(timeIntervalSince1970: 1_798_068_000)
68 |     return BareApp(
69 |       AllPages.bare, at: AllPages.barePage,
   |                                   `- error: type 'AllPages' has no member 'barePage'
70 |       door: DrawnLock(isLocked: asked[flag + 1] == "new-bare"), phone: PlainPhone(),
71 |       snag: .didntOpen(

ios/Packages/TollFeatures/Sources/TollFeatures/App/BareLock.swift:57:16: error: type 'AllPages' has no member 'bare'
55 |   private static func over(_ snag: Snag, _ again: @escaping () -> Void) -> BareApp {
56 |     BareApp(
57 |       AllPages.bare, at: AllPages.barePage, door: BareLock(), phone: PlainPhone(), snag: snag,
   |                `- error: type 'AllPages' has no member 'bare'
58 |       clock: { Date() }, calendar: .autoupdatingCurrent, again: again)
59 |   }

ios/Packages/TollFeatures/Sources/TollFeatures/App/BareLock.swift:57:35: error: type 'AllPages' has no member 'barePage'
55 |   private static func over(_ snag: Snag, _ again: @escaping () -> Void) -> BareApp {
56 |     BareApp(
57 |       AllPages.bare, at: AllPages.barePage, door: BareLock(), phone: PlainPhone(), snag: snag,
   |                                   `- error: type 'AllPages' has no member 'barePage'
58 |       clock: { Date() }, calendar: .autoupdatingCurrent, again: again)
59 |   }
```
