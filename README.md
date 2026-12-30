# Tests of `Lock`, filter `DeletedBesideBreakerTests MindedNightBreakerTests`

Failed. Tests failed.

Commit `2df1de8` · Xcode 27.2 · on macOS · 45 s · job 20261230T015502Z-ef89236b

```
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 0 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 1 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 2 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 0 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 3 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 1 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 4 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 2 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) recorded an issue with 1 argument part → 5 at DeletedBesideBreakerTests.swift:93:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test endedAtEachCall(_:) with 6 test cases failed after 8.836 seconds with 6 issues.
↳ /// The deletion ends after `ends` calls. One look makes one more call when it wakes and is ended there, the
↳ /// other goes on to its end.
NIGHT clock on: 28 looks more, 1339 calls more, last at 841 min; 0 wrong
NIGHT clock back: 39 looks more, 1669 calls more, last at 841 min; 0 wrong
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 3 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 4 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) recorded an issue with 1 argument part → 5 at DeletedBesideBreakerTests.swift:162:5: Expectation failed: tried > 0
↳ tried > 0 → false
↳   tried → 0
✘ Test setUpAnewRightAfter(_:) with 6 test cases failed after 9.444 seconds with 6 issues.
↳ /// `third` is the look that the one timer brings, asleep after as many calls. Everything is set up anew then,
↳ /// and only after that do all of them go on.
✘ Suite DeletedBesideBreakerTests failed after 9.444 seconds with 12 issues.
NIGHT clock a day back: 6 looks more, 206 calls more, last at 60 min; 0 wrong
✘ Test run with 3 tests in 2 suites failed after 10.566 seconds with 12 issues.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)

```
