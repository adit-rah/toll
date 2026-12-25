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

  /// Plain words for each, saying what happened and not whose doing (D65's banned words hold).
  @Test func theWordsBlameNoOne() {
    #expect(Copy.Home.missedSpoken == "didn't lock")
    #expect(Copy.Home.noSleepSpoken == "locked, no sleep in Apple Health")
  }
}
