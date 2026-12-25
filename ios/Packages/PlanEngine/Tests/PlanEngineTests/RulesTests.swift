import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Four good weeks' worth of a week: held every night.
private func goodWeek(_ world: World, from day: Int) {
  for night in day..<(day + 7) { world.record(night) }
}

private func offer(_ world: World, _ day: Int) -> PlanOffer? {
  world.planner.offer(at: world.at(day, 10))
}

private func isEarlier(_ change: PlanChange?) -> Bool {
  switch change {
  case .earlier, .earlyStart, .clocksChange: true
  default: false
  }
}

struct Offering {
  @Test func nothingMovesWithoutAYes() async throws {
    let world = World()
    _ = await world.setUp()
    let lock = world.lockTime
    goodWeek(world, from: 0)
    let asked = try #require(offer(world, 7))
    #expect(asked.change == .earlier(lock: .init(23, 55)))
    #expect(world.lockTime == lock)
    #expect(offer(world, 7)?.id == asked.id)
    _ = await world.planner.send(.answer(asked.id, yes: false), at: world.at(7, 10))
    #expect(world.lockTime == lock)
    #expect(offer(world, 7) == nil)
    #expect(world.planner.history().first?.what == .kept(asked.change))
  }

  @Test func aYesTheLockRefusesChangesNothing() async throws {
    let world = World()
    _ = await world.setUp()
    goodWeek(world, from: 0)
    let asked = try #require(offer(world, 7))
    world.lock.refuse(true)
    let answer = await world.planner.send(.answer(asked.id, yes: true), at: world.at(7, 10))
    #expect(answer == .notApplied(.tooManyLockTimes))
    #expect(offer(world, 7) == asked)
  }

  @Test func anOldOfferHasExpired() async throws {
    let world = World()
    _ = await world.setUp()
    goodWeek(world, from: 0)
    let asked = try #require(offer(world, 7))
    let late = await world.planner.send(.answer(asked.id, yes: true), at: world.at(15, 10))
    #expect(late == .expired)
  }

  @Test func aLineSetByHandStaysFourWeeks() async throws {
    let world = World()
    _ = await world.setUp()
    let now = world.at(0, 15)
    _ = await world.planner.send(.setLine(.lock, .init(23, 30), ends: nil), at: now)
    for week in 0..<4 {
      goodWeek(world, from: week * 7)
      #expect(offer(world, week * 7 + 7) == nil || week == 3)
      if week < 3 {
        #expect(world.planner.holdingStill(at: world.at(week * 7 + 7, 10)) == .theyChoseByHand)
      }
      #expect(world.lockTime == .init(23, 30))
    }
    #expect(world.planner.plan(at: now)?.line(.lock)?.byHand == true)
  }

  @Test func aSleepTimeAfterTheLockNeedsANewTime() async {
    let world = World()
    _ = await world.setUp()
    let answer = await world.planner.send(
      .setLine(.tomorrowsTasks, .init(0, 45), ends: nil), at: world.at(0, 15))
    #expect(answer == .needsANewTime(.tomorrowsTasks))
  }

  @Test func goingBackWhenItDoesNotHelp() async throws {
    let world = World()
    var nights = await world.setUp()
    let start = try #require(world.lockTime)
    var changes: [PlanChange] = []
    for week in 0..<8 {
      goodWeek(world, from: week * 7)
      nights += (week * 7..<week * 7 + 7).map { world.sleep($0, .init(0, 40), .init(7)) }
      world.planner.read(nights: nights, at: world.at(week * 7 + 7, 9))
      if let asked = offer(world, week * 7 + 7) {
        changes.append(asked.change)
        _ = await world.planner.send(.answer(asked.id, yes: true), at: world.at(week * 7 + 7, 10))
      }
    }
    #expect(changes.last == .goBack(lock: start))
    #expect(world.lockTime == start)
  }

  @Test(arguments: [KeepsUp.troubleSleeping])
  func troubleSleepingNeverGetsAnEarlierLockOrASleepTime(_ keeps: KeepsUp) async {
    let world = World()
    _ = await world.setUp(keepsUp: [keeps])
    await world.tell(.troubleHowOften, "often", at: world.at(0, 14))
    for week in 1...4 {
      goodWeek(world, from: (week - 1) * 7)
      #expect(!isEarlier(offer(world, week * 7)?.change))
    }
    world.planner.calendarTimes(
      lastEnd: nil, firstStart: world.at(30, 6), at: world.at(29, 18))
    #expect(world.planner.offer(at: world.at(29, 18)) == nil)
    let now = world.at(29, 18)
    #expect(world.planner.facts(at: now)[.asleep]?.value == nil)
    let reasons = world.planner.plan(at: now)?.lines.map(\.reason) ?? []
    #expect(!reasons.contains { if case .beforeSleep = $0 { true } else { false } })
  }

  @Test func aNewHealthAnswerStopsAnOfferThatWasWaiting() async throws {
    let world = World()
    _ = await world.setUp()
    goodWeek(world, from: 0)
    let asked = try #require(offer(world, 7))
    await world.tell(.health, "yes", at: world.at(7, 10))
    #expect(offer(world, 7) == nil)
    let answer = await world.planner.send(.answer(asked.id, yes: true), at: world.at(7, 11))
    #expect(answer == .expired)
  }

  @Test func underEighteenIsJustTheLock() async {
    let world = World()
    _ = await world.setUp()
    await world.tell(.under18, "yes", at: world.at(0, 14))
    goodWeek(world, from: 0)
    #expect(offer(world, 7) == nil)
    let kinds = world.planner.plan(at: world.at(7, 10))?.lines.map(\.kind) ?? []
    #expect(Set(kinds) == [.lock, .unlock])
  }

  @Test func aDaySleeperIsNeverAskedToLockEarlier() async throws {
    let world = World()
    var nights = (-28..<0).map { world.sleep($0, .init(9), .init(16)) }
    world.planner.read(nights: nights, at: world.at(0, 8))
    #expect(world.planner.questions(at: world.at(0, 8)).first == .sleepsInDay)
    #expect(await world.tell(.start, "yes", at: world.at(0, 8)) == .needsANewTime(.lock))
    await world.tell(.sleepsInDay, "yes", at: world.at(0, 8))
    #expect(world.lockTime == .init(8, 30))
    for week in 0..<3 {
      goodWeek(world, from: week * 7)
      nights += (week * 7..<week * 7 + 7).map { world.sleep($0, .init(9), .init(16)) }
      world.planner.read(nights: nights, at: world.at(week * 7 + 7, 18))
      #expect(!isEarlier(world.planner.offer(at: world.at(week * 7 + 7, 18))?.change))
    }
    let tonight = try #require(world.planner.tonight(world.night(1)))
    let lock = try #require(tonight.lines.first { $0.line.kind == .lock }).at
    let unlock = try #require(tonight.lines.first { $0.line.kind == .unlock }).at
    #expect(unlock.timeIntervalSince(lock) == 7.5 * 3600)
  }

  @Test func anOfferedLockIsNeverOverSixHoursEarlyOrFourteenLong() {
    let world = World(lock: FakeLock(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    let now = world.at(2, 12)
    let allowed = { (change: PlanChange) in
      world.planner.read(at: now) { $0.allows(change) }
    }
    #expect(allowed(.earlier(lock: .init(22, 45))))
    #expect(!allowed(.goBack(lock: .init(16, 30))))
    #expect(!allowed(.lockLater(.init(16))))
    #expect(!allowed(.steadyMornings(wake: .init(14), weekendWake: .init(14))))
    #expect(!allowed(.earlyStart(Span(lock: world.at(2, 16), unlock: world.at(3, 7)))))
  }

  @Test func forgettingTimesStartsThemAgain() async {
    let world = World()
    let nights = await world.setUp()
    let now = world.at(0, 15)
    #expect(world.planner.facts(at: now)[.asleep]?.value != nil)
    _ = await world.planner.send(.forget(fact: FactKey<TimeOfDay>.asleep.id), at: now)
    world.planner.read(nights: nights, at: now)
    #expect(world.planner.facts(at: now)[.asleep]?.value == nil)
    #expect(world.lockTime != nil)
  }

  @Test func forgettingEverythingLeavesOnlyTheLock() async {
    let world = World()
    _ = await world.setUp(keepsUp: [.losesTrack])
    let now = world.at(0, 15)
    let lock = world.lockTime
    _ = await world.planner.send(.forgetEverything, at: now)
    #expect(world.lockTime == lock)
    #expect(world.planner.facts(at: now)[.asleep]?.value == nil)
    #expect(world.planner.plan(at: now)?.line(.reminder) == nil)
    #expect(world.planner.history().isEmpty)
  }
}
