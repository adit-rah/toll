import Foundation
import Promises
import Testing

@testable import PlanEngine

/// The lock said yes, and then found that it couldn't.
@Suite struct LateNoTests {
  private func setUp() async -> World {
    let world = World()
    _ = await world.setUp()
    return world
  }
  private func time(_ kind: PlanLineKind, _ world: World) -> TimeOfDay? {
    world.planner.plan(at: world.at(1, 14))?.lines.first { $0.kind == kind }?.time
  }
  /// The lock goes back to the hours it had, and says so.
  private func refuse(_ world: World, back hours: UsualHours?, asked at: Date) throws {
    let command = try #require(
      world.lock.sent.last { if case .setUsual = $0 { true } else { false } })
    if let hours { world.lock.change(hours) }
    world.planner.lockRefused(command, asked: at, at: world.at(1, 13, 5))
  }

  @Test func onlyTheRefusedOfTwoTapsGoesBack() async throws {
    let world = await setUp()
    let hours = world.lock.usual()
    let (before, history) = (time(.lock, world), world.planner.history())
    let at = world.at(1, 13)
    _ = await world.planner.send(.setLine(.lock, TimeOfDay(23, 0), ends: nil), at: at)
    _ = await world.planner.send(
      .setLine(.dimLights, TimeOfDay(21, 0), ends: nil), at: at.addingTimeInterval(1))
    let both = world.planner.history().count
    try refuse(world, back: hours, asked: at)
    #expect(time(.dimLights, world) == TimeOfDay(21, 0))
    #expect(time(.lock, world) == before)
    #expect(both == history.count + 2 && world.planner.history().count == history.count + 1)
    // And the one that stayed can still be taken back, with nothing of the other coming back.
    #expect(await world.planner.send(.undo, at: world.at(1, 13, 6)) == .done)
    #expect(world.planner.history() == history && world.lock.usual() == hours)
  }

  @Test func theLaterOfTwoGoesBackToTheEarlier() async throws {
    let world = await setUp()
    let at = world.at(1, 13)
    _ = await world.planner.send(.setLine(.lock, TimeOfDay(23, 0), ends: nil), at: at)
    let first = world.lock.usual()
    let later = at.addingTimeInterval(1)
    _ = await world.planner.send(.setLine(.lock, TimeOfDay(22, 30), ends: nil), at: later)
    try refuse(world, back: first, asked: later)
    #expect(time(.lock, world) == TimeOfDay(23, 0))
    #expect(await world.planner.send(.undo, at: world.at(1, 13, 6)) == .expired)
  }

  @Test func whatThePlanDidntSendIsNoneOfItsBusiness() async {
    let world = await setUp()
    let at = world.at(1, 13)
    _ = await world.planner.send(.setLine(.lock, TimeOfDay(23, 0), ends: nil), at: at)
    let (hours, history) = (world.lock.usual(), world.planner.history())
    world.planner.lockRefused(.setRules(NightRules(unlocksAWeek: 5)), asked: at, at: at)
    if let hours { world.planner.lockRefused(.setUsual(hours), asked: at + 60, at: at) }
    #expect(world.planner.history() == history && time(.lock, world) == TimeOfDay(23, 0))
    #expect(await world.planner.send(.undo, at: world.at(1, 13, 6)) == .done)
  }
}
