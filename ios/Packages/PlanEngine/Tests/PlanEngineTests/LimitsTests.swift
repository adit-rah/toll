import Foundation
import Promises
import Testing

@testable import PlanEngine

private let usual = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))

struct KeptFromHarm {
  private func typed(_ asleep: TimeOfDay, _ wake: TimeOfDay, in world: World) async {
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: wake, weekend: false), at: world.at(0, 13))
  }

  /// Someone who sleeps 7 hours 20 isn't offered a later lock that would leave 7.
  @Test func aLateEventNeverShortensANightBelowWhatTheySleep() async {
    let world = World()
    await typed(.init(23, 40), .init(7), in: world)
    world.planner.calendarTimes(lastEnd: world.at(2, 23, 30), firstStart: nil, at: world.at(2, 18))
    #expect(world.planner.offer(at: world.at(2, 18)) == nil)
  }

  @Test func aLateEventAlsoNamesTheEarlyStart() async throws {
    let world = World(lock: FakeLock(usual))
    let now = world.at(2, 18)
    world.planner.calendarTimes(
      lastEnd: world.at(2, 23, 30), firstStart: world.at(3, 7, 30), at: now)
    let offer = try #require(world.planner.offer(at: now))
    let detail = world.planner.words(for: offer, name: "Name", at: now).detail?.text
    #expect(
      detail == "You have an event until 11:30 pm. You have something at 7:30 am tomorrow.")
  }

  @Test func aTypedTimeIsNeverCalledTheirUsualSleep() async throws {
    let world = World()
    await typed(.init(23, 40), .init(7), in: world)
    let lines = try #require(world.planner.plan(at: world.at(0, 14))).lines
    for line in lines where line.kind == .lock || line.kind == .unlock {
      #expect(PlanWords.reason(line).text == "The time you gave")
    }
  }

  @Test func stepsAreNeverCalledSleep() async throws {
    let world = World()
    _ = await world.setUp(from: .steps)
    let line = try #require(world.planner.plan(at: world.at(0, 14))?.line(.lock))
    #expect(PlanWords.reason(line).text == "From when your steps stop and start")
  }

  @Test func someoneWhoLiesAwakeGetsNoClockSteps() async {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await world.setUp()
    await world.tell(.lieAwake, "yes", at: world.at(0, 14))
    #expect(world.planner.offer(at: world.at(1, 18)) == nil)
  }

  /// Short of sleep, up late, and 3 hours later on weekends: a steady morning would cost them.
  @Test func aShortSleeperKeepsTheirWeekendMorning() async {
    let keeps: Set<KeepsUp> = [.notSleepyYet]
    #expect(
      AnswerRules.first(keeps, lieAwake: nil, sleepMinutes: 380, weekendWakeLater: 180)
        != .steadyMornings)
    #expect(
      AnswerRules.first(keeps, lieAwake: nil, sleepMinutes: 380, weekendWakeLater: 60)
        == .steadyMornings)
  }

  @Test func aLockedPhoneGetsNoSleepTimeAndNoOffer() async throws {
    let world = World(lock: FakeLock(usual), store: FakeStore(.unreadable))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: world.at(2, 23, 30), firstStart: nil, at: now)
    #expect(world.planner.offer(at: now) == nil)
    #expect(world.planner.facts(at: now)[.asleep]?.value == nil)
    let lines = try #require(world.planner.plan(at: now)).lines
    #expect(Set(lines.map(\.kind)) == [.lock, .unlock])
  }

  @Test func aLongerWaitIsNeverShortened() {
    var waits = State.Waits()
    let night = Night(year: 2027, month: 1, day: 20)
    waits.quiet(until: night)
    waits.quiet(until: Night(year: 2027, month: 1, day: 10))
    #expect(waits.quietUntil == night)
  }
}
