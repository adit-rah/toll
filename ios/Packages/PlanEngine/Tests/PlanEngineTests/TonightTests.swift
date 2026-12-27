import Foundation
import Promises
import Testing

@testable import PlanEngine

private let usual = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))

struct OneNightOnly {
  @Test func aLateEventMovesTonightAlone() async throws {
    let world = World(lock: FakeLock(usual))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: world.at(2, 23, 30), firstStart: nil, at: now)
    let asked = try #require(world.planner.offer(at: now))
    #expect(await world.planner.send(.answer(asked.id, yes: true), at: now) == .done)
    let midnight = world.at(3, 0)
    #expect(world.lock.sent == [.tonight(Span(lock: midnight, unlock: world.at(3, 7)))])
    #expect(world.lock.usual() == usual)
    #expect(world.planner.tonight(world.night(2))?.change == asked.change)
    #expect(world.planner.tonight(world.night(3))?.change == nil)
    #expect(world.planner.offer(at: now) == nil)
  }

  @Test func aNoIsNotAskedAgainThatNight() async throws {
    let world = World(lock: FakeLock(usual))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: nil, firstStart: world.at(3, 7, 30), at: now)
    let asked = try #require(world.planner.offer(at: now))
    #expect(asked.ends < world.at(2, 23, 10))
    _ = await world.planner.send(.answer(asked.id, yes: false), at: now)
    #expect(world.planner.offer(at: now) == nil)
    #expect(world.lock.sent.isEmpty)
  }

  @Test func theOfferGoesAtTheLock() {
    let world = World(lock: FakeLock(usual))
    world.planner.calendarTimes(lastEnd: world.at(2, 23, 30), firstStart: nil, at: world.at(2, 18))
    #expect(world.planner.offer(at: world.at(2, 23, 15)) == nil)
  }
}

struct WhatItSays {
  private func words(_ change: PlanChange) -> OfferWords {
    let world = World(lock: FakeLock(usual))
    let offer = PlanOffer(id: UUID(), change: change, ends: .distantFuture)
    return world.planner.words(for: offer, name: "Name", at: world.at(2, 18))
  }

  @Test func timesAreWrittenAsThePagesWriteThem() {
    #expect(PlanWords.time(.init(23, 10)) == "11:10 pm")
    #expect(PlanWords.time(.init(0)) == "midnight")
    #expect(PlanWords.time(.init(12)) == "noon")
    #expect(PlanWords.time(.init(0, 5)) == "12:05 am")
  }

  @Test func theReasonForALine() {
    let line = { (kind: PlanLineKind, reason: PlanReason) in
      PlanWords.reason(PlanLine(kind, at: .init(22), reason: reason)).text
    }
    #expect(line(.lock, .beforeSleep(minutes: 30)) == "30 minutes before you usually fall asleep")
    #expect(line(.dimLights, .beforeLock(minutes: 30)) == "30 minutes before the lock")
    #expect(line(.lastCoffee, .beforeLock(minutes: 500)) == "8 hours 20 minutes before the lock")
    #expect(line(.freeTime, .beforeLock(minutes: 40)) == "Your only free time")
  }

  @Test func anOffer() {
    let earlier = words(.earlier(lock: .init(22, 55)))
    #expect(earlier.title.text == "Lock at 10:55 pm from now on?")
    #expect(earlier.detail?.text == "Last week went well. Go to bed when you feel sleepy.")
    #expect(earlier.accept.text == "Lock at 10:55 pm")
    #expect(earlier.keep.text == "Keep 11:10 pm")
    let midnight = words(.lateEvent(lock: World().at(3, 0)))
    #expect(midnight.title.text == "Lock at midnight tonight?")
  }
}

struct WhatItKnows {
  @Test func lastNightIsGoneByTheNextEvening() async {
    let world = World()
    _ = await world.setUp()
    let morning = world.at(0, 9)
    #expect(world.planner.facts(at: morning)[.lastNightMinutes]?.value == 380)
    #expect(world.planner.facts(at: world.at(3, 9))[.lastNightMinutes]?.value == nil)
  }

  @Test func forgettingLastNightInTheAfternoonForgetsTheOneThatWas() async throws {
    let world = World()
    _ = await world.setUp()
    let afternoon = world.at(0, 15)
    let before = try #require(world.planner.facts(at: afternoon)[.recentWakeUps]?.value)
    #expect(world.planner.facts(at: afternoon)[.lastNightMinutes]?.value == 380)
    _ = await world.planner.send(.forget(fact: FactKey.lastNightMinutes.id), at: afternoon)
    let after = world.planner.facts(at: afternoon)
    #expect(after[.lastNightMinutes]?.value == nil)
    #expect(after[.recentWakeUps]?.value == before.dropLast())
    #expect(world.planner.kept.withLock { $0.state.forgotLast } == before.last?.night)
  }

  @Test func stepsAreAskedAboutRatherThanMeasured() async throws {
    let world = World()
    var nights = await world.setUp(from: .steps)
    for week in 0..<2 {
      for night in week * 7..<week * 7 + 7 {
        world.record(night)
        nights.append(world.sleep(night, .init(0, 40), .init(7), from: .steps))
      }
      let now = world.at(week * 7 + 7, 10)
      world.planner.read(nights: nights, at: now)
      let asked = try #require(world.planner.offer(at: now))
      _ = await world.planner.send(.answer(asked.id, yes: true), at: now)
    }
    let now = world.at(21, 10)
    #expect(world.planner.questions(at: now).contains(.sooner))
    #expect(world.planner.offer(at: now) == nil)
  }

  @Test func onlyTheReviewAndTheLockMakeASound() {
    #expect(!Reminders.notifies(.coffee))
    #expect(!Reminders.notifies(.lights))
    #expect(!Reminders.notifies(.task))
    #expect(Reminders.notifies(.lock))
  }
}
