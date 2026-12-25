import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The first morning's star, and a landmark morning's, show on last night's row (D155), arriving
/// once in all: not again once Tonight or Your sleep has shown it.
struct MorningStarTests {
  let sleep = BlockID("sleep")

  /// The 16th's night, on at 10:30 pm and off at 7 am.
  var log: [Transition] {
    [
      Transition(
        at: date(2026, 11, 16, 22, 30), cause: .windowStart, blockOn: true, changed: true,
        home: true, inWindow: true, entitled: true, active: [sleep], screenTime: true),
      Transition(
        at: date(2026, 11, 17, 7), cause: .windowEnd, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: true, active: [], screenTime: true),
    ]
  }

  /// `before` nights the lock ran ahead of the 16th, from the night log.
  func morning(before: Int) throws -> Morning {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16 - before, 12)
    s.gap = Gap()
    let history = (0..<before).map { back in
      PastNight(night: date(2026, 11, 15 - back, 0), ran: true)
    }
    return try #require(
      HomeSnapshot(
        state: s, log: log, now: date(2026, 11, 17, 8, 10), calendar: london, history: history
      ).lastNight)
  }

  @Test func theFirstMorning() throws {
    let first = try morning(before: 0)
    #expect(first.newStar == 1)
    #expect(first.newStarArrives(seen: 0))
    #expect(!first.newStarArrives(seen: 1))
  }

  /// The 7th night is a landmark (D79); the 2nd and the 8th are neither.
  @Test func landmarkMornings() throws {
    #expect(try morning(before: 1).newStar == nil)
    let seventh = try morning(before: 6)
    #expect(seventh.landmark != nil)
    #expect(seventh.newStar == 7)
    #expect(seventh.newStarArrives(seen: 6))
    #expect(!seventh.newStarArrives(seen: 7))
    #expect(try morning(before: 7).newStar == nil)
  }

  /// No star is new on a morning that lit none.
  @Test func noneWithoutANewStar() throws {
    var none = try morning(before: 0)
    none.newStar = nil
    #expect(!none.newStarArrives(seen: 0))
    #expect(Morning.newStar(Sky(nights: 1, newestIsNew: false)) == nil)
    #expect(Morning.newStar(Sky(nights: 30, newestIsNew: true)) == 30)
    #expect(Morning.newStar(Sky(nights: 0, newestIsNew: true)) == nil)
  }
}
