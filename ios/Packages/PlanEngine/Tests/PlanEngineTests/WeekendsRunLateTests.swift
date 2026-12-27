import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Raised in the second week, and only with someone who sleeps enough on work nights.
@Suite struct WeekendsRunLateTests {
  private func asks(asleep: TimeOfDay, weekend: TimeOfDay, day: Int) async -> Bool {
    let world = World()
    _ = await world.setUp()
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: .init(7), weekend: false), at: world.at(0, 13))
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: weekend, weekend: true), at: world.at(0, 13))
    return world.planner.questions(at: world.at(day, 13)).contains(.mornings)
  }

  @Test func onlyInTheSecondWeek() async {
    #expect(await asks(asleep: .init(23), weekend: .init(9), day: 8))
    #expect(!(await asks(asleep: .init(23), weekend: .init(9), day: 3)))
    #expect(!(await asks(asleep: .init(23), weekend: .init(9), day: 16)))
  }

  @Test func onlyMoreThanAnHourLaterAndAfterSevenHours() async {
    #expect(!(await asks(asleep: .init(23), weekend: .init(8), day: 8)))
    #expect(!(await asks(asleep: .init(0, 30), weekend: .init(9), day: 8)))
  }
}
