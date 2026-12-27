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
