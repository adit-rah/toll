# Tests of `Lock`, filter `LateTurnTests NeverAnsweredTests StaleMemoryBreakerTests ChangedTests`

Failed. It took over 7 minutes, so it was stopped. Still running: `theAppGoesOn(held:)`, `nothingOldLocksOrOpens(index:way:)`, `stoppedAsAppsOpen()`, `aChangeThatWentWellIsNoNews()`.

Commit `1e6c071` · Xcode 27.2 · on macOS · 421 s · job 20261229T180730Z-63128633

```
Building for production...
[Computing dependencies]
[Pre-planning 1 / 416]
[Planning deferred tasks]
[1 / 4]
[2 / 7] Promises
[3 / 8] Promises
[6 / 10] LockRules
ios/Packages/Lock/Sources/LockRules/WayOutMark.swift:74:32: warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 72 |     // Only the night it was said in, and only when it could end that one.
 73 |     let ups = there.filter { Self.endOfWayOut($0) != nil && Self.isUp($0) }
 74 |     for told in ups.compactMap { Self.endOfWayOut($0) }.sorted() {
    |                                `- warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 75 |       let at = min(told + ahead, now)
 76 |       if let on = night, on.since <= at + 1, at < on.span.unlock { _ = getUp(at: at) }

ios/Packages/Lock/Sources/LockRules/WayOutMark.swift:80:55: warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 78 |     let there = there.subtracting(ups)
 79 |     let forHelp = there.filter(Self.isForHelp)
 80 |     for told in there.subtracting(forHelp).compactMap { Self.endOfWayOut($0) }.sorted()
    |                                                       `- warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 81 |     where !wayOuts.contains(told) {
 82 |       // Nothing says whether the tap came before the clock was set. Open for longer is the lesser wrong.

ios/Packages/Lock/Sources/LockRules/WayOutMark.swift:88:41: warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 86 |     wayOuts = wayOuts.filter { now < $0 + LockNumbers.longest }.suffix(LockNumbers.timers)
 87 |     // Nothing is written down about these, not even that one was taken.
 88 |     guard let told = forHelp.compactMap { Self.endOfWayOut($0) }.max(), now < told else { return }
    |                                         `- warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
 89 |     unlockForHelp(id, until: min(told, now + LockNumbers.help), at: now, in: calendar)
 90 |   }
[7 / 11] LockRules
[12 / 15] LockDevice
[13 / 16] LockDevice
[23 / 33] StandIns
[32 / 42] LockRulesTests-product
[34 / 43] LockRulesTests-product
[39 / 43] LockRulesTests-product
[41 / 43] LockRulesTests-product
Build complete! (54.48 secs.)
◇ Test run started.
↳ Testing Library Version: 2403
↳ Target Platform: arm64e-apple-macos14.0
◇ Suite NeverAnsweredTests started.
◇ Suite LateTurnTests started.
◇ Suite ChangedTests started.
◇ Suite StaleMemoryBreakerTests started.
◇ Test theAppGoesOn(held:) started.
◇ Test refusedAfterTheAnswer() started.
◇ Test openedByTheMonitorOnAFullDisk() started.
◇ Test nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 1 argument held → .page to theAppGoesOn(held:) started.
◇ Test case passing 2 arguments index → 0, way → 0 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 0, way → 1 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 0, way → 2 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 1, way → 0 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 1, way → 1 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 1 argument held → .rest to theAppGoesOn(held:) started.
◇ Test case passing 2 arguments index → 1, way → 2 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 2, way → 0 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 2, way → 1 to nothingOldLocksOrOpens(index:way:) started.
◇ Test case passing 2 arguments index → 2, way → 2 to nothingOldLocksOrOpens(index:way:) started.
✔ Test openedByTheMonitorOnAFullDisk() passed after 1.394 seconds.
◇ Test stoppedAsAppsOpen() started.
✔ Test refusedAfterTheAnswer() passed after 1.735 seconds.
◇ Test aChangeThatWentWellIsNoNews() started.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)
```
