import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D138: nights that didn't go as planned stay on the week's dots and in "Last 7 nights", each with
/// its own mark and words: a night the lock didn't run, and one it ran with no sleep in Apple
/// Health. Neither is a fault.
struct NightMarksTests {
  let sleep = BlockID("sleep")

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
      inWindow: true, entitled: true, active: active)
  }

  /// The block on at 10:30 pm on each of these November days, off at 7 am.
  func nights(_ days: [Int]) -> [Transition] {
    days.flatMap {
      [
        line(date(2026, 11, $0, 22, 30), .windowStart, active: [sleep]),
        line(date(2026, 11, $0 + 1, 7), .windowEnd, active: []),
      ]
    }
  }

  /// The night log's records for nights that ran, with Health's sleep on those in `slept`.
  func records(_ days: [Int], slept: Set<Int>) -> [PastNight] {
    days.map { day in
      let onset = date(2026, 11, day, 23, 10)
      return PastNight(
        night: date(2026, 11, day, 0), ran: true, start: date(2026, 11, day, 22, 30),
        end: date(2026, 11, day + 1, 7),
        slept: slept.contains(day)
          ? .init(onset: onset, wake: onset.addingTimeInterval(7.5 * 3600), minutes: 450) : nil)
    }
  }

  func state(health: Bool) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 10, 30, 12)
    s.health = health
    return s
  }

  /// Sunday morning: Monday to Saturday ended. Wednesday was due and didn't lock; Saturday locked
  /// with no sleep in Health.
  func week(health: Bool, slept: Set<Int> = [16, 17, 19, 20]) -> YourSleep {
    let ran = [16, 17, 19, 20, 21]
    return YourSleep(
      state: state(health: health), log: nights(ran),
      history: records(ran, slept: slept), now: date(2026, 11, 22, 9), calendar: london)
  }

  @Test func eachNightHasItsOwnMark() {
    let dots = week(health: true).dots
    #expect(
      dots.map(\.dot) == [
        .ran, .ran, .hollow(.notLocked), .ran, .ran, .ranWithoutSleep, .ahead,
      ])
    #expect(dots.keys == [.notLocked, .noSleep])
  }

  /// Without Health chosen there's nothing to tell apart: a night that locked is just filled.
  @Test func withoutHealthALockedNightIsPlain() {
    let dots = week(health: false).dots
    #expect(dots[5].dot == .ran)
    #expect(dots.keys == [.notLocked])
  }

  /// Health chosen but with no sleep on any of the nights (no watch, or reading refused): every
  /// dot marked would only repeat what the measures say, so none is.
  @Test func healthWithNoSleepAnywhereMarksNothing() {
    let dots = week(health: true, slept: []).dots
    #expect(dots.allSatisfy { $0.dot != .ranWithoutSleep })
  }

  /// Health's sleep arrives as a correction: once it does, the mark goes.
  @Test func aCorrectionTakesTheMarkAway() {
    #expect(week(health: true, slept: [16, 17, 19, 20, 21]).dots.keys == [.notLocked])
  }

  /// Last night's "Last 7 nights" carries the same marks.
  @Test func lastSevenNightsCarryTheMarks() throws {
    let ran = [15, 16, 17, 19, 20, 21]
    let home = HomeSnapshot(
      state: state(health: true), log: nights(ran), now: date(2026, 11, 22, 9), calendar: london,
      history: records(ran, slept: [15, 16, 17, 19, 20]))
    let week = try #require(home.lastNight).week
    #expect(week.last?.dot == .ranWithoutSleep)
    #expect(week.contains { $0.dot == .hollow(.notLocked) })
    #expect(week.keys == [.notLocked, .noSleep])
  }

  /// Plain words for each, saying what happened and not whose doing (D65's banned words hold).
  @Test func theWordsBlameNoOne() {
    #expect(Copy.Home.missedSpoken == "didn't lock")
    #expect(Copy.Home.noSleepSpoken == "locked, no sleep in Apple Health")
    #expect(HomeSnapshot.Bar.Key.notLocked.text == "Apps didn't lock.")
    #expect(
      HomeSnapshot.Bar.Key.noSleep.text
        == "No sleep in Apple Health. It may not have been recorded.")
  }
}
