# Tests of `Start`

Failed. It didn't get as far as the end of the tests.

Commit `4c9c5e9` · Xcode 27.2 · on macOS · 23 s · job 20261226T033447Z-f6d843a6

```
error: SwiftCompile normal arm64 ios/Packages/Start/Tests/StartTests/Life/HealthTests.swift failed with a nonzero exit code. Command line:     cd ios/Packages
    builtin-SwiftPerFileCompile HealthTests.swift
ios/Packages/Start/Tests/StartTests/Life/HealthTests.swift:10:16: error: cannot find 'LifeDice' in scope
 8 |   @Test func aYesStillHoldsWhenThePlanCannotBeRead() async throws {
 9 |     let someone = Someone()
10 |     var dice = LifeDice(state: 1)
   |                `- error: cannot find 'LifeDice' in scope
11 |     await someone.launch()
12 |     await someone.setUp(&dice)

ios/Packages/Start/Tests/StartTests/Life/HealthTests.swift:12:19: error: value of type 'Someone' has no member 'setUp'
10 |     var dice = LifeDice(state: 1)
11 |     await someone.launch()
12 |     await someone.setUp(&dice)
   |                   `- error: value of type 'Someone' has no member 'setUp'
13 |     someone.open(PageID("health-check"))
14 |     await someone.act(.choose("conditions", "epilepsy"))

ios/Packages/Start/Tests/StartTests/Life/HealthTests.swift:28:16: error: cannot find 'LifeDice' in scope
26 |   @Test func justTheLockStillHoldsOnANewIPhone() async {
27 |     let old = Someone()
28 |     var dice = LifeDice(state: 1)
   |                `- error: cannot find 'LifeDice' in scope
29 |     await old.launch()
30 |     for id in ["begin", "type", "use", "lock-only", "just-lock"] { await old.tap(id) }

ios/Packages/Start/Tests/StartTests/Life/HealthTests.swift:31:15: error: value of type 'Someone' has no member 'setUp'
29 |     await old.launch()
30 |     for id in ["begin", "type", "use", "lock-only", "just-lock"] { await old.tap(id) }
31 |     await old.setUp(&dice, from: true)
   |               `- error: value of type 'Someone' has no member 'setUp'
32 |     let new = Someone(on: old.iPhone.restored())
33 |     await new.launch()
error: Build failed
error: fatalError

```
