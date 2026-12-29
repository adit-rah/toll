# Tests of `Lock`, filter `OutAsleepBreakerTests OutSoonBreakerTests OutLateBreakerTests OutMarkBreakerTests OutEndedTests`

Failed. Tests failed.

Commit `f5b0bff` · Xcode 27.2 · on macOS · 223 s · job 20261229T215211Z-ae6889f8

```
✘ Test asleepAtEachCall(_:refuses:) recorded an issue with 2 arguments sleeps → 600.0, refuses → false at OutAsleepBreakerTests.swift:181:5: Expectation failed: all.isEmpty
↳ 1: unlock(Promises.UnlockKind.urgent), 10 min, ended after 1: open, 0 looks at [37]
↳ all.isEmpty → false
↳   all → ["unlock(Promises.UnlockKind.urgent), 10 min, ended after 1: open, 0 looks at [37]"]
↳   isEmpty → false
✘ Test asleepAtEachCall(_:refuses:) recorded an issue with 2 arguments sleeps → 600.0, refuses → true at OutAsleepBreakerTests.swift:181:5: Expectation failed: all.isEmpty
↳ 1: unlock(Promises.UnlockKind.urgent) refused, 10 min, ended after 1: open, 0 looks at [46, 141, 235, 329]
↳ all.isEmpty → false
↳   all → ["unlock(Promises.UnlockKind.urgent) refused, 10 min, ended after 1: open, 0 looks at [46, 141, 235, 329]"]
↳   isEmpty → false
✘ Test asleepAtEachCall(_:refuses:) recorded an issue with 2 arguments sleeps → 3600.0, refuses → false at OutAsleepBreakerTests.swift:181:5: Expectation failed: all.isEmpty
↳ 1: unlock(Promises.UnlockKind.urgent), 60 min, ended after 1: open, 0 looks at [37]
↳ all.isEmpty → false
↳   all → ["unlock(Promises.UnlockKind.urgent), 60 min, ended after 1: open, 0 looks at [37]"]
↳   isEmpty → false
✘ Test asleepAtEachCall(_:refuses:) recorded an issue with 2 arguments sleeps → 3600.0, refuses → true at OutAsleepBreakerTests.swift:181:5: Expectation failed: all.isEmpty
↳ 1: unlock(Promises.UnlockKind.urgent) refused, 60 min, ended after 1: open, 0 looks at [46, 141, 235, 329]
↳ all.isEmpty → false
↳   all → ["unlock(Promises.UnlockKind.urgent) refused, 60 min, ended after 1: open, 0 looks at [46, 141, 235, 329]"]
↳   isEmpty → false
✘ Test asleepAtEachCall(_:refuses:) with 6 test cases failed after 171.934 seconds with 4 issues.
✘ Suite OutAsleepBreakerTests failed after 171.934 seconds with 4 issues.
↳ /// iPhone puts the app to sleep right before any one of the calls of its own way out: all of its threads stop
↳ /// there. It wakes 10 minutes, an hour or 8 hours later and goes on, or is ended a few calls after that. Until then only
↳ /// iPhone's timers wake the lock.
✘ Test run with 12 tests in 5 suites failed after 171.934 seconds with 4 issues.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)

```
