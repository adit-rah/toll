# Compile

The build failed. Commit `eee3263` · Xcode 27.2 · iOS simulator, Debug · job 20261225T204656Z-25730d2b

1 errors:

```
ios/Packages/SleepRecord/Sources/SleepRecordDevice/ZoneFile.swift:16:7: error: switch must be exhaustive
14 |         let store = SavedStore<ZoneLog>(.zones, in: folders.kept)
15 |       else { return nil }
16 |       switch store.read() {
   |       |- error: switch must be exhaustive
   |       `- note: add missing case: '.part(_, lost: let lost)'
17 |       case .shut, .newer: return nil
18 |       case .value(var log):
```
