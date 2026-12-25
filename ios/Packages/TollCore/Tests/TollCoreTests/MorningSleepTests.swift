import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Last night's card leads with sleep when Health has it (#88), and the morning after the first
/// night offers Health once to someone who didn't choose it (#86).
struct MorningSleepTests {
  let sleep = BlockID("sleep")

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
      inWindow: true, entitled: true, active: active, screenTime: true)
  }

  /// The 16th's night, on at 10:30 pm and off at 7 am.
  var log: [Transition] {
    [
      line(date(2026, 11, 16, 22, 30), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 7), .windowEnd, active: []),
    ]
  }

  /// Set up on the 16th, so that night is the first; or earlier, so it isn't.
  func state(health: Bool, setup: Date = date(2026, 11, 16, 12)) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = setup
    s.gap = Gap()
    s.health = health
    return s
  }

  /// The night log's record of the 16th, corrected with Health's sleep.
  var slept: PastNight {
    PastNight(
      night: date(2026, 11, 16, 0), ran: true, start: date(2026, 11, 16, 22, 30),
      end: date(2026, 11, 17, 7),
      slept: .init(
        onset: date(2026, 11, 16, 23, 20), wake: date(2026, 11, 17, 6, 55), minutes: 455))
  }

  /// A night the lock ran before the 16th, from the night log.
  let earlier = [PastNight(night: date(2026, 11, 14, 0), ran: true)]

  /// Choosing Health after setup changes nothing about the night.
  @Test func choosingHealthKeepsTheNight() {
    var s = state(health: false)
    let before = s.blocks
    #expect(apply(.health(true), &s, date(2026, 11, 17, 8, 10)) == nil)
    #expect(s.health)
    #expect(s.blocks == before)
  }
}
