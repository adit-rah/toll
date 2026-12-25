import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Your sleep's ranges (the audit): read from every ended night, the night log's included, so
/// 30 days and All time count more than the transition log's ten or so nights.
struct InsightsSnapshotTests {
  let sleep = BlockID("sleep")

  func line(
    _ at: Date, _ cause: ReconcileCause, active: [BlockID], door: Door.Phase? = nil
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: true, home: true, inWindow: true,
      entitled: true, door: door, active: active)
  }

  /// The night on 10:30 pm to 7 am, with a tap at 11 pm each night.
  func log(_ days: ClosedRange<Int>) -> [Transition] {
    days.flatMap {
      [
        line(date(2026, 11, $0, 22, 30), .windowStart, active: [sleep]),
        line(date(2026, 11, $0, 23), .blockScreen, active: [sleep]),
        line(date(2026, 11, $0 + 1, 7), .windowEnd, active: []),
      ]
    }
  }

  var state: DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 10, 1, 12)
    return s
  }

  /// Study's hours aren't the night's, and a pause isn't locked.
  @Test func onlyTheNightLockedCounts() throws {
    let study = BlockID("study")
    let log = [
      line(date(2026, 11, 16, 9), .windowStart, active: [study]),
      line(date(2026, 11, 16, 17), .windowEnd, active: []),
      line(date(2026, 11, 16, 22, 30), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 1), .doorStart, active: [sleep], door: .open),
      line(date(2026, 11, 17, 1, 30), .doorEnd, active: [sleep]),
      line(date(2026, 11, 17, 7), .windowEnd, active: []),
      line(date(2026, 11, 17, 9), .windowStart, active: [study]),
      line(date(2026, 11, 17, 11), .windowEnd, active: []),
    ]
    let night = try #require(
      NightFacts.ended(
        log: log, sleep: sleepBlock(), since: date(2026, 11, 16, 12), now: date(2026, 11, 17, 12),
        calendar: london
      ).first)
    #expect(night.locked == 8 * 3600)
  }

  /// The record keeps what the ranges need, and reads it back.
  @Test func theRecordKeepsLockedTimeAndTaps() throws {
    let facts = try #require(
      NightFacts.ended(
        log: log(16...16), sleep: sleepBlock(), since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 9), calendar: london
      ).first)
    let line = try #require(NightRecordLine.encode(facts, calendar: london, model: stamp))
    let past = try #require(NightRecordLine.past(line, calendar: london))
    #expect(past.locked == 8.5 * 3600)
    #expect(past.taps == [date(2026, 11, 16, 23)])
    #expect(past.start == date(2026, 11, 16, 22, 30) && past.end == date(2026, 11, 17, 7))
  }
}
