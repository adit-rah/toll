import Foundation
import Testing

@testable import TollCore

/// D148 changes nothing for someone who stays in one zone: the engine marks no line, the log has
/// no held lock, every line keys as before (`planKey`, D140's rule), and each night ends where
/// its plan does. With no held lock, `NightFacts.ended` takes the same path as before D148.
struct TimeZoneOneZoneTests {
  let sleep = BlockID("sleep")

  /// The engine's log for a night in London, with the wakes given; `away` leaves home first.
  func log(
    _ window: TimeWindow, _ wakes: [(Date, ReconcileCause)], homeAt: Date? = nil
  ) -> (DuskState, [Transition]) {
    var s = setUp(home: true, at: date(2026, 11, 16, 12))
    s.blocks = [sleepBlock(window)]
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    var lines: [Transition] = []
    for (at, cause) in wakes {
      if cause == .left { arrive(&s, homePlace, at, inside: false) }
      if cause == .arrived { arrive(&s, homePlace, at, inside: true) }
      if let line = run(&s, at, cause).log { lines.append(line) }
    }
    return (s, lines)
  }

  func check(
    _ window: TimeWindow, _ wakes: [(Date, ReconcileCause)], ends: [Date], now: Date
  ) throws {
    let (s, lines) = log(window, wakes)
    #expect(lines.allSatisfy { $0.heldElsewhere == nil })
    let sleep = try #require(s.sleepBlock)
    let keys = NightKeys.from(
      log: lines, sleep: sleep, gap: s.gap, after: s.after, timing: s.timing,
      since: date(2026, 11, 16, 9), now: now, calendar: london,
      sweep: TollConfig.defaults.sweep.reach)
    #expect(keys.runs.isEmpty)
    for line in lines { #expect(keys.key(line.at) == keys.planKey(line.at)) }
    let nights = NightFacts.ended(
      log: lines, sleep: sleep, gap: s.gap, after: s.after, timing: s.timing,
      since: date(2026, 11, 16, 9), now: now, calendar: london)
    for end in ends { #expect(nights.contains { $0.plannedEnd == end && $0.ran }, "\(end)") }
  }

  /// Late sleeper, 2 am to 10:30 am, home again in the afternoon: the arrival stays tonight's.
  @Test func aLateNightWithAnAfternoonArrival() throws {
    let night = TimeWindow(start: time(2), end: time(10, 30))
    try check(
      night,
      [
        (date(2026, 11, 17, 2), .windowStart), (date(2026, 11, 17, 3), .blockScreen),
        (date(2026, 11, 17, 10, 30, 3), .windowEnd), (date(2026, 11, 17, 10, 31), .sweepStart),
        (date(2026, 11, 17, 11), .left), (date(2026, 11, 17, 12, 15), .arrived),
        (date(2026, 11, 18, 2), .windowStart), (date(2026, 11, 18, 10, 30), .windowEnd),
      ], ends: [date(2026, 11, 17, 10, 30), date(2026, 11, 18, 10, 30)],
      now: date(2026, 11, 18, 12))
    let (_, lines) = log(
      night,
      [
        (date(2026, 11, 17, 2), .windowStart), (date(2026, 11, 17, 10, 30, 3), .windowEnd),
        (date(2026, 11, 17, 11), .left), (date(2026, 11, 17, 12, 15), .arrived),
      ])
    let nights = NightFacts.ended(
      log: lines, sleep: sleepBlock(night), since: date(2026, 11, 16, 9),
      now: date(2026, 11, 18, 12), calendar: london)
    let tonight = try #require(nights.first { $0.night == date(2026, 11, 17, 0) })
    #expect(tonight.homeArrival == date(2026, 11, 17, 12, 15))
  }

  /// On time: the night ends at 7, not at the line three seconds after.
  @Test func anOnTimeNight() throws {
    try check(
      usual,
      [
        (date(2026, 11, 17, 22, 30), .windowStart), (date(2026, 11, 18, 7, 0, 3), .windowEnd),
        (date(2026, 11, 18, 7, 1), .sweepStart),
      ], ends: [date(2026, 11, 18, 7)], now: date(2026, 11, 18, 12))
  }

  /// The end's wakes missed: the noon wake lifts it, and the night still ends at 7.
  @Test func aMissedEndWake() throws {
    try check(
      usual,
      [(date(2026, 11, 17, 22, 30), .windowStart), (date(2026, 11, 18, 12, 1), .weekTurn)],
      ends: [date(2026, 11, 18, 7)], now: date(2026, 11, 18, 13))
  }

  /// Day sleep, 8 am to 4 pm (D140): one night through noon, as before.
  @Test func aDaySleep() throws {
    try check(
      TimeWindow(start: time(8), end: time(16)),
      [
        (date(2026, 11, 17, 8), .windowStart), (date(2026, 11, 17, 13), .blockScreen),
        (date(2026, 11, 17, 16), .windowEnd), (date(2026, 11, 17, 16, 1), .sweepStart),
      ], ends: [date(2026, 11, 17, 16)], now: date(2026, 11, 17, 18))
  }

  /// London's fall-back night, 10:30 pm summer time to 7 am winter time (nine and a half hours),
  /// moved to Tokyo at 10:45: Tokyo's clocks don't change, but the end is another zone's, so the
  /// spare hour is given and the lock holds to its end.
  @Test func aFallBackNightMovedEarlyIsHeld() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 10, 1, 9)
    s.trial.start = date(2026, 10, 1, 9)
    s.trial.purchased = true
    run(&s, date(2026, 10, 24, 22, 30), .windowStart)
    #expect(s.runtime.active[sleep] == date(2026, 10, 25, 7))
    run(&s, date(2026, 10, 24, 22, 45), .foreground, calendar: calendar("Asia/Tokyo"))
    #expect(s.runtime.active[sleep] == date(2026, 10, 25, 7))
  }
}
