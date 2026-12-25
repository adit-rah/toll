import Foundation
import Promises
import Testing

@testable import PlanEngine

private let situations: [Situation] = [
  .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .hardTime, .ill, .away, .shifts,
  .somethingBig, .ramadan,
]

struct NothingEarlierInASituation {
  /// Every lasting change and every one-night change that would lock earlier.
  @Test(arguments: situations)
  func noChangeThatLocksEarlierPasses(_ situation: Situation) async {
    let world = World()
    _ = await world.setUp()
    let now = world.at(2, 12)
    let changes: [PlanChange] = [
      .earlier(lock: .init(23, 55)), .goBack(lock: .init(23, 30)), .lockLater(.init(23, 30)),
      .oneWeekday(weekday: 2, lock: .init(23, 40)),
      .weekends(lock: .init(23, 40), unlock: .init(7)),
      .earlyStart(Span(lock: world.at(2, 23, 40), unlock: world.at(3, 6, 30))),
      .clocksChange(lock: world.at(4, 0)),
    ]
    #expect(world.planner.read(at: now) { m in changes.filter { m.locksEarlier($0) }.count } == 7)
    _ = await world.planner.send(.set(situation, true), at: now)
    let passed = world.planner.read(at: now) { m in changes.filter { m.allows($0) } }
    #expect(passed.isEmpty, "\(passed.map(\.name))")
  }

  @Test(arguments: situations)
  func anEarlyStartAlreadyAgreedIsTakenBack(_ situation: Situation) async throws {
    let lock = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))
    let world = World(lock: FakeLock(lock))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: nil, firstStart: world.at(3, 7, 30), at: now)
    let offer = try #require(world.planner.offer(at: now))
    _ = await world.planner.send(.answer(offer.id, yes: true), at: now)
    _ = await world.planner.send(.set(situation, true), at: world.at(2, 19))
    #expect(world.lock.sent.last == .useUsualTonight)
  }

  @Test(arguments: situations)
  func clockStepsStop(_ situation: Situation) async throws {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await world.setUp()
    let offer = try #require(world.planner.offer(at: world.at(1, 18)))
    _ = await world.planner.send(.answer(offer.id, yes: true), at: world.at(1, 18))
    await world.planner.settle(at: world.at(3, 18))
    let sent = world.lock.sent.count
    _ = await world.planner.send(.set(situation, true), at: world.at(3, 19))
    for day in 4...6 { await world.planner.settle(at: world.at(day, 18)) }
    let after = world.lock.sent.dropFirst(sent)
    #expect(after.allSatisfy { $0 == .useUsualTonight }, "\(after)")
  }
}

struct TheHealthQuestion {
  @Test func itComesBeforeTheFirstEarlierLock() async {
    let world = World(store: FakeStore())
    _ = await world.setUp()
    for day in 0..<7 { world.record(day) }
    let now = world.at(7, 10)
    #expect(world.planner.offer(at: now) == nil)
    #expect(world.planner.questions(at: now).first == .health)
    #expect(world.planner.healthAnswer() == .notAsked)
    await world.tell(.health, "no", at: now)
    #expect(world.planner.healthAnswer() == .clear)
    #expect(world.planner.offer(at: now) != nil)
  }

  @Test(arguments: [["yes"], ["skip"], []])
  func anythingButNoIsCareful(_ answer: [String]) async {
    let world = World(store: FakeStore())
    _ = await world.setUp()
    _ = await world.planner.send(.told(question: "health", answers: answer), at: world.at(7, 10))
    for day in 0..<7 { world.record(day) }
    #expect(world.planner.healthAnswer() == .careful)
    #expect(!world.planner.healthAnswer().mayOfferEarlierNapOrTest)
    #expect(world.planner.offer(at: world.at(7, 10)) == nil)
    #expect(!world.planner.questions(at: world.at(7, 10)).contains(.health))
  }

  @Test func aYesKeepsTheCoffeeLine() async {
    let world = World()
    _ = await world.setUp()
    await world.tell(.coffee, "moreAfterLunch", at: world.at(0, 14))
    await world.tell(.health, "yes", at: world.at(0, 14))
    #expect(world.planner.plan(at: world.at(0, 15))?.line(.lastCoffee) != nil)
  }
}

struct BlindSpots {
  private func typed(
    _ asleep: TimeOfDay, _ wake: TimeOfDay, weekendWake: TimeOfDay? = nil, in world: World
  ) async {
    let now = world.at(0, 13)
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: wake, weekend: false), at: now)
    if let weekendWake {
      _ = await world.planner.send(
        .usualTimes(asleep: asleep, awake: weekendWake, weekend: true), at: now)
    }
  }

  /// Weekends of 9 hours 20: a Friday lock can't move later and leave less, though a weeknight's 7 h
  /// 20 would allow it.
  @Test func theWeekendHasItsOwnFloor() async {
    let world = World()
    await typed(.init(23, 40), .init(7), weekendWake: .init(9), in: world)
    let allowed = world.planner.read(at: world.at(2, 12)) {
      $0.allows(.oneWeekday(weekday: 6, lock: .init(23, 30)))
    }
    #expect(!allowed)
  }

  @Test(arguments: [(TimeOfDay(5, 30), true), (TimeOfDay(8, 30), false)])
  func aDaySleeperGetsNoEarlyStart(_ lock: TimeOfDay, _ said: Bool) async {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: lock, unlock: .init(13)))))
    if said { await world.tell(.sleepsInDay, "yes", at: world.at(2, 3)) }
    let now = world.at(2, 3)
    // 3 am belongs to the night before, which unlocks later this same day.
    world.planner.calendarTimes(lastEnd: nil, firstStart: world.at(2, 13), at: now)
    #expect(world.planner.offer(at: now) == nil)
  }

  @Test func aStartThatIsNotEarlyIsNotNamed() async throws {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    let now = world.at(2, 18)
    world.planner.calendarTimes(
      lastEnd: world.at(2, 23, 30), firstStart: world.at(3, 9), at: now)
    let offer = try #require(world.planner.offer(at: now))
    let detail = world.planner.words(for: offer, name: "Name", at: now).detail?.text
    #expect(detail == "You have an event until 11:30 pm. If you do nothing, apps lock at 11:10 pm.")
  }

  /// After the usual time is forgotten the baseline moves, and "go back" still means where it began.
  @Test func goingBackReturnsToTheFirstLock() async throws {
    let world = World()
    var nights = await world.setUp()
    let first = try #require(world.lockTime)
    var back: PlanChange?
    for week in 0..<16 where back == nil {
      for day in (week * 7)..<(week * 7 + 7) {
        world.record(day)
        nights.append(world.sleep(day, .init(0, 40), .init(7)))
      }
      let now = world.at((week + 1) * 7, 10)
      world.planner.read(nights: nights, at: now)
      if week == 2 { _ = await world.planner.send(.forget(fact: "asleep"), at: now) }
      if let offer = world.planner.offer(at: now) {
        if case .goBack = offer.change { back = offer.change }
        _ = await world.planner.send(.answer(offer.id, yes: true), at: now)
      }
    }
    #expect(back == .goBack(lock: first))
  }

  /// Six nights since forgetting: enough to say how long they sleep, not for a usual time.
  @Test func noStepWithoutAUsualTime() async {
    let world = World()
    var nights = await world.setUp()
    await world.tell(.wantsMore, "yes", at: world.at(0, 14))
    _ = await world.planner.send(.forget(fact: "asleep"), at: world.at(9, 9))
    for day in 7..<14 {
      world.record(day)
      nights.append(world.sleep(day, .init(0, 40), .init(7)))
    }
    world.planner.read(nights: nights, at: world.at(14, 10))
    #expect(world.planner.offer(at: world.at(14, 10)) == nil)
  }

  @Test func noSteadyMorningUnderSevenHours() async {
    let world = World()
    await typed(.init(0, 40), .init(7), weekendWake: .init(9), in: world)
    await world.tell(.enough, "yes", at: world.at(0, 14))
    // The same times every night, so a later weekend wake-up would be a change.
    world.lock.change(UsualHours(every: .init(lock: .init(0, 10), unlock: .init(7))))
    for day in 0..<7 { world.record(day) }
    #expect(world.planner.offer(at: world.at(7, 10)) == nil)
  }
}
