import Foundation
import Testing

@testable import Lock

/// D141, after the independent review: turning off never gets through a lock by the clock, the
/// free nights keep every turn off they skip, a night off skips a free night only when nothing
/// locked that day, a week is seven nights, and a night turned on after its wake stays off.
struct TurnOffReviewTests {
  func state() -> SavedLock {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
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
      Engine.act(.turnOff(.untilOn), on: &s, now: night.addingTimeInterval(60), calendar: tokyo)
        == .cannotTurnOff)
  }

  // MARK: 2: what the free nights count

  /// Off and on again in the afternoon: no night was off, so nothing is kept.
  @Test func aTurnOffThatCoversNoNightIsntKept() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 12))
    _ = apply(.turnOn, &s, date(2026, 11, 17, 15))
    #expect(s.offs.isEmpty)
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
}
