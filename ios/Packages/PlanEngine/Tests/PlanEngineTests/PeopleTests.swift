import Foundation
import Promises
import StandIns
import Testing

@testable import PlanEngine

/// Sets a world up as this person would, with 4 weeks of their nights.
func setUp(_ person: Person, seed: UInt64 = 1) async -> World {
  let world = World(zone: person.timeZone)
  let now = world.at(0, 13)
  var dice = Dice(seed: seed)
  func near(_ time: TimeOfDay) -> TimeOfDay {
    time.adding(Int.random(in: -person.spread...person.spread, using: &dice))
  }
  let source: SleepDay.From? =
    switch person.from {
    case .sleep: .sleep
    case .steps: .steps
    case .typed: nil
    }
  if let source {
    world.planner.read(
      nights: (-28..<0).map { day in
        let later = world.isWeekend(day) ? person.weekendLater : 0
        return world.sleep(
          day, near(person.asleep).adding(later), near(person.awake).adding(later), from: source)
      }, at: now)
  }
  let keepsUp = person.keepsUp.map(\.rawValue).sorted()
  _ = await world.planner.send(
    .told(question: PlanQuestion.keepsUp.rawValue, answers: keepsUp), at: now)
  for situation in [Situation.justTheLock, .shifts, .newBaby, .troubleSleeping]
  where person.situation.contains(situation) {
    _ = await world.planner.send(.set(situation, true), at: now)
  }
  if source == nil {
    _ = await world.planner.send(
      .usualTimes(asleep: person.asleep, awake: person.awake, weekend: false), at: now)
  } else {
    await world.tell(.start, "yes", at: now)
  }
  // Nights too spread out to have a usual: they're asked to type their times.
  if world.lockTime == nil, world.planner.questions(at: now).first == .times {
    _ = await world.planner.send(
      .usualTimes(asleep: person.asleep, awake: person.awake, weekend: false), at: now)
  }
  if world.lockTime == nil, world.planner.questions(at: now).contains(.sleepsInDay) {
    await world.tell(.sleepsInDay, "yes", at: now)
  }
  return world
}

struct TwelvePeople {
  @Test(arguments: People.all)
  func getsAPlanThatHolds(_ person: Person) async throws {
    let world = await setUp(person)
    let now = world.at(0, 14)
    let plan = try #require(world.planner.plan(at: now))
    let lock = try #require(plan.line(.lock)?.time)
    let unlock = try #require(plan.line(.unlock)?.time)
    #expect((1...Numbers.longestLock).contains(lock.forward(to: unlock)))
    let tonight = try #require(world.planner.tonight(world.night(0)))
    #expect(tonight.lines.map(\.at) == tonight.lines.map(\.at).sorted())
    let locks = try #require(tonight.lines.first { $0.line.kind == .lock }).at
    let opens = try #require(tonight.lines.first { $0.line.kind == .unlock }).at
    #expect(opens > locks)
    for moment in tonight.lines
    where [.dimLights, .tomorrowsTasks, .reminder].contains(moment.line.kind) {
      #expect(moment.at < locks)
    }
    if !person.situation.intersection(Lines.lockOnly.union(Lines.quiet)).isEmpty {
      #expect(Set(plan.lines.map(\.kind)) == [.lock, .unlock])
      #expect(world.planner.offer(at: now) == nil)
    }
    if person.situation.contains(.troubleSleeping) {
      #expect(world.planner.facts(at: now)[.asleep]?.value == nil)
    }
  }

  @Test(arguments: People.all)
  func theSameDaysGiveTheSamePlan(_ person: Person) async {
    let one = await setUp(person)
    let two = await setUp(person)
    for day in [0, 7, 14] {
      #expect(one.planner.plan(at: one.at(day, 15)) == two.planner.plan(at: two.at(day, 15)))
      #expect(one.planner.offer(at: one.at(day, 10)) == two.planner.offer(at: two.at(day, 10)))
      #expect(one.planner.tonight(one.night(day)) == two.planner.tonight(two.night(day)))
    }
  }
}
