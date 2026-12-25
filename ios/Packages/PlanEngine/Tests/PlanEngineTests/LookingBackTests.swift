import Foundation
import Promises
import Testing

@testable import PlanEngine

/// The plan starts on the night of January 4, 2027.
@Suite struct TwelveWeeksTests {
  private let calendar = World().calendar
  private let start = Night(year: 2027, month: 1, day: 4)

  /// A night in minutes, with its own scatter, some weeks better than others, longer weekends and
  /// nights the watch missed.
  private func look(
    seed: UInt64, gain: Double = 0, missing: Double = 0.25
  ) -> TwelveWeeks? {
    var random = Seeded(seed: seed)
    var long = LongLook()
    var week = 0.0
    for day in -84..<84 {
      if day % 7 == 0 { week = random.normal() * 20 }
      let night = start.adding(day, in: calendar)
      guard random.fraction() >= missing else { continue }
      let weekend = night.isWeekend(in: calendar) ? 40.0 : 0
      let minutes = 400 + weekend + week + random.normal() * 65 + (day >= 0 ? gain : 0)
      long.nights.append(.init(night: night, minutes: Int(minutes)))
    }
    return long.judge(started: start, calendar: calendar)
  }

  @Test func withNoRealChangeAlmostNobodyHearsOfOne() {
    var told = 0
    var judged = 0
    for seed in 1...2000 {
      guard let found = look(seed: UInt64(seed)) else { continue }
      judged += 1
      if found.change != .same { told += 1 }
    }
    #expect(judged > 1500)
    #expect(told * 100 <= judged * 5)
  }

  @Test func aLargeRealChangeIsSaidWithItsTimes() {
    let found = look(seed: 1, gain: 90, missing: 0)
    #expect(found?.change == .longer)
    #expect((found?.after ?? 0) - (found?.before ?? 0) >= Numbers.longAtLeast)
    #expect(look(seed: 1, gain: -90, missing: 0)?.change == .shorter)
  }

  @Test func tooFewNightsSayNothing() {
    #expect(look(seed: 1, missing: 0.8) == nil)
  }

  @Test func itIsWorkedOutOnceAndKept() {
    var long = LongLook()
    long.found = TwelveWeeks(.same, before: 400, after: 400)
    long.keep(
      [], started: start, since: nil, tonight: start.adding(90, in: calendar), odd: { _ in false },
      calendar: calendar)
    #expect(long.found?.before == 400)
  }
}

@Suite struct WhatCountsAsBeforeTests {
  private let calendar = World().calendar
  private let start = Night(year: 2027, month: 1, day: 4)

  private func read(_ world: World, _ days: Range<Int>) -> [CleanNight] {
    Days.read(days.map { world.sleep($0, TimeOfDay(23, 0), TimeOfDay(7)) })
  }

  private func keep(
    _ long: inout LongLook, _ world: World, started: Night, since: Night? = nil
  ) {
    long.keep(
      read(world, -7..<5), started: started, since: since,
      tonight: start.adding(9, in: calendar), odd: { _ in false }, calendar: calendar)
  }

  @Test func startingOverDoesNotMoveWhereBeforeEnds() {
    let world = World()
    var long = LongLook()
    keep(&long, world, started: start)
    keep(&long, world, started: start.adding(8, in: calendar))
    #expect(long.began == start)
  }

  @Test func forgottenNightsAreNotReadBackAndAClosedOneKeepsNothing() {
    let world = World()
    var long = LongLook()
    keep(&long, world, started: start, since: start)
    #expect(!long.nights.isEmpty)
    #expect(long.nights.allSatisfy { $0.night >= start })
    var closed = LongLook(closed: true)
    keep(&closed, world, started: start)
    #expect(closed.nights.isEmpty)
  }
}

@Suite struct LookingBackFromThePlanTests {
  @Test func nobodyHearsOfTwelveWeeksBeforeTheyAreOver() async {
    let world = World()
    let nights = await world.setUp()
    var all = nights
    for day in 0..<90 {
      world.record(day)
      all.append(world.sleep(day, TimeOfDay(23, 0), TimeOfDay(7)))
      world.planner.read(nights: all, at: world.at(day + 1, 12))
      let facts = world.planner.facts(at: world.at(day + 1, 12))
      let found = facts.value(.twelveWeeks, at: world.at(day + 1, 12))
      if day + 1 < 84 { #expect(found == nil) }
      if day == 89 { #expect(found == nil, "only 4 weeks of nights from before") }
    }
  }

  @Test func theAfternoonQuestionComesOnceAfterFourWeeks() async {
    let world = World()
    _ = await world.setUp()
    func asks(_ day: Int) -> Bool? {
      world.planner.facts(at: world.at(day, 12)).value(.asksAfternoons, at: world.at(day, 12))
    }
    #expect(asks(27) == false)
    #expect(asks(28) == true)
    await world.tell(.afternoons, "same", at: world.at(28, 13))
    #expect(asks(29) == false)
  }
}

@Suite struct AStretchOfNightsTests {
  private let calendar = World().calendar

  @Test func aMonthIsTheOneThatIsOver() {
    let night = Night(year: 2027, month: 1, day: 3)
    let month = Month.last(before: night, calendar: calendar)
    #expect(month.first == Night(year: 2026, month: 12, day: 1))
    #expect(month.last == Night(year: 2026, month: 12, day: 31))
  }

  @Test func illNightsAreLeftOutAndUnknownOnesAreNotCounted() {
    let start = Night(year: 2027, month: 1, day: 4)
    let nights = (0..<14).map { start.adding($0, in: calendar) }
    let past = nights.enumerated().map { index, night in
      PastNight(
        night,
        NightRecord(
          night: night, planned: nil, start: index == 0 ? .cantTell : .onTime, end: .onTime,
          version: 1))
    }
    let month = Month(past, nights: nights, ill: Array(nights[1...3]), calendar: calendar)
    #expect(month.known == 10)
    #expect(month.locked == 10)
    #expect(month.ill == 3)
  }
}

/// The same numbers on every run.
private struct Seeded {
  private var state: UInt64
  init(seed: UInt64) { state = seed }

  mutating func fraction() -> Double {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    value ^= value >> 31
    return Double(value >> 11) / 9_007_199_254_740_992
  }

  mutating func normal() -> Double {
    (-2 * log(max(fraction(), 1e-12))).squareRoot() * cos(2 * .pi * fraction())
  }
}
