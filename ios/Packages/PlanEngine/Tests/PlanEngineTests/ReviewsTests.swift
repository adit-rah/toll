import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Sundays are January 10, 17, 24, 31 and February 7, 2027.
@Suite struct HowOftenTheReviewComesTests {
  private let calendar = World().calendar
  private func sunday(_ week: Int) -> Night {
    Night(year: 2027, month: 1, day: 10).adding(7 * week, in: calendar)
  }

  private var records: [NightRecord] {
    (-7..<0).map {
      NightRecord(
        night: sunday(0).adding($0, in: calendar), planned: nil, start: .onTime, end: .onTime,
        version: 1)
    }
  }

  private func due(_ week: Int, last: Int?, choseMonthly: Bool = false) -> Bool {
    let last = last.map(sunday)
    let skipped = Reviews.skipped(
      last: last, records: records, review: sunday(week), calendar: calendar)
    return Reviews.isDue(
      review: sunday(week), last: last, skipped: skipped, choseMonthly: choseMonthly)
  }

  @Test func itComesEverySundayUntilThreeGoBy() {
    #expect((0...2).allSatisfy { due($0, last: nil) })
    #expect(due(3, last: 0))
    #expect(!due(3, last: nil))
    #expect(!due(5, last: 0))
    // February 7 is the first Sunday of its month.
    #expect(due(4, last: nil))
  }

  @Test func oneAnsweredSundayBringsItBackToEveryWeek() {
    #expect(due(5, last: 4))
    #expect(due(6, last: 4))
  }

  @Test func theOneJustAnsweredIsNotSaidAgain() {
    #expect(!due(2, last: 2))
  }

  @Test func askedForMonthlyItStaysMonthlyHoweverOftenTheyAnswer() {
    #expect(!due(1, last: 0, choseMonthly: true))
    #expect(due(4, last: 0, choseMonthly: true))
  }
}

@Suite struct AYesWaitsTests {
  @Test func aYesOverAMonthOfNoReviewsStillHoldsAndStillCounts() async {
    let world = World()
    _ = await world.setUp()
    await world.tell(.health, "no", at: world.at(0, 13))
    for day in 0..<14 { world.record(day) }
    func stopped(_ day: Int) -> Bool? {
      world.planner.facts(at: world.at(day, 12)).value(.earlierStopped, at: world.at(day, 12))
    }
    await world.tell(.awakeLonger, "yes", at: world.at(7, 12))
    #expect(stopped(63) == false)
    await world.tell(.awakeLonger, "yes", at: world.at(63, 12))
    #expect(stopped(64) == true)
  }
}
