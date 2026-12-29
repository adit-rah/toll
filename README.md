# Tests of `Lock`, filter `LockAgainTests`

Failed. Tests failed.

Commit `aad622f` · Xcode 27.2 · on macOS · 46 s · job 20261229T005758Z-fb887646

```
↳         some → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳           lock → 2026-12-08 04:10:00 +0000
↳             timeIntervalSinceReferenceDate → 818395800.0
↳           unlock → 2026-12-08 12:00:00 +0000
↳             timeIntervalSinceReferenceDate → 818424000.0
✘ Test withNoneAtAllTheyStayOpenAndItSaysSo(wake:) recorded an issue with 1 argument wake → .tap at LockAgainTests.swift:117:5: Expectation failed: lived.status.outlook == .unlocked(locksAgain: nil, lived.status.span)
↳ lived.status.outlook == .unlocked(locksAgain: nil, lived.status.span) → false
↳   lived.status.outlook → .due(Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳     due → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳       some → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳         lock → 2026-12-08 04:10:00 +0000
↳           timeIntervalSinceReferenceDate → 818395800.0
↳         unlock → 2026-12-08 12:00:00 +0000
↳           timeIntervalSinceReferenceDate → 818424000.0
↳   .unlocked(locksAgain: nil, lived.status.span) → .unlocked(locksAgain: nil, Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳     unlocked → (locksAgain: nil, Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳       locksAgain → nil
↳       .1 → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳         some → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳           lock → 2026-12-08 04:10:00 +0000
↳             timeIntervalSinceReferenceDate → 818395800.0
↳           unlock → 2026-12-08 12:00:00 +0000
↳             timeIntervalSinceReferenceDate → 818424000.0
✘ Test withNoneAtAllTheyStayOpenAndItSaysSo(wake:) recorded an issue with 1 argument wake → .timer("midday", isStart: true) at LockAgainTests.swift:115:5: Expectation failed: !lived.isShut && answer.isGood(lived) && answer.status.hasNoTimerToLock
↳ !lived.isShut && answer.isGood(lived) && answer.status.hasNoTimerToLock → false
↳   !lived.isShut && answer.isGood(lived) → false
↳   answer.status.hasNoTimerToLock → <not evaluated>
✘ Test thePhoneLiesUnusedAfter(takes:) with 3 test cases failed after 0.020 seconds with 3 issues.
↳ /// The phone is put down before the 5 minutes are over, and picked up hours after.
✘ Test whenThereIsNoRoomTheMiddayLookGoes() failed after 0.020 seconds with 2 issues.
↳ /// It takes as many as it has room for, and this one is worth more than the midday look.
✘ Test withNoneAtAllTheyStayOpenAndItSaysSo(wake:) recorded an issue with 1 argument wake → .timer("midday", isStart: true) at LockAgainTests.swift:117:5: Expectation failed: lived.status.outlook == .unlocked(locksAgain: nil, lived.status.span)
↳ lived.status.outlook == .unlocked(locksAgain: nil, lived.status.span) → false
↳   lived.status.outlook → .due(Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳     due → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳       some → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳         lock → 2026-12-08 04:10:00 +0000
↳           timeIntervalSinceReferenceDate → 818395800.0
↳         unlock → 2026-12-08 12:00:00 +0000
↳           timeIntervalSinceReferenceDate → 818424000.0
↳   .unlocked(locksAgain: nil, lived.status.span) → .unlocked(locksAgain: nil, Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳     unlocked → (locksAgain: nil, Optional(Promises.Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)))
↳       locksAgain → nil
↳       .1 → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳         some → Span(lock: 2026-12-08 04:10:00 +0000, unlock: 2026-12-08 12:00:00 +0000)
↳           lock → 2026-12-08 04:10:00 +0000
↳             timeIntervalSinceReferenceDate → 818395800.0
↳           unlock → 2026-12-08 12:00:00 +0000
↳             timeIntervalSinceReferenceDate → 818424000.0
✘ Test theOneBeforeIsLeftRunning() recorded an issue at LockAgainTests.swift:101:5: Expectation failed: !lived.isShut && !lived.status.hasNoTimerToLock
↳ !lived.isShut && !lived.status.hasNoTimerToLock → false
↳   !lived.isShut → true
↳   !lived.status.hasNoTimerToLock → false
✘ Test theOneBeforeIsLeftRunning() recorded an issue at LockAgainTests.swift:103:5: Expectation failed: lived.isShut && lived.broken() == nil
↳ lived.isShut && lived.broken() == nil → false
↳   lived.isShut → false
↳   lived.broken() == nil → <not evaluated>
✘ Test theOneBeforeIsLeftRunning() failed after 0.022 seconds with 2 issues.
↳ /// With 2 minutes left it's urgent again, and now iPhone takes nothing. The timer of the one before
↳ /// stays, and its call is what gets this one a timer.
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:129:5: Expectation failed: opened.locksAgain == tap + 300 && !lived.isShut
↳ opened.locksAgain == tap + 300 && !lived.isShut → false
↳   opened.locksAgain == tap + 300 → false
↳   !lived.isShut → <not evaluated>
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .itsEnd at LockAgainTests.swift:134:5: Expectation failed: lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 1
↳ lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 1 → false
↳   lived.isShut && lived.broken() == nil → false
↳   lived.book.note?.urgent == 1 → <not evaluated>
✘ Test withNoneAtAllTheyStayOpenAndItSaysSo(wake:) with 4 test cases failed after 0.023 seconds with 8 issues.
↳ /// Truly none. The widget goes on saying that they're open, also after the 5 minutes, until the lock is
↳ /// looked at. Then they lock, whatever it was that looked.
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:127:55: Issue recorded
↳ it waited
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:129:5: Expectation failed: opened.locksAgain == tap + 300 && !lived.isShut
↳ opened.locksAgain == tap + 300 && !lived.isShut → false
↳   opened.locksAgain == tap + 300 → false
↳   !lived.isShut → <not evaluated>
✘ Test theBareWayOutAsksForThemToo(takes:) recorded an issue with 1 argument takes → .hoursOnly at LockAgainTests.swift:134:5: Expectation failed: lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 1
↳ lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 1 → false
↳   lived.isShut && lived.broken() == nil → false
↳   lived.book.note?.urgent == 1 → <not evaluated>
✘ Test theBareWayOutAsksForThemToo(takes:) with 3 test cases failed after 0.023 seconds with 16 issues.
✘ Test aShapeItTakesLocksAgain(takes:kind:) recorded an issue with 2 arguments takes → .longer, kind → .fiveMinutes at LockAgainTests.swift:53:5: Expectation failed: !lived.isShut
↳ !lived.isShut → true
↳   lived.isShut → false
↳     lived → LockRulesTests.Lived
↳       phone → LockRulesTests.FakePhone
↳         calendar → gregorian (gregorian) locale:  time zone: America/Toronto firstWeekday: 1 minDaysInFirstWeek: 1
↳           identifier → gregorian
↳           calendar → gregorian
↳             kSecondsInWeek → 604800
↳             kSecondsInDay → 86400
↳             kSecondsInHour → 3600
↳             kSecondsInMinute → 60
↳             kDefaultJulianCutoverDay → 2299161
↳             julianCutoverDay → 2299161
↳             gregorianStartYear → 1582
↳             gregorianStartDate → 1582-10-15 00:00:00 +0000
↳               timeIntervalSinceReferenceDate → -13197600000.0
↳             inf_ti → 4398046511104.0
↳             identifier → gregorian
↳             locale → nil
↳             timeZone → America/Toronto
↳               identifier → "America/Toronto"
↳               tz → America/Toronto
↳                 _timeZone → ()
↳                 _timeZoneICUResource → Foundation._TimeZoneICUResource
↳                   some → Foundation._TimeZoneICUResource
↳                     identifier → "America/Toronto"
↳                     allTransitionTimes → [-2366736148, -1632070800, -1615140000, -1601753400, -1583697600, -1567357200, -1554667200, -1534698000, -1524074400, -1503248400, -1492365600, -1471798800, -1460916000, -1440954000, -1428861600, -1409504400, -1397412000, -1378054800, -1365962400, -1346605200, -1333908000, -1315155600, -1301853600, -1283706000, -1270404000, -1252256400, -1238954400, -1220
↳                     zoneOffsets → _TimeZoneOffsets(fixedOffsetRules: [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)], transitionRuleMap: Optional([1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1
↳                       fixedOffsetRules → [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)]
✘ Test aShapeItTakesLocksAgain(takes:kind:) recorded an issue with 2 arguments takes → .hoursOnly, kind → .fiveMinutes at LockAgainTests.swift:53:5: Expectation failed: !lived.isShut
↳ !lived.isShut → true
↳   lived.isShut → false
↳     lived → LockRulesTests.Lived
↳       phone → LockRulesTests.FakePhone
↳         calendar → gregorian (gregorian) locale:  time zone: America/Toronto firstWeekday: 1 minDaysInFirstWeek: 1
↳           identifier → gregorian
↳           calendar → gregorian
↳             kSecondsInWeek → 604800
↳             kSecondsInDay → 86400
↳             kSecondsInHour → 3600
↳             kSecondsInMinute → 60
↳             kDefaultJulianCutoverDay → 2299161
↳             julianCutoverDay → 2299161
↳             gregorianStartYear → 1582
↳             gregorianStartDate → 1582-10-15 00:00:00 +0000
↳               timeIntervalSinceReferenceDate → -13197600000.0
↳             inf_ti → 4398046511104.0
↳             identifier → gregorian
↳             locale → nil
↳             timeZone → America/Toronto
↳               identifier → "America/Toronto"
↳               tz → America/Toronto
↳                 _timeZone → ()
↳                 _timeZoneICUResource → Foundation._TimeZoneICUResource
↳                   some → Foundation._TimeZoneICUResource
↳                     identifier → "America/Toronto"
↳                     allTransitionTimes → [-2366736148, -1632070800, -1615140000, -1601753400, -1583697600, -1567357200, -1554667200, -1534698000, -1524074400, -1503248400, -1492365600, -1471798800, -1460916000, -1440954000, -1428861600, -1409504400, -1397412000, -1378054800, -1365962400, -1346605200, -1333908000, -1315155600, -1301853600, -1283706000, -1270404000, -1252256400, -1238954400, -1220
↳                     zoneOffsets → _TimeZoneOffsets(fixedOffsetRules: [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)], transitionRuleMap: Optional([1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1
↳                       fixedOffsetRules → [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)]
✘ Test aShapeItTakesLocksAgain(takes:kind:) recorded an issue with 2 arguments takes → .itsEnd, kind → .fiveMinutes at LockAgainTests.swift:53:5: Expectation failed: !lived.isShut
↳ !lived.isShut → true
↳   lived.isShut → false
↳     lived → LockRulesTests.Lived
↳       phone → LockRulesTests.FakePhone
↳         calendar → gregorian (gregorian) locale:  time zone: America/Toronto firstWeekday: 1 minDaysInFirstWeek: 1
↳           identifier → gregorian
↳           calendar → gregorian
↳             kSecondsInWeek → 604800
↳             kSecondsInDay → 86400
↳             kSecondsInHour → 3600
↳             kSecondsInMinute → 60
↳             kDefaultJulianCutoverDay → 2299161
↳             julianCutoverDay → 2299161
↳             gregorianStartYear → 1582
↳             gregorianStartDate → 1582-10-15 00:00:00 +0000
↳               timeIntervalSinceReferenceDate → -13197600000.0
↳             inf_ti → 4398046511104.0
↳             identifier → gregorian
↳             locale → nil
↳             timeZone → America/Toronto
↳               identifier → "America/Toronto"
↳               tz → America/Toronto
↳                 _timeZone → ()
↳                 _timeZoneICUResource → Foundation._TimeZoneICUResource
↳                   some → Foundation._TimeZoneICUResource
↳                     identifier → "America/Toronto"
↳                     allTransitionTimes → [-2366736148, -1632070800, -1615140000, -1601753400, -1583697600, -1567357200, -1554667200, -1534698000, -1524074400, -1503248400, -1492365600, -1471798800, -1460916000, -1440954000, -1428861600, -1409504400, -1397412000, -1378054800, -1365962400, -1346605200, -1333908000, -1315155600, -1301853600, -1283706000, -1270404000, -1252256400, -1238954400, -1220
↳                     zoneOffsets → _TimeZoneOffsets(fixedOffsetRules: [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)], transitionRuleMap: Optional([1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1
↳                       fixedOffsetRules → [(rawOffset: -19052, dstSavings: 0), (rawOffset: -18000, dstSavings: 0), (rawOffset: -18000, dstSavings: 3600)]
✘ Test aShapeItTakesLocksAgain(takes:kind:) with 6 test cases failed after 0.038 seconds with 21 issues.
✘ Suite LockAgainTests failed after 0.038 seconds with 52 issues.
✘ Test run with 6 tests in 1 suite failed after 0.038 seconds with 52 issues.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)

```
