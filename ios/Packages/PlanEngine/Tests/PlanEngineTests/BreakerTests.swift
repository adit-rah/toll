import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Hands out "can't be read just now" until told otherwise, as a locked phone does.
private final class LockedStore: PlanStore, @unchecked Sendable {
  // Only one test touches it, in order.
  let held = FakeStore()
  var locked = false
  func read() -> PlanStored { locked ? .unreadable : held.read() }
  func write(_ data: Data) { held.write(data) }
  func delete() { held.delete() }
}

struct BreakerTests {
  @Test(arguments: [PlanQuestion.under18, .health, .justTheLock])
  func justTheLockIsToldNoSleepTime(_ question: PlanQuestion) async throws {
    let world = World()
    _ = await world.setUp()
    await world.tell(question, "yes", at: world.at(0, 14))
    let line = try #require(world.planner.plan(at: world.at(0, 15))?.line(.lock))
    #expect(!PlanWords.reason(line).text.contains("fall asleep"))
  }

  /// Weekends typed 3 hours later: whatever is offered, no night may end up under 7 hours.
  @Test func steadyMorningsNeverCutsAWeekendNightShort() async throws {
    let world = World()
    let start = world.at(0, 13)
    _ = await world.planner.send(
      .usualTimes(asleep: .init(23, 40), awake: .init(7), weekend: false), at: start)
    _ = await world.planner.send(
      .usualTimes(asleep: .init(2, 40), awake: .init(10), weekend: true), at: start)
    for day in 0..<7 { world.record(day) }
    let now = world.at(7, 10)
    if let offer = world.planner.offer(at: now) {
      _ = await world.planner.send(.answer(offer.id, yes: true), at: now)
    }
    let week = try #require(world.lock.usual()?.byWeekday)
    #expect(week.count == 7)
    for (weekday, night) in week {
      #expect(
        night.lock.forward(to: night.unlock) >= 7 * 60,
        "day \(weekday): lock \(PlanWords.time(night.lock)), wake \(PlanWords.time(night.unlock))")
    }
  }

  @Test func aNoToTheClockStepsIsNotAskedAgain() async throws {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await world.setUp()
    let offer = try #require(world.planner.offer(at: world.at(1, 18)))
    _ = await world.planner.send(.answer(offer.id, yes: false), at: world.at(1, 18))
    #expect(world.planner.offer(at: world.at(2, 18)) == nil)
    #expect(world.planner.offer(at: world.at(3, 18)) == nil)
  }

  @Test func aDaySleeperIsNotAskedToLockEarlierForTheClocks() async {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    await world.tell(.sleepsInDay, "yes", at: world.at(0, 13))
    _ = await world.planner.send(
      .usualTimes(asleep: .init(9), awake: .init(16, 30), weekend: false), at: world.at(0, 13))
    #expect(world.planner.offer(at: world.at(1, 18)) == nil)
  }

  /// Sleep that never follows, and a usual time forgotten after 2 steps: the way back still comes,
  /// and the night doesn't keep moving unchecked.
  @Test func forgettingTheUsualTimeKeepsTheCheckOnAnEarlierNight() async {
    let world = World()
    var nights = await world.setUp()
    var offered: [String] = []
    for week in 0..<16 {
      for day in (week * 7)..<(week * 7 + 7) {
        world.record(day)
        nights.append(world.sleep(day, .init(0, 40), .init(7)))
      }
      let now = world.at((week + 1) * 7, 10)
      world.planner.read(nights: nights, at: now)
      if week == 2 { _ = await world.planner.send(.forget(fact: "asleep"), at: now) }
      if let offer = world.planner.offer(at: now) {
        offered.append(offer.change.name)
        _ = await world.planner.send(.answer(offer.id, yes: true), at: now)
      }
    }
    #expect(offered.contains("goBack"), "\(offered)")
  }

  @Test func afterGoingBackNewTypedTimesBringNoEarlierNight() async {
    let world = World()
    let asleep = TimeOfDay(0, 40)
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: .init(7), weekend: false), at: world.at(0, 13))
    var offered: [String] = []
    for week in 0..<10 {
      for day in (week * 7)..<(week * 7 + 7) { world.record(day) }
      let now = world.at((week + 1) * 7, 10)
      if world.planner.questions(at: now).contains(.sooner) {
        await world.tell(.sooner, "same", at: now)
      }
      if let offer = world.planner.offer(at: now) {
        offered.append(offer.change.name)
        _ = await world.planner.send(.answer(offer.id, yes: true), at: now)
        if case .goBack = offer.change {
          // They fix their wake-up time by 10 minutes.
          _ = await world.planner.send(
            .usualTimes(asleep: asleep, awake: .init(7, 10), weekend: false), at: now)
        }
      }
    }
    let after = offered.drop { $0 != "goBack" }.dropFirst()
    #expect(offered.contains("goBack"))
    #expect(!after.contains("earlier"), "\(offered)")
  }

  /// Same bedtime every night, 2 hours later up on weekends.
  @Test func aWeekendLieInIsNotCalledALaterNight() async throws {
    let world = World()
    let nights = (-28..<0).map {
      world.sleep($0, .init(23, 40), world.isWeekend($0) ? .init(9) : .init(7))
    }
    world.planner.read(nights: nights, at: world.at(0, 13))
    await world.tell(.start, "yes", at: world.at(0, 13))
    // As a lock that was set with the same times every night.
    world.lock.change(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7))))
    for day in 0..<21 { world.record(day) }
    let now = world.at(21, 10)
    world.planner.read(
      nights: nights
        + (0..<21).map {
          world.sleep($0, .init(23, 40), world.isWeekend($0) ? .init(9) : .init(7))
        }, at: now)
    // Their bedtime never moves, so there's no later weekend lock to offer.
    guard let offer = world.planner.offer(at: now), case .weekends(let lock, _) = offer.change
    else { return }
    Issue.record("offered a later weekend")
    let words = world.planner.words(for: offer, name: "The app", at: now)
    #expect(lock != TimeOfDay(23, 10), "\(words.title.text) / \(words.accept.text)")
    #expect(words.detail?.text.contains("1 hour later") != true, "\(words.detail?.text ?? "")")
  }

  /// A lock that was there before the plan, later on weekends than their sleep is.
  @Test func aWeekendReasonIsTrueOfTheirNights() async throws {
    let world = World(
      lock: FakeLock(
        UsualHours(
          weeknights: .init(lock: .init(23, 10), unlock: .init(7)),
          weekend: .init(lock: .init(1, 30), unlock: .init(10)))))
    let nights = (-28..<0).map { world.sleep($0, .init(23, 40), .init(7)) }
    world.planner.read(nights: nights, at: world.at(0, 13))
    let weekend = try #require(world.planner.plan(at: world.at(0, 13))?.weekend)
    for line in weekend where line.kind == .lock || line.kind == .unlock {
      #expect(line.reason == .theyChose, "\(line.kind): \(PlanWords.reason(line).text)")
    }
  }

  @Test(arguments: [Calendar.Identifier.buddhist, .japanese, .islamicUmmAlQura])
  func anotherCalendarGivesTheSamePlan(_ identifier: Calendar.Identifier) throws {
    let world = World()
    let nights = (-28..<0).map { world.sleep($0, .init(23, 40), .init(7)) }
    let now = world.at(0, 13)
    world.planner.read(nights: nights, at: now)
    var other = Calendar(identifier: identifier)
    other.timeZone = world.calendar.timeZone
    let held = other
    let planner = Planner(store: FakeStore(), lock: FakeLock(), calendar: { held })
    planner.read(nights: nights, at: now)
    #expect(planner.plan(at: now) == world.planner.plan(at: now))
  }

  @Test func theLockTimeTheClocksSkipIsTheNextOneThereIs() throws {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: .init(2, 30), unlock: .init(10)))))
    let tonight = try #require(world.planner.tonight(Night(year: 2027, month: 3, day: 13)))
    let lock = try #require(tonight.lines.first { $0.line.kind == .lock })
    #expect(TimeOfDay(of: lock.at, in: world.calendar) == TimeOfDay(3))
  }

  @Test func aFileThatCouldNotBeReadAtLaunchIsReadLater() async {
    let store = LockedStore()
    let lock = FakeLock()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let held = calendar
    let world = World()
    let first = Planner(store: store, lock: lock, calendar: { held })
    _ = await first.send(
      .told(question: "keepsUp", answers: [KeepsUp.troubleSleeping.rawValue]), at: world.at(0, 13))
    store.locked = true
    let second = Planner(store: store, lock: lock, calendar: { held })
    store.locked = false
    #expect(second.situation(at: world.at(0, 15)).contains(.troubleSleeping))
  }
}
