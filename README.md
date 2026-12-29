# Tests of `Lock`, filter `ThreeAtOnceBreakerTests`

Failed. Tests failed.

Commit `f0a82d8` · Xcode 27.2 · on macOS · 331 s · job 20261229T210213Z-21300506

```
✘ Test lives(sleeps:ends:) recorded an issue with 2 arguments sleeps → true, ends → true at ThreeAtOnceBreakerTests.swift:146:5: Expectation failed: wrong.isEmpty
↳ 1: 3006: 1320 s later says overdue(since: 2026-12-08 12:37:00 +0000) and it's shut, and until 8100 s: relocking, 0: app , 0 goes on 13, 1: tap skipDaytimeToday(A1981046-B80B-4337-ACC3-13BBAEEBAE00), 1 goes on 41, 2: tap unlock(Promises.UnlockKind.fiveMinutes), 2 goes on 38, 27000 s, 0 goes on 3, 0 goes on 5, 0 ends
↳ wrong.isEmpty → false
↳   wrong → ["3006: 1320 s later says overdue(since: 2026-12-08 12:37:00 +0000) and it\'s shut, and until 8100 s: relocking, 0: app , 0 goes on 13, 1: tap skipDaytimeToday(A1981046-B80B-4337-ACC3-13BBAEEBAE00), 1 goes on 41, 2: tap unlock(Promises.UnlockKind.fiveMinutes), 2 goes on 38, 27000 s, 0 goes on 3, 0 goes on 5, 0 ends"]
↳   isEmpty → false
✘ Test lives(sleeps:ends:) recorded an issue with 2 arguments sleeps → false, ends → false at ThreeAtOnceBreakerTests.swift:146:5: Expectation failed: wrong.isEmpty
↳ 1: 595: at once open with nothing to lock again, with ["check.0701-1201", "day.1600-1700", "daycheck.1701-2201", "midday", "night.2310-0700", "retry.7.23.50.0-8.1.50.0.-300"], and until 240 s: relocking, 0: app skipTonight, 0 goes on 26, 1: tap unlockForHelp, 1 goes on 26, 2: tap keepLocked, 2 goes on 8, 2 goes on 2, 1 goes on 2, 0 goes on 5, 1 goes on 2, 0 goes on 1, 1 goes on 9, 0 goes on 3, 1
↳ wrong.isEmpty → false
↳   wrong → ["595: at once open with nothing to lock again, with [\"check.0701-1201\", \"day.1600-1700\", \"daycheck.1701-2201\", \"midday\", \"night.2310-0700\", \"retry.7.23.50.0-8.1.50.0.-300\"], and until 240 s: relocking, 0: app skipTonight, 0 goes on 26, 1: tap unlockForHelp, 1 goes on 26, 2: tap keepLocked, 2 goes on 8, 2 goes on 2, 1 goes on 2, 0 goes on 5, 1 goes on 2, 0 goes on 1, 1 goes
↳   isEmpty → false
✘ Test lives(sleeps:ends:) with 4 test cases failed after 284.060 seconds with 2 issues.
✘ Suite ThreeAtOnceBreakerTests failed after 284.060 seconds with 2 issues.
✘ Test run with 1 test in 1 suite failed after 284.061 seconds with 2 issues.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)

```
