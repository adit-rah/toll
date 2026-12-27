import Foundation
import Promises
import Testing

@testable import PlanEngine

/// A night moved for the clocks says so, so the sheet about tonight can say why.
@Suite struct BreakerClockReasonTests {
  @Test func aSteppedNightSaysItsForTheClocks() async throws {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await world.setUp()
    let monday = world.at(1, 13)
    let offer = try #require(world.planner.offer(at: monday))
    _ = await world.planner.send(.answer(offer.id, yes: true), at: monday)
    await world.planner.settle(at: world.at(3, 13))
    let tonight = try #require(world.planner.tonight(world.night(3)))
    #expect(tonight.change?.name == "clocksChange")
  }
}
