import Foundation
import Promises
import StandIns
import Testing

@testable import PlanEngine

/// A yes to the steps before the clocks change, on a lock that keeps tonight's choices as the real one
/// does. The plan sends each step by itself, so it must never go over what someone chose.
private struct Phone {
  let world = World(first: Night(year: 2027, month: 3, day: 7))
  let lock: StandInLock
  let planner: Planner

  init() async throws {
    let calendar = world.calendar
    lock = StandInLock(People.losesTrack)
    planner = Planner(store: FakeStore.answered(), lock: lock, calendar: { calendar })
    _ = planner.plan(at: world.at(0, 12))
    let offer = try #require(planner.offer(at: world.at(1, 18)))
    #expect(offer.change.name == "clocksChange")
    #expect(await planner.send(.answer(offer.id, yes: true), at: world.at(1, 18)) == .done)
  }

  func tap(_ command: LockCommand, _ hour: Int, _ minute: Int = 0) async {
    let answer = await lock.send(command, at: world.at(4, hour, minute))
    if case .refused(let why, _) = answer { Issue.record("refused: \(why)") }
  }

  /// What the lock says, before and after the plan runs.
  func settle(_ hour: Int, _ minute: Int = 0) async -> (LockStatus, LockStatus) {
    let now = world.at(4, hour, minute)
    let before = lock.status(at: now)
    await planner.settle(at: now)
    return (before, lock.status(at: now))
  }
}

struct NothingAutomaticGoesOverTheirChoice {
  @Test func leftAloneTheStepReachesTheLock() async throws {
    let phone = try await Phone()
    let (before, after) = await phone.settle(18)
    #expect(try #require(after.span).lock < #require(before.span).lock)
  }

  @Test func aSkipStays() async throws {
    let phone = try await Phone()
    await phone.tap(.skipTonight, 17)
    let (before, after) = await phone.settle(18)
    #expect(after == before)
    #expect(after.state == .skipped)
  }

  @Test(arguments: [nil, 1])
  func aPauseStays(_ days: Int?) async throws {
    let phone = try await Phone()
    let until = days.map { phone.world.at(4 + $0, 12) }
    await phone.tap(.pause(.chosen, until: until), 17)
    let (before, after) = await phone.settle(18)
    #expect(after == before)
  }

  @Test func aLaterLockStays() async throws {
    let phone = try await Phone()
    await phone.tap(.lockLater(phone.world.at(4, 23, 55)), 18)
    let (before, after) = await phone.settle(19)
    #expect(after == before)
  }

  @Test func anEarlierLockOfTheirOwnStays() async throws {
    let phone = try await Phone()
    await phone.tap(.lockNow(from: .app), 21)
    let (before, after) = await phone.settle(21, 5)
    #expect(after == before)
  }

  @Test func theUsualTimeChosenBackAfterAStepStays() async throws {
    let phone = try await Phone()
    _ = await phone.settle(18)
    await phone.tap(.useUsualTonight, 19)
    let (before, after) = await phone.settle(20)
    #expect(after == before)
  }

  @Test func aLockThatHasBegunIsLeftAlone() async throws {
    let phone = try await Phone()
    let (before, after) = await phone.settle(23, 30)
    #expect(after == before)
  }

  /// Taking back an agreed step must not take back what they chose since.
  @Test(arguments: [LockCommand.skipTonight, .pause(.chosen, until: nil)])
  func takingAStepBackLeavesTheirChoice(_ command: LockCommand) async throws {
    let phone = try await Phone()
    _ = await phone.settle(18)
    await phone.tap(command, 19)
    let now = phone.world.at(4, 20)
    let before = phone.lock.status(at: now)
    _ = await phone.planner.send(.set(.ill, true), at: now)
    #expect(phone.lock.status(at: now) == before)
  }
}
