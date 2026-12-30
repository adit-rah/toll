# Tests of `Start`, filter `FirstOpening OpeningBreaker LateLockBreaker OrderTests StarterTests LockPatience SlowLock FirstPage HeardTests BreakerTests DoorTests Deletion Deleting`

Failed. Tests failed.

Commit `9b7375f` · Xcode 27.2 · on macOS · 326 s · job 20261230T075010Z-a591c4f5

```
✘ Test aFileThatNeverAnswersHoldsNothingUp() recorded an issue at FilesAheadBreakerTests.swift:135:7: Expectation failed: took < .seconds(3.5)
↳ phone-said.json
↳ took < .seconds(3.5) → false
↳   took → 3.791339125 seconds
↳     _low → 3791339125000000000
↳     _high → 0
↳   .seconds(3.5) → 3.5 seconds
↳     _low → 3500000000000000000
↳     _high → 0
✘ Test aFileThatNeverAnswersHoldsNothingUp() failed after 14.388 seconds with 1 issue.
↳ /// The disk doesn't answer for one of them. Nobody waits for one that no page needs.
✘ Suite FilesAheadBreakerTests failed after 71.592 seconds with 1 issue.
↳ /// Every file is read once before the first page. One of them is no good.
✘ Test run with 200 tests in 49 suites failed after 306.246 seconds with 1 issue.
```
