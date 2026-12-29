import Foundation
import Promises
import Testing

@testable import PlanEngine

/// What the plan is asking is among its facts, which is where the app looks for it.
@Suite struct PlanAsksFactTests {
  @Test func whatThePlanAsksIsAmongItsFacts() async {
    let world = World()
    _ = await world.setUp()
    let now = world.at(8, 13)
    let asked = world.planner.facts(at: now).value(.planAsks, at: now)
    #expect(asked == world.planner.questions(at: now))
    #expect(asked?.isEmpty == false)
  }
}

/// "Still tired after 4 weeks of 7 hours or more" needs both halves to be known.
@Suite struct SleptFourWeeksTests {
  private func slept(asleep: TimeOfDay) async -> Bool? {
    let world = World()
    _ = await world.setUp(asleep: asleep)
    let now = world.at(0, 13)
    return world.planner.facts(at: now).value(.sleptSevenForFourWeeks, at: now)
  }

  @Test func sevenHoursOrMoreForFourWeeks() async {
    #expect(await slept(asleep: .init(23, 30)) == true)
    #expect(await slept(asleep: .init(1)) == false)
  }
}

/// What "keep Saturday" rests on: how long work nights are, and how much later weekends run.
@Suite struct WeekendFactTests {
  @Test func weeknightSleepAndTheLaterWeekendAreKnown() async {
    let world = World()
    let nights = (-28..<0).map { day in
      world.sleep(day, .init(23, 30), world.isWeekend(day) ? .init(9) : .init(7))
    }
    let now = world.at(0, 13)
    world.planner.read(nights: nights, at: now)
    let facts = world.planner.facts(at: now)
    #expect(facts.value(.weeknightSleepMinutes, at: now) == 450)
    #expect(facts.value(.weekendLaterMinutes, at: now) == 120)
  }

  @Test func someoneWhoWantsSteadierSleepGetsAMorningFirst() {
    var answers = Answers()
    #expect(!Offers.morningFirst(answers))
    answers.wantsMore = false
    #expect(Offers.morningFirst(answers))
  }
}
