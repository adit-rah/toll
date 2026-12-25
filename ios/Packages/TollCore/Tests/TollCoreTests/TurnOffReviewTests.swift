import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D141, after the independent review: turning off never gets through a lock by the clock, the
/// free nights keep every turn off they skip, a night off skips a free night only when nothing
/// locked that day, a week is seven nights, and a night turned on after its wake stays off.
struct TurnOffReviewTests {
  let sleep = BlockID("sleep")

  func state(purchased: Bool = true) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = purchased
    s.screenTimeAllowed = true
    return s
  }

  // MARK: 2: what the free nights count

  /// Forty nights off: the free nights keep the seven they skipped, and the turn offs can go.
  @Test func theFreeNightsKeepTheNightsTheySkipped() {
    var s = state(purchased: false)
    s.offs = (0..<40).map { day in
      let bed = date(2026, 11, 16, 22).addingTimeInterval(TimeInterval(day * 86_400))
      return DuskOff(since: bed, until: nil, ended: bed.addingTimeInterval(3 * 3600))
    }
    run(&s, date(2026, 12, 30, 12))
    #expect(s.trial.skipped.count == TollConfig.defaults.trial.skips)
    #expect(s.offs.count < 40)
    #expect(s.trial.ended == date(2026, 11, 30, 7))
  }

  // MARK: 3: turning off every evening

  /// Someone with a day block who turns Dusk off for tonight every evening: seven nights are
  /// skipped, then nights off count, so the free nights end a week late, not never. The day block
  /// uses none of them.
  @Test func turningOffEveryEveningSkipsSevenAtMost() {
    var s = state(purchased: false)
    var day = studyBlock()
    day.place = nil
    day.schedule = .everyDay(TimeWindow(start: time(9), end: time(17)))
    s.blocks.append(day)
    var at = date(2026, 11, 16, 12)
    run(&s, at)
    for _ in 0..<16 {
      run(&s, at.addingTimeInterval(2 * 3600), .edit)
      run(&s, at.addingTimeInterval(5 * 3600), .windowEnd)
      _ = apply(.turnOff(.tonight), &s, at.addingTimeInterval(6 * 3600))
      run(&s, at.addingTimeInterval(10.5 * 3600), .windowStart)
      #expect(!s.isBlocking)
      at = at.addingTimeInterval(86_400)
      run(&s, at.addingTimeInterval(-3 * 3600), .windowStart)
    }
    #expect(s.trial.skipped.count == 7)
    // Nights 16 to 22 skipped, 23 to 29 used: the last ends at 7 am on the 30th.
    #expect(s.trial.ended == date(2026, 11, 30, 7))
  }

  // MARK: 6: turned on after wake

  /// In the buffer after waking the night was over: turned on then, it stays off and costs no
  /// free night; before wake, it locks and counts.
  @Test func turnedOnAfterWakeTheNightStaysOff() {
    var s = state(purchased: false)
    s.after = .growing(from: 15, to: 30)
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 12))
    _ = apply(.turnOn, &s, date(2026, 11, 18, 7, 5))
    run(&s, date(2026, 11, 18, 7, 5), .edit)
    #expect(!s.isBlocking)
    #expect(s.offs.covers(date(2026, 11, 17, 22, 30)))
    run(&s, date(2026, 11, 18, 9))
    #expect(
      Trial.nightsEnded(
        since: date(2026, 11, 16, 9), now: date(2026, 11, 18, 9), sleep: s.sleepBlock?.schedule,
        calendar: london, off: s.offs, skipped: s.trial.skipped) == 1)

    var early = state(purchased: false)
    early.after = .growing(from: 15, to: 30)
    run(&early, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &early, date(2026, 11, 17, 12))
    _ = apply(.turnOn, &early, date(2026, 11, 18, 6, 50))
    run(&early, date(2026, 11, 18, 6, 50), .edit)
    #expect(early.isBlocking)
    #expect(!early.offs.covers(date(2026, 11, 17, 22, 30)))
  }

  // MARK: 8: downgrades

  @Test func theReaderHoldsWhileTheFreeNightsKeepASkippedNight() {
    var s = state(purchased: false)
    s.trial.skipped = ["2026-11-17"]
    #expect(s.reader == 11)
    s.trial.purchased = true
    #expect(s.reader < 11)
  }
}
