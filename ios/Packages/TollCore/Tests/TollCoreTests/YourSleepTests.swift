import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Your sleep (D65, #103): a count that only goes up, the week as dots, a personal best only when
/// it's better than the person's own past, and Monday's new week.
struct YourSleepTests {
  let sleep = BlockID("sleep")

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID], home: Bool? = true)
    -> Transition
  {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: home,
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

  func past(_ days: [Int], ran: Bool = true) -> [PastNight] {
    days.map { PastNight(night: date(2026, 11, $0, 0), ran: ran) }
  }

  var state: DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 10, 30, 12)
    return s
  }

  @Test func theNightLogReadsBack() throws {
    let facts = try #require(
      NightFacts.ended(
        log: nights([16]), sleep: sleepBlock(), since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 9), calendar: london
      ).first)
    let line = try #require(NightRecordLine.encode(facts, calendar: london, model: stamp))
    let past = try #require(NightRecordLine.past(line, calendar: london))
    #expect(past.night == date(2026, 11, 16, 0) && past.ran)
  }
}
