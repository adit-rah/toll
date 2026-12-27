import Foundation
import Promises
import Testing

@testable import PlanEngine

@Suite struct IllNightTests {
  @Test func oneNightTakenOffLeavesTheOthers() async throws {
    let world = World()
    _ = await world.setUp()
    _ = await world.planner.send(.set(.ill, true), at: world.at(2, 13))
    _ = await world.planner.send(.set(.ill, false), at: world.at(5, 13))
    let now = world.at(8, 13)
    func ill() -> [Night] { world.planner.facts(at: now).value(.illNights, at: now) ?? [] }
    #expect(ill() == [world.night(2), world.night(3), world.night(4)])
    let asked = await world.planner.send(.notIll(world.night(3)), at: now)
    #expect(asked == .done)
    #expect(ill() == [world.night(2), world.night(4)])
    _ = await world.planner.send(.notIll(world.night(2)), at: now)
    _ = await world.planner.send(.notIll(world.night(4)), at: now)
    #expect(ill().isEmpty)
  }

  @Test func stillBeingIllIsLeftAlone() async {
    let world = World()
    _ = await world.setUp()
    _ = await world.planner.send(.set(.ill, true), at: world.at(2, 13))
    let now = world.at(4, 13)
    let tonight = await world.planner.send(.notIll(world.night(4)), at: now)
    #expect(tonight == .expired)
    _ = await world.planner.send(.notIll(world.night(2)), at: now)
    #expect(world.planner.facts(at: now).value(.illNights, at: now) == [world.night(3)])
    #expect(world.planner.situation(at: now).contains(.ill))
  }
}
