# Tests of `Screens`, filter `SetupPagesTests`

Failed. Tests failed.

Commit `b704e10` · Xcode 27.2 · on macOS · 50 s · job 20261225T231742Z-377f5c8c

```
✘ Test lockNowIsNotOfferedWhileAway() recorded an issue at LockTruthTests.swift:73:5: Expectation failed: Setup.tap(.tap("lock-now"), on: .pastLock, &state, now).isEmpty
↳ Setup.tap(.tap("lock-now"), on: .pastLock, &state, now).isEmpty → false
↳   Setup.tap(.tap("lock-now"), on: .pastLock, &state, now) → [Promises.PageStep.send(Promises.AppCommand.own(Promises.OwnCommand(part: "setup", command: 197 bytes)))]
↳   isEmpty → false
✘ Test lockNowIsNotOfferedWhileAway() failed after 33.558 seconds with 1 issue.
↳ /// Tonight's lock may have begun without them, and then it wouldn't take another.
✘ Suite LockTruthTests failed after 33.562 seconds with 1 issue.
↳ /// What the pages say of a lock that's there already, while none comes tonight.
✘ Test run with 116 tests in 21 suites failed after 42.799 seconds with 1 issue.
Note: Some test targets reported failures:
  - SetupPagesTests (Swift Testing)

```
