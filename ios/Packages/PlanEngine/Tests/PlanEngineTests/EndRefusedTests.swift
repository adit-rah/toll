import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Ending shifts or Ramadan when the lock won't take the old hours.
@Suite struct EndRefusedTests {
  private let shifts = Shifts(
    byWeekday: [1: .off, 2: .night, 3: .night, 4: .off, 5: .day, 6: .day, 7: .off],
    times: [
      .day: .init(asleep: .init(22), awake: .init(6)),
      .night: .init(asleep: .init(9), awake: .init(16)),
      .off: .init(asleep: .init(0), awake: .init(8)),
    ])

  private func ramadan(_ first: Night) -> Ramadan {
    Ramadan(
      first: first, suhoor: .init(5, 10), backToSleep: .init(6, 15), up: .init(8, 30),
      lock: .init(23, 30), secondLockName: "Back to sleep")
  }

  private func world() async -> World {
    let world = World()
    _ = await world.setUp()
    return world
  }

  private let no = PlanAnswer.notApplied(.tooManyLockTimes)

  private func facts(_ world: World, _ day: Int) -> Facts {
    world.planner.facts(at: world.at(day, 13))
  }

  private let later = PlanCommand.usualTimes(
    asleep: .init(0, 30), awake: .init(8, 30), weekend: false)

  /// Sleep times corrected in Ramadan are for after it: the lock keeps the times it has for it.
  @Test func newSleepTimesDontMoveRamadansLock() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.ramadan(ramadan(world.night(3))), at: world.at(2, 13))
    let held = try #require(world.lock.usual())
    #expect(await world.planner.send(later, at: world.at(6, 13)) == .done)
    #expect(world.lock.usual() == held)
    _ = await world.planner.send(.set(.ramadan, false), at: world.at(8, 13))
    let after = try #require(world.lock.usual())
    #expect(after != before && after != held)
  }

  @Test func newSleepTimesDontMoveTheLockOffTheShifts() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.shifts(shifts), at: world.at(2, 13))
    let held = try #require(world.lock.usual())
    #expect(await world.planner.send(later, at: world.at(6, 13)) == .done)
    #expect(world.lock.usual() == held)
    _ = await world.planner.send(.set(.shifts, false), at: world.at(8, 13))
    let after = try #require(world.lock.usual())
    #expect(after != before && after != held)
  }

  @Test func shiftsStayUntilTheLockTakesTheOldHours() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.shifts(shifts), at: world.at(2, 13))
    world.lock.refuseOnce { _ in true }
    #expect(await world.planner.send(.set(.shifts, false), at: world.at(5, 13)) == no)
    #expect(facts(world, 5).value(.shifts, at: world.at(5, 13)) != nil)
    #expect(world.planner.situation(at: world.at(5, 13)).contains(.shifts))
    #expect(await world.planner.send(.set(.shifts, false), at: world.at(5, 13)) == .done)
    #expect(world.lock.usual() == before)
  }

  @Test(arguments: [false, true]) func ramadanStaysUntilTheLockHasTakenAllOfIt(
    halfway: Bool
  ) async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.ramadan(ramadan(world.night(3))), at: world.at(2, 13))
    world.lock.refuseOnce { !halfway || $0 == .deleteDaytime(Ramadan.secondLockID) }
    #expect(await world.planner.send(.set(.ramadan, false), at: world.at(6, 13)) == no)
    #expect(world.planner.situation(at: world.at(6, 13)).contains(.ramadan))
    #expect(await world.planner.send(.set(.ramadan, false), at: world.at(6, 13)) == .done)
    #expect(world.lock.usual() == before)
    #expect(world.lock.sent.last == .deleteDaytime(Ramadan.secondLockID))
    #expect(!world.planner.situation(at: world.at(6, 13)).contains(.ramadan))
  }

  @Test func ramadanThatIsOverIsTriedAgainAtTheNextLook() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.ramadan(ramadan(world.night(3))), at: world.at(2, 13))
    world.lock.refuseOnce { _ in true }
    await world.planner.settle(at: world.at(32, 13))
    #expect(world.lock.usual() != before)
    await world.planner.settle(at: world.at(32, 14))
    #expect(world.lock.usual() == before)
  }

  @Test func newTimesForShiftsAndRamadanWaitForTheOldOnesToComeOff() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.ramadan(ramadan(world.night(3))), at: world.at(2, 13))
    let held = world.lock.usual()
    for command in [PlanCommand.shifts(shifts), .ramadan(ramadan(world.night(8)))] {
      world.lock.refuseOnce { _ in true }
      #expect(await world.planner.send(command, at: world.at(4, 13)) == no)
      #expect(world.lock.usual() == held)
    }
    _ = await world.planner.send(.set(.ramadan, false), at: world.at(5, 13))
    #expect(world.lock.usual() == before)
  }

  @Test(arguments: [PlanCommand.startOver, .forgetEverything])
  func nothingIsForgottenWhileTheLockHoldsTheirHours(command: PlanCommand) async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.shifts(shifts), at: world.at(2, 13))
    world.lock.refuseOnce { _ in true }
    #expect(await world.planner.send(command, at: world.at(5, 13)) == no)
    _ = await world.planner.send(.set(.shifts, false), at: world.at(5, 13))
    #expect(world.lock.usual() == before)
  }
}
