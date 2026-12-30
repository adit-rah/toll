import Foundation
import Promises
import Testing

@testable import PlanEngine

@Suite struct TakingBackTests {
  private func setUp() async -> (World, [TonightLine]) {
    let world = World()
    _ = await world.setUp()
    return (world, lines(world))
  }

  private func lines(_ world: World) -> [TonightLine] {
    (world.planner.plan(at: world.at(1, 13))?.lines ?? []).map {
      TonightLine(kind: $0.kind, time: $0.time)
    }
  }

  struct TonightLine: Equatable {
    let kind: PlanLineKind
    let time: TimeOfDay?
  }

  /// The app reads the calendar at every look, and nobody tapped anything.
  @Test func theCalendarsWeekLeavesTheUndoThere() async {
    let (world, _) = await setUp()
    _ = await world.planner.send(
      .setLine(.dimLights, TimeOfDay(21, 0), ends: nil), at: world.at(1, 13))
    _ = await world.planner.send(.calendarWeek([]), at: world.at(1, 13))
    #expect(await world.planner.send(.undo, at: world.at(1, 13)) == .done)
  }

  @Test func neitherTheChangeNorItsUndoingIsListed() async {
    let (world, before) = await setUp()
    let history = world.planner.history()
    for command in [
      PlanCommand.setLine(.dimLights, TimeOfDay(21, 0), ends: nil), .remove(.dimLights),
      .add(.lastCoffee), .setLine(.lock, TimeOfDay(23, 0), ends: nil),
    ] {
      let lock = world.lockTime
      _ = await world.planner.send(command, at: world.at(1, 13))
      #expect(await world.planner.send(.undo, at: world.at(1, 13)) == .done, "\(command)")
      #expect(lines(world) == before, "\(command)")
      #expect(world.planner.history() == history, "\(command)")
      #expect(world.lockTime == lock, "\(command)")
    }
  }

  @Test func onlyTheLastThingCanBeTakenBackAndOnlyOnce() async {
    let (world, _) = await setUp()
    _ = await world.planner.send(.remove(.dimLights), at: world.at(1, 13))
    await world.tell(.health, "no", at: world.at(1, 13))
    #expect(await world.planner.send(.undo, at: world.at(1, 13)) == .expired)
    _ = await world.planner.send(.add(.dimLights), at: world.at(1, 13))
    _ = await world.planner.send(.undo, at: world.at(1, 13))
    #expect(await world.planner.send(.undo, at: world.at(1, 13)) == .expired)
  }

  @Test func aLineTheLockMovedInFrontOfStaysThatEvening() async {
    let (world, _) = await setUp()
    _ = await world.planner.send(
      .setLine(.dimLights, TimeOfDay(23, 0), ends: nil), at: world.at(1, 13))
    _ = await world.planner.send(
      .setLine(.lock, TimeOfDay(22, 30), ends: nil), at: world.at(1, 13))
    let line = world.planner.tonight(world.night(1))?.lines.first { $0.line.kind == .dimLights }
    #expect(line?.at == world.at(1, 23))
  }
}

@Suite struct AskedForMonthlyTests {
  private func due(after answer: String) async -> Bool? {
    let world = World()
    _ = await world.setUp()
    for day in 0..<14 { world.record(day) }
    await world.tell(.keptEightWeeks, answer, at: world.at(12, 13))
    return world.planner.facts(at: world.at(13, 12)).value(.reviewDue, at: world.at(13, 12))
  }

  @Test func theTwoAnswersChangeWhenSundayAsks() async {
    #expect(await due(after: "weekly") == true)
    #expect(await due(after: "monthly") == false)
  }
}
