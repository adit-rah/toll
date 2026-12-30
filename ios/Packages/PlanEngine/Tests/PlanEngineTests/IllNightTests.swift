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

  /// Nothing sends someone outside who's in bed ill. What they set to wake up by stays.
  @Test func nobodyIllIsToldToGoOutside() async {
    var world = World()
    _ = await world.setUp(asleep: .init(0), wake: .init(8))
    let now = world.at(2, 13)
    #expect(world.planner.plan(at: now)?.line(.goOutside) != nil)
    _ = await world.planner.send(.set(.ill, true), at: now)
    #expect(world.planner.plan(at: now)?.line(.goOutside) == nil)
    #expect(world.planner.plan(at: now)?.line(.lock) != nil)
    _ = await world.planner.send(.set(.ill, false), at: now + 60)
    #expect(world.planner.plan(at: now + 60)?.line(.goOutside) != nil)
  }

  /// They were told nothing is asked about their nights. Once well, it's asked again.
  @Test func nobodyIllIsAskedAboutTheirBedTime() async {
    let world = World()
    _ = await world.setUp()
    let now = world.at(2, 13)
    await world.tell(.keepsUp, KeepsUp.cantStopThinking.rawValue, at: now)
    func asked(_ at: Date) -> Set<PlanQuestion> {
      Set(world.planner.questions(at: at)).intersection([.bedTime, .lieAwake])
    }
    #expect(asked(now) == [.bedTime, .lieAwake])
    _ = await world.planner.send(.set(.ill, true), at: now)
    #expect(asked(now).isEmpty)
    _ = await world.planner.send(.set(.ill, false), at: now + 60)
    #expect(asked(now + 60) == [.bedTime, .lieAwake])
  }
}
