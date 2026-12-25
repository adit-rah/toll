# Tests of `Proof`, filter `aThousandPeople`

Failed. Tests failed.

Commit `fd555a3` · Xcode 27.2 · on macOS · 187 s · job 20261225T232828Z-aca1d140

```
✘ Test aThousandPeopleForSixtyDaysBreakNoRule() recorded an issue at LivesTests.swift:28:5: Expectation failed: found.isEmpty
↳ a-lock-that-is-on-is-never-ended-early: life 785 (steps-only), 2026-11-15T04:33:00Z: open, though locked until 2026-11-15T05:05:00Z
    seed 785
      2026-11-14T08:12:00Z Pacific/Chatham phone(Proof.PhoneEvent.opened)
      2026-11-14T09:14:00Z Pacific/Chatham tap(Proof.Tap.turnIn)
        turnIn(2026-11-14 20:07:00 +0000, with: 00000000-0000-0000-0000-000000000002) -> open, 2026-11-14T20:07:00Z to 2026-11-15T03:45:00Z
      2026-11-14T09:42:00Z Pacific/Chatham twoTaps(Proof.Tap.setUsual, Proof.Tap.skip)
        setUsual(Promises.UsualHours(byWeekday: [4: Promises.UsualHours.Hours(lock: Promises.TimeOfDay(minutes: 720), unlock: Promises.TimeOfDay(minutes: 1130), byHand: false), 5: Promises.UsualHours.Hours(lock: Promises.TimeOfDay(minutes: 720), unlock: Promises.TimeOfDay(minutes: 1130), byHand: false), 7: Promises.UsualHours.Hours(lock: Promises.TimeOfDay(minutes: 720), unlock: Promises.TimeOfDay
        skipTonight -> skipped, 2026-11-14T22:15:00Z to 2026-11-15T05:05:00Z
      2026-11-14T10:37:00Z Pacific/Chatham phone(Proof.PhoneEvent.woke)
      2026-11-14T11:14:00Z Pacific/Chatham phone(Proof.PhoneEvent.opened)
      2026-11-14T11:14:20Z Pacific/Chatham tap(Proof.Tap.imUp)
        imUp -> skipped, 2026-11-14T22:15:00Z to 2026-11-15T05:05:00Z
      2026-11-14T14:13:00Z Pacific/Chatham phone(Proof.PhoneEvent.opened)
      2026-11-14T14:13:20Z Pacific/Chatham tap(Proof.Tap.urgent)
        unlock(Promises.UnlockKind.urgent) -> skipped, 2026-11-14T22:15:00Z to 2026-11-15T05:05:00Z
      2026-11-14T14:14:30Z Pacific/Chatham tap(Proof.Tap.resume)
        resume -> skipped, 2026-11-14T22:15:00Z to 2026-11-15T05:05:00Z
      2026-11-14T14:37:00Z Pacific/Chatham tap(Proof.Tap.resume)
        resume -> skipped, 2026-11-14T22:15:00Z to 2026-11-15T05:05:00Z
      2026-11-14T15:29:00Z Pacific/Chatham phone(Proof.PhoneEvent.woke)
      2026-11-14T15:39:00Z Pacific/Chatham phone(Proof.PhoneEvent.opened)
      2026-11-15T04:33:00Z Pacific/Chatham phone(Proof.PhoneEvent.opened)
  a-lock-that-is-on-is-never-ended-early: life 955 (shift-worker), 2026-10-12T07:29:00Z: open, though locked until 2026-10-12T11:10:00Z
    seed 955
      2026-10-11T06:21:30Z Asia/Tokyo tap(Proof.Tap.lockAgain)
        lockAgain -> skipped, 2026-10-13T01:10:00Z to 2026-10-13T07:26:00Z
      2026-10-11T07:02:00Z Asia/Tokyo tap(Proof.Tap.pause)
        pause(Promises.PauseReason.chosen, until: Optional(2026-10-12 00:02:00 +0000)) -> paused(Promises.PauseReason.chosen, until: Optional(2026-10-12 00:02:00 +0000)), 2026-10-13T01:10:00Z to 2026-10-13T07:26:00Z
      2026-10-11T07:28:00Z Asia/Tokyo phone(Proof.PhoneEvent.woke)
✘ Test aThousandPeopleForSixtyDaysBreakNoRule() failed after 173.042 seconds with 1 issue.
✘ Suite LivesTests failed after 173.042 seconds with 1 issue.
✘ Test run with 1 test in 1 suite failed after 173.042 seconds with 1 issue.
Note: Some test targets reported failures:
  - ProofTests (Swift Testing)

```
