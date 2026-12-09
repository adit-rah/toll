import Foundation
import Testing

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

  // MARK: 1, 7: trusted time

  /// Locked at 11 pm; the clock set to 7:05 tomorrow a minute later. The lock holds by the
  /// anchored time, and turning off is refused, as is the same after a change of time zone.
  @Test func aClockSetForwardDoesntGetThroughTheLock() {
    var s = state()
    let night = date(2026, 11, 17, 23)
    run(&s, night, .windowStart, monotonic: boot(night))
    let wall = date(2026, 11, 18, 7, 5)
    run(&s, wall, .foreground, monotonic: boot(wall, shift: wall.timeIntervalSince(night) - 60))
    #expect(s.isBlocking)
    #expect(apply(.turnOff(.untilOn), &s, wall) == .cannotTurnOff)
    #expect(s.offs.isEmpty)
    #expect(TurnOffRules.row(s, now: wall, calendar: london) != .offer)
    // Another time zone, the same instant: still locked, still refused.
    var tokyo = calendar("Asia/Tokyo")
    tokyo.locale = london.locale
    #expect(
      Engine.apply(.turnOff(.untilOn), to: &s, now: night.addingTimeInterval(60), calendar: tokyo)
        == .cannotTurnOff)
  }

  // MARK: 2: what the free nights count

  @Test func theFreeNightsKeepEveryTurnOffTheySkip() {
    var s = state(purchased: false)
    s.offs = (0..<40).map { day in
      let bed = date(2026, 11, 16, 22).addingTimeInterval(TimeInterval(day * 86_400))
      return DuskOff(since: bed, until: nil, ended: bed.addingTimeInterval(3 * 3600))
    }
    run(&s, date(2026, 11, 17, 12))
    #expect(s.offs.count == 40)
  }

  /// Off and on again in the afternoon: no night was off, so nothing is kept.
  @Test func aTurnOffThatCoversNoNightIsntKept() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 12))
    _ = apply(.turnOn, &s, date(2026, 11, 17, 15))
    #expect(s.offs.isEmpty)
  }

  // MARK: 3: a day that locked uses a free night

  /// Someone who only uses a day block, turning Dusk off for tonight every evening: the days it
  /// locked still use the free nights, which end on time.
  @Test func dayBlocksStillUseTheFreeNights() {
    var s = state(purchased: false)
    var day = studyBlock()
    day.place = nil
    day.schedule = .everyDay(TimeWindow(start: time(9), end: time(17)))
    s.blocks.append(day)
    var at = date(2026, 11, 16, 12)
    run(&s, at)
    for _ in 0..<7 {
      run(&s, at.addingTimeInterval(2 * 3600), .edit)
      #expect(s.runtime.active[day.id] != nil)
      run(&s, at.addingTimeInterval(5 * 3600), .windowEnd)
      _ = apply(.turnOff(.tonight), &s, at.addingTimeInterval(6 * 3600))
      run(&s, at.addingTimeInterval(10.5 * 3600), .windowStart)
      #expect(!s.isBlocking)
      at = at.addingTimeInterval(86_400)
      run(&s, at.addingTimeInterval(-3 * 3600), .windowStart)
    }
    // Seven days locked, so the seven nights off were the free nights, the last ending on the 23rd.
    run(&s, date(2026, 11, 23, 12))
    #expect(!s.trial.entitled)
  }

  /// With nothing else locking, the nights off are skipped.
  @Test func aDayWhereNothingLockedSkipsTheNight() {
    var s = state(purchased: false)
    var at = date(2026, 11, 16, 12)
    run(&s, at)
    for _ in 0..<8 {
      _ = apply(.turnOff(.tonight), &s, at.addingTimeInterval(6 * 3600))
      run(&s, at.addingTimeInterval(10.5 * 3600), .windowStart)
      at = at.addingTimeInterval(86_400)
      run(&s, at)
    }
    #expect(s.trial.entitled)
  }

  // MARK: 4: turning off again after a missed end

  @Test func turningOffAgainAfterItsEndChecksTheLock() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12))
    // No wake since: the next night is in its hours and would lock.
    #expect(apply(.turnOff(.untilOn), &s, date(2026, 11, 18, 23)) == .cannotTurnOff)
    // While it still holds, it changes the end as before.
    var holding = state()
    run(&holding, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &holding, date(2026, 11, 17, 12))
    #expect(apply(.turnOff(.untilOn), &holding, date(2026, 11, 17, 23)) == nil)
    #expect(holding.offs.last?.until == nil)
  }

  // MARK: 5: a week is seven nights

  /// Monday's night ends at 6, the others at 7: from Tuesday, the seventh night is Monday's.
  @Test func aWeekIsSevenNights() {
    var s = state()
    var others = Weekday.all
    others.remove(.monday)
    s.blocks[0].schedule = WeeklySchedule(rules: [
      .init(days: others, window: usual),
      .init(days: [.monday], window: TimeWindow(start: time(22, 30), end: time(6))),
    ])
    #expect(
      TurnOffRules.until(.week, s, now: date(2026, 11, 17, 12), calendar: london)
        == date(2026, 11, 24, 6))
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
        calendar: london, off: s.offs, locked: s.trial.locked) == 1)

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

  @Test func theReaderHoldsWhileTheFreeNightsCountAnEntry() {
    var s = state(purchased: false)
    s.offs = [
      DuskOff(
        since: date(2026, 11, 16, 20), until: nil, ended: date(2026, 11, 17, 8))
    ]
    #expect(s.reader == 11)
    s.trial.purchased = true
    #expect(s.reader < 11)
  }
}
