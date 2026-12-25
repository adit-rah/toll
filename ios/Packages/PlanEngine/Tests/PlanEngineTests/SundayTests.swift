import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Short of sleep, with a plan and a good week behind them.
private func shortSleeper() async -> World {
  let world = World()
  _ = await world.setUp()
  await world.tell(.health, "no", at: world.at(0, 13))
  for day in 0..<21 { world.record(day) }
  return world
}

extension World {
  fileprivate func offered(_ day: Int) -> PlanChange? { planner.offer(at: at(day, 12))?.change }
  fileprivate func asks(_ day: Int) -> Bool {
    planner.questions(at: at(day, 12)).contains(.awakeLonger)
  }
  fileprivate var earlierOffered: Bool {
    if case .earlier = offered(7) { true } else { false }
  }
  fileprivate func awake(_ answer: String, _ day: Int) async {
    await tell(.awakeLonger, answer, at: at(day, 12))
  }
}

@Suite struct LyingAwakeTests {
  @Test func itIsAskedOnceAWeek() async {
    let world = await shortSleeper()
    #expect(world.asks(7))
    await world.awake("no", 7)
    #expect(!world.asks(8))
    #expect(world.asks(14))
  }

  @Test func aNoLeavesTheOfferAsItWas() async {
    let world = await shortSleeper()
    #expect(world.earlierOffered)
    await world.awake("no", 7)
    #expect(world.earlierOffered)
  }

  @Test func oneYesHoldsEarlierNightsBackAndANoBringsThemBack() async {
    let world = await shortSleeper()
    await world.awake("yes", 7)
    #expect(!world.earlierOffered)
    await world.awake("no", 14)
    if case .earlier = world.offered(14) {} else { Issue.record("nothing earlier after the no") }
  }

  @Test func twoYesesStopEarlierNightsForGood() async {
    let world = await shortSleeper()
    await world.awake("yes", 7)
    await world.awake("yes", 14)
    await world.awake("no", 21)
    for day in [14, 21, 28, 70] {
      if case .earlier = world.offered(day) { Issue.record("offered on day \(day)") }
    }
    #expect(!world.asks(28))
    #expect(world.planner.holdingStill(at: world.at(21, 12)) == .wentBack)
  }

  @Test func aMissedSundayDoesNotForgetTheFirstYes() async {
    let world = await shortSleeper()
    await world.awake("yes", 7)
    await world.awake("yes", 21)
    #expect(!world.asks(28))
  }

  @Test func yesNoYesIsNotTwoYeses() async {
    let world = await shortSleeper()
    await world.awake("yes", 7)
    await world.awake("no", 14)
    await world.awake("yes", 21)
    #expect(world.asks(28))
  }

  @Test func lyingAwakeLongerSaidToTheOtherQuestionCountsToo() async {
    let world = await shortSleeper()
    await world.tell(.sooner, "longer", at: world.at(7, 12))
    await world.awake("no", 7)
    #expect(!world.earlierOffered)
    await world.awake("yes", 14)
    #expect(!world.asks(28))
  }

  @Test func nobodyOnJustTheLockOrWithANewBabyIsAsked() async {
    for situation in [Situation.justTheLock, .newBaby] {
      let world = await shortSleeper()
      _ = await world.planner.send(.set(situation, true), at: world.at(6, 12))
      #expect(!world.asks(7))
    }
  }

  @Test func theStopSurvivesStartingOver() async {
    let world = await shortSleeper()
    await world.awake("yes", 7)
    await world.awake("yes", 14)
    _ = await world.planner.send(.startOver, at: world.at(15, 12))
    #expect(!world.asks(28))
  }
}

@Suite struct WeekTests {
  private let calendar = World().calendar
  private let sunday = Night(year: 2027, month: 1, day: 10)

  private func past(_ starts: [NightRecord.Start?]) -> [PastNight] {
    starts.enumerated().map { index, start in
      let night = sunday.adding(index - starts.count, in: calendar)
      return PastNight(
        night,
        start.map { NightRecord(night: night, planned: nil, start: $0, end: .onTime, version: 1) })
    }
  }

  private func week(_ past: [PastNight], wakes: [WakeUp] = []) -> Week {
    Week(past, wakes: wakes, usualWake: .init(7), review: sunday, calendar: calendar)
  }

  @Test func aNightNobodyWroteDownIsNotANightWithoutALock() {
    let week = week(past([.onTime, nil, .cantTell, .never, .onTime, .onTime, .onTime]))
    #expect((week.locked, week.known) == (4, 5))
    #expect(!week.lockWentWell)
  }

  @Test func onlyTheSevenNightsBeforeTheSundayCount() {
    let week = week(past(Array(repeating: .onTime, count: 10)))
    #expect((week.locked, week.known) == (7, 7))
    #expect(week.lockWentWell)
  }

  @Test func wakingNearTheUsualTimeIsCountedWithinHalfAnHour() {
    let wakes = [(-7, 6, 35), (-6, 7, 30), (-5, 7, 35), (-1, 6, 30)].map {
      WakeUp(sunday.adding($0.0, in: calendar), .init($0.1, $0.2))
    }
    let week = week(past([]), wakes: wakes)
    #expect((week.near, week.wakes.count) == (3, 4))
  }

  @Test func theReviewNeedsFiveKnownNightsBeforeIt() {
    #expect(!Week.isReady(past([.onTime, .onTime, .onTime, .onTime, nil]), review: sunday))
    #expect(Week.isReady(past([.onTime, .never, .onTime, .onTime, .notDue]), review: sunday))
  }

  @Test func aSundayLookedAtLateIsStillThatSunday() {
    let world = World()
    #expect(Week.review(at: world.at(10, 20), in: calendar) == sunday)
    #expect(Week.review(at: world.at(14, 5), in: calendar) == sunday)
  }
}
