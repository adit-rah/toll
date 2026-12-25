import Foundation
import Promises
import Testing

@testable import PlanEngine

extension World {
  fileprivate func send(_ command: PlanCommand) async {
    _ = await planner.send(command, at: at(0, 12))
  }
}

@Suite struct AlarmStaysTests {
  static let situations: [Situation] = [
    .justTheLock, .shifts, .newBaby, .hardTime, .ill, .away, .somethingBig, .ramadan,
    .troubleSleeping, .healthCaution,
  ]

  private func typed(_ world: World) async {
    await world.send(.usualTimes(asleep: .init(23, 30), awake: .init(7, 0), weekend: false))
  }

  @Test(arguments: situations)
  func noSituationTakesOutAnAlarmOrMovesIt(_ situation: Situation) async {
    let world = World()
    await typed(world)
    await world.send(.told(question: "wakes", answers: ["alarm"]))
    await world.send(.set(situation, true))
    let now = world.at(0, 13)
    #expect(world.planner.plan(at: now)?.line(.alarm)?.time == TimeOfDay(7, 0))
    let tonight = world.planner.tonight(world.night(0))
    #expect(tonight?.lines.contains { $0.line.kind == .alarm } == true)
  }

  @Test(arguments: situations)
  func aTypedWakeUpHoldsUnderChosenLockTimes(_ situation: Situation) async {
    let world = World()
    await typed(world)
    await world.send(.told(question: "wakes", answers: ["alarm"]))
    let hours = UsualHours.Hours(lock: .init(22, 0), unlock: .init(9, 0))
    await world.send(.lockTimes(UsualHours(every: hours)))
    await world.send(.set(situation, true))
    let line = world.planner.plan(at: world.at(0, 13))?.line(.alarm)
    #expect(line?.time == TimeOfDay(7, 0))
  }

  @Test(arguments: [Situation.justTheLock, .newBaby])
  func leftOutOnlyBecauseTheyNeverChoseOrTookItOut(_ situation: Situation) async {
    let world = World()
    await typed(world)
    await world.send(.set(situation, true))
    let why = { world.planner.plan(at: world.at(0, 13))?.leftOut.first { $0.kind == .alarm }?.why }
    #expect(why() == .notAsked)
    await world.send(.remove(.alarm))
    #expect(why() == .theyRemovedIt)
  }
}

@Suite struct MorningFactsTests {
  @Test func theHealthAnswerIsAlwaysThere() async {
    let world = World(store: FakeStore())
    let now = world.at(0, 13)
    #expect(world.planner.facts(at: now).value(.healthAnswer, at: now) == .notAsked)
    await world.send(.told(question: "health", answers: ["no"]))
    #expect(world.planner.facts(at: now).value(.healthAnswer, at: now) == .clear)
    await world.send(.forget(fact: "health.answer"))
    #expect(world.planner.facts(at: now).value(.healthAnswer, at: now) == .notAsked)
  }

  private func nights(_ count: Int, from: SleepDay.From) -> World {
    let world = World()
    let days = (0..<count).filter { $0 != count - 3 }.map {
      world.sleep($0, .init(23, 0), .init(7, 0), from: from)
    }
    world.planner.read(nights: days, at: world.at(count, 13))
    return world
  }

  @Test func wakeUpsAreTheLastFourteenNightsATrackerSaw() {
    let world = nights(20, from: .sleep)
    let now = world.at(20, 13)
    let found = world.planner.facts(at: now).value(.recentWakeUps, at: now)
    #expect(found?.map(\.night) == (6..<20).filter { $0 != 17 }.map(world.night))
    #expect(found?.last?.time == TimeOfDay(7, 0))
  }

  @Test func stepsAndHiddenTimesGiveNone() async {
    let steps = nights(10, from: .steps)
    let now = steps.at(10, 13)
    #expect(steps.planner.facts(at: now).value(.recentWakeUps, at: now) == nil)
    let hidden = nights(10, from: .sleep)
    _ = await hidden.planner.send(.set(.newBaby, true), at: now)
    #expect(hidden.planner.facts(at: now).value(.recentWakeUps, at: now) == nil)
  }
}

@Suite struct EarlyStartMorningTests {
  /// Typed sleep times, an alarm, and a yes to starting early on the third morning.
  private func agreed(_ world: World, alarm: TimeOfDay? = nil) async throws {
    _ = await world.planner.send(
      .usualTimes(asleep: .init(23, 40), awake: .init(7, 0), weekend: false), at: world.at(0, 13))
    let command: PlanCommand = alarm.map { .setLine(.alarm, $0, ends: nil) } ?? .add(.alarm)
    _ = await world.planner.send(command, at: world.at(0, 14))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: nil, firstStart: world.at(3, 7, 30), at: now)
    let offer = try #require(world.planner.offer(at: now))
    #expect(await world.planner.send(.answer(offer.id, yes: true), at: now) == .done)
  }

  private func ring(_ world: World) -> TimeOfDay? {
    world.planner.tonight(world.night(2))?.lines.first { $0.line.kind == .alarm }?.line.time
  }

  @Test func theMorningHoldsThroughASituationAndGoesOnlyWithNoAlarm() async throws {
    let world = World()
    try await agreed(world)
    _ = await world.planner.send(.set(.ill, true), at: world.at(2, 19))
    #expect(ring(world) == TimeOfDay(6, 30))
    _ = await world.planner.send(.remove(.alarm), at: world.at(2, 20))
    #expect(ring(world) == nil)
  }

  @Test func anAlarmAlreadyEarlierIsNotMadeLater() async throws {
    let world = World()
    try await agreed(world, alarm: .init(6, 0))
    #expect(ring(world) == TimeOfDay(6, 0))
  }
}
