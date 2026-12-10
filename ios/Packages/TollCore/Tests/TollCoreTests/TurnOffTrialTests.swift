import Foundation
import Testing

@testable import TollCore

/// D141 after the second review: a free night is used by each noon-to-noon day on which a night
/// ran that wasn't turned off, or any block locked; the free nights' end never lifts a block part
/// way; and once they've ended, that's stored, so nothing later depends on the turn offs.
struct TurnOffTrialTests {
  /// Set up Monday 16 November at 9 am, home and at home, not bought.
  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.screenTimeAllowed = true
    return s
  }

  /// Nights on weekdays only, a Saturday afternoon block, and A week off every Sunday: each
  /// Saturday that locked uses a free night, so they end.
  @Test func aWeekOffEverySundayStillEnds() {
    var s = state()
    s.blocks[0].schedule = WeeklySchedule(rules: [.init(days: Weekday.weekdays, window: usual)])
    var saturday = studyBlock()
    saturday.id = BlockID("saturday")
    saturday.place = nil
    saturday.schedule = WeeklySchedule(rules: [
      .init(days: [.saturday], window: TimeWindow(start: time(13), end: time(17)))
    ])
    s.blocks.append(saturday)
    run(&s, date(2026, 11, 16, 9))
    var monday = date(2026, 11, 16, 0)
    for _ in 0..<12 {
      for day in 0..<5 {
        let night = monday.addingTimeInterval(TimeInterval(day * 86_400))
        run(&s, night.addingTimeInterval(22.5 * 3600), .windowStart)
        run(&s, night.addingTimeInterval(31 * 3600), .windowEnd)
      }
      let sat = monday.addingTimeInterval(5 * 86_400)
      run(&s, sat.addingTimeInterval(13 * 3600), .windowStart)
      run(&s, sat.addingTimeInterval(17 * 3600), .windowEnd)
      let sun = monday.addingTimeInterval(6 * 86_400 + 12 * 3600)
      run(&s, sun)
      _ = apply(.turnOff(.week), &s, sun)
      monday = monday.addingTimeInterval(7 * 86_400)
    }
    #expect(!s.trial.entitled)
    // Five nights the first week, then a Saturday each week: the seventh is the 28th.
    #expect(s.trial.ended == date(2026, 11, 29, 12))
  }

  /// A day block's days use free nights whether or not Dusk was ever turned off.
  @Test func aDayThatLockedUsesOne() {
    var s = state()
    s.blocks[0].schedule = WeeklySchedule(rules: [.init(days: [.monday], window: usual)])
    var day = studyBlock()
    day.place = nil
    day.schedule = .everyDay(TimeWindow(start: time(13), end: time(17)))
    s.blocks.append(day)
    for offset in 0..<6 {
      let at = date(2026, 11, 16, 14).addingTimeInterval(TimeInterval(offset * 86_400))
      run(&s, at, .windowStart)
    }
    run(&s, date(2026, 11, 22, 13), .windowStart)
    #expect(s.isBlocking)
    run(&s, date(2026, 11, 23, 12, 30))
    #expect(!s.trial.entitled)
  }

  /// The free nights end while a block is on: it runs to its end, and the next start doesn't
  /// lock.
  @Test func theirEndNeverLiftsABlockPartWay() {
    var s = state()
    s.after = .growing(from: 15, to: 30)
    var morning = studyBlock()
    morning.id = BlockID("morning")
    morning.place = nil
    morning.schedule = .everyDay(TimeWindow(start: time(6), end: time(9)))
    s.blocks.append(morning)
    // Seven nights, the 16th to the 22nd: the last ends at 7 am on the 23rd.
    for offset in 0..<6 {
      let night = date(2026, 11, 16, 22, 30).addingTimeInterval(TimeInterval(offset * 86_400))
      run(&s, night, .windowStart)
      run(&s, night.addingTimeInterval(8.75 * 3600), .windowEnd)
    }
    run(&s, date(2026, 11, 22, 22, 30), .windowStart)
    run(&s, date(2026, 11, 23, 6), .windowStart)
    #expect(s.runtime.active[morning.id] != nil)
    run(&s, date(2026, 11, 23, 7, 5), .sweepStart)
    #expect(!s.trial.entitled)
    // The night's buffer after waking and the morning block both run to their ends.
    #expect(s.runtime.active[BlockID("sleep")] == date(2026, 11, 23, 7, 15))
    #expect(s.runtime.active[morning.id] == date(2026, 11, 23, 9))
    #expect(!run(&s, date(2026, 11, 23, 8), .foreground).shield.isOff)
    run(&s, date(2026, 11, 23, 9), .windowEnd)
    #expect(!s.isBlocking)
    run(&s, date(2026, 11, 24, 6), .windowStart)
    #expect(!s.isBlocking)
  }

  /// Once ended, it's stored: the turn offs can go, the reader is back, and nothing brings the
  /// free nights back.
  @Test func theirEndIsStored() {
    var s = state()
    s.offs = [
      DuskOff(since: date(2026, 11, 17, 20), until: nil, ended: date(2026, 11, 18, 8))
    ]
    // The 17th's night was off and nothing locked that day: no wake reached it.
    for offset in 0..<9 where offset != 1 {
      let night = date(2026, 11, 16, 22, 30).addingTimeInterval(TimeInterval(offset * 86_400))
      run(&s, night, .windowStart)
      run(&s, night.addingTimeInterval(8.5 * 3600), .windowEnd)
    }
    #expect(!s.trial.entitled)
    #expect(s.trial.ended == date(2026, 11, 24, 7))
    #expect(s.reader < 11)
    s.offs = []
    s.trial.locked = []
    run(&s, date(2026, 11, 25, 22, 30), .windowStart)
    #expect(!s.trial.entitled)
    #expect(!s.isBlocking)
    s.trial.purchased = true
    run(&s, date(2026, 11, 25, 22, 31), .foreground)
    #expect(s.trial.entitled)
  }
}
