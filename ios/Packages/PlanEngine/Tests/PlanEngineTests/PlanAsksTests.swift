import Foundation
import Promises
import Testing

@testable import PlanEngine

/// What the plan is asking is among its facts, which is where the app looks for it.
@Suite struct PlanAsksFactTests {
  @Test func whatThePlanAsksIsAmongItsFacts() async {
    let world = World()
    _ = await world.setUp()
    let now = world.at(8, 13)
    let asked = world.planner.facts(at: now).value(.planAsks, at: now)
    #expect(asked == world.planner.questions(at: now))
    #expect(asked?.isEmpty == false)
  }
}

/// "Still tired after 4 weeks of 7 hours or more" needs both halves to be known.
@Suite struct SleptFourWeeksTests {
  private func slept(asleep: TimeOfDay) async -> Bool? {
    let world = World()
    _ = await world.setUp(asleep: asleep)
    let now = world.at(0, 13)
    return world.planner.facts(at: now).value(.sleptSevenForFourWeeks, at: now)
  }

  @Test func sevenHoursOrMoreForFourWeeks() async {
    #expect(await slept(asleep: .init(23, 30)) == true)
    #expect(await slept(asleep: .init(1)) == false)
  }
}
