# Tests of `Lock`, filter `theyAnswerTheSame`

Failed. Tests failed.

Commit `f60356e` · Xcode 27.2 · on macOS · 33 s · job 20261226T003703Z-e71ad3ae

```
✘ Test theyAnswerTheSame(seed:) recorded an issue with 1 argument seed → 8 at SameAsTheStandInTests.swift:81:21: Issue recorded
↳ 2310-0700
    lock:     open 2026-12-10T16:57:00Z..2026-12-10T23:07:00Z planned - 3 
    stand-in: open 2026-12-10T16:57:00Z..2026-12-10T23:07:00Z planned - 3 tooEarly
  2026-12-10T14:27:00Z lockLater(2026-12-11 04:40:00 +0000)
    lock:     open 2026-12-11T04:40:00Z..2026-12-11T12:00:00Z later - 3 
    stand-in: open 2026-12-11T04:40:00Z..2026-12-11T12:00:00Z later - 3 
  2026-12-10T15:04:00Z pause(Promises.PauseReason.chosen, until: nil)
    lock:     paused(Promises.PauseReason.chosen, until: nil) - - - 3 
    stand-in: paused(Promises.PauseReason.chosen, until: nil) - - - 3 
  2026-12-10T15:17:00Z tonight(Promises.Span(lock: 2026-12-10 16:57:00 +0000, unloc
    lock:     open 2026-12-10T16:57:00Z..2026-12-10T23:07:00Z planned - 3 
    stand-in: open 2026-12-10T16:57:00Z..2026-12-10T23:07:00Z planned - 3 
  2026-12-10T15:18:00Z turnIn(2026-12-10 15:27:00 +0000, with: 4A2FBC91-B5E6-4D78-9
    lock:     open 2026-12-10T15:27:00Z..2026-12-10T23:07:00Z turnIn(with: 4A2FBC91-B5E6-4D78-9174-6A36EFD30E53) - 3 
    stand-in: open 2026-12-10T16:57:00Z..2026-12-10T23:07:00Z planned - 3 
✘ Test theyAnswerTheSame(seed:) recorded an issue with 1 argument seed → 12 at SameAsTheStandInTests.swift:81:21: Issue recorded
↳ 2310-0700
    lock:     open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 tooMuchLater
    stand-in: open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 tooEarly
  2026-12-14T10:36:00Z turnIn(2026-12-14 11:56:00 +0000, with: 21343805-298E-44BF-9
    lock:     paused(Promises.PauseReason.chosen, until: nil) - - - 2 
    stand-in: paused(Promises.PauseReason.chosen, until: nil) - - - 2 
  2026-12-14T13:17:00Z tonight(Promises.Span(lock: 2026-12-14 14:07:00 +0000, unloc
    lock:     open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
    stand-in: open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
  2026-12-14T13:27:00Z unlock(Promises.UnlockKind.urgent)
    lock:     open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
    stand-in: open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
  2026-12-14T13:29:00Z lockLater(2026-12-14 14:57:00 +0000)
    lock:     open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
    stand-in: open 2026-12-14T14:07:00Z..2026-12-14T21:07:00Z planned - 2 
✘ Test theyAnswerTheSame(seed:) with 20 test cases failed after 1.939 seconds with 2 issues.
↳ /// `SAME=300` for more.
✘ Suite SameAsTheStandInTests failed after 1.939 seconds with 2 issues.
✘ Test run with 1 test in 1 suite failed after 1.939 seconds with 2 issues.
Note: Some test targets reported failures:
  - LockRulesTests (Swift Testing)

```
