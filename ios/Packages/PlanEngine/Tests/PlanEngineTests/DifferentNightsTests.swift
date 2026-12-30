import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Nights that aren't like the others, and what the plan says about them.
@Suite struct ZoneFactTests {
  @Test func aNewZoneIsSaidForTheNightsItTakesToSettle() async {
    let toronto = World()
    _ = await toronto.setUp()
    #expect(toronto.planner.facts(at: toronto.at(1, 13)).value(.zoneChanged, at: .now) == nil)
    let tokyo = World(zone: "Asia/Tokyo", lock: toronto.lock, store: toronto.store)
    let fact = { (day: Int) in
      tokyo.planner.facts(at: tokyo.at(day, 13)).value(.zoneChanged, at: tokyo.at(day, 13))
    }
    #expect(fact(3) == tokyo.night(3))
    #expect(fact(9) == tokyo.night(3))
    #expect(fact(10) == nil)
  }
}

@Suite struct CurtainsFactTests {
  @Test func someoneWhoCantGetOutsideIsToldToOpenTheCurtains() async {
    let world = World()
    _ = await world.setUp()
    let curtains = FactKey<Bool>("plan.opensCurtains")
    let said = { world.planner.facts(at: world.at(1, 13)).value(curtains, at: world.at(1, 13)) }
    #expect(said() == nil)
    _ = await world.tell(.outside, "no", at: world.at(1, 13))
    #expect(said() == true)
    _ = await world.tell(.outside, "yes", at: world.at(1, 13))
    #expect(said() == nil)
  }
}

/// Something big, a full week, and Ramadan.
@Suite struct ComingUpTests {
  private func world() async -> World {
    let world = World()
    _ = await world.setUp(keepsUp: [.cantStopThinking])
    _ = await world.tell(.wakes, "alarm", at: world.at(0, 13))
    return world
  }

  @Test func theNightBeforeTheWritingIsEarlierAndASecondAlarmIsNamed() async throws {
    let world = await world()
    let day = world.night(10)
    let asked = await world.planner.send(.comingUp(first: day, last: day), at: world.at(1, 13))
    #expect(asked == .done)
    let tasks = { (night: Int) in
      world.planner.tonight(world.night(night))?.lines.first { $0.line.kind == .tomorrowsTasks }?.at
    }
    let usual = try #require(tasks(8))
    let before = try #require(tasks(9))
    #expect(usual.addingTimeInterval(86_400 - 1800) == before)
    let facts = world.planner.facts(at: world.at(9, 18))
    let alarm = world.planner.tonight(world.night(9))?.lines.first { $0.line.kind == .alarm }?.at
    #expect(facts.value(.secondAlarm, at: world.at(9, 18)) == alarm?.addingTimeInterval(300))
    // The night the alarms are set from: without it the second one never rings.
    #expect(facts.value(.bigDay, at: world.at(9, 18)) == world.night(9))
    #expect(world.planner.situation(at: world.at(9, 18)).contains(.somethingBig))
    #expect(!world.planner.situation(at: world.at(10, 13)).contains(.somethingBig))
  }

  @Test func theTimesAreKnownBeforeAnythingIsSaved() async throws {
    let world = await world()
    let times = try #require(
      world.planner.facts(at: world.at(1, 13)).value(.comingUpTimes, at: world.at(1, 13)))
    let lines = try #require(world.planner.plan(at: world.at(1, 13))).lines
    let tasks = lines.first { $0.kind == .tomorrowsTasks }?.time
    let alarm = lines.first { $0.kind == .alarm }?.time
    #expect(times.tasks == tasks?.adding(-30) && times.tasks != nil)
    #expect(times.secondAlarm == alarm?.adding(5) && times.secondAlarm != nil)
  }

  @Test func aDayThatHasGoneOrAStretchPast6WeeksIsNotTaken() async {
    let world = await world()
    let now = world.at(5, 13)
    let gone = await world.planner.send(
      .comingUp(first: world.night(5), last: world.night(5)), at: now)
    #expect(gone == .notApplied(.tooLate))
    let long = await world.planner.send(
      .comingUp(first: world.night(6), last: world.night(48)), at: now)
    #expect(long == .notApplied(.tooLong))
  }

  @Test func aFullWeekWaitsForMondayUnlessToldNotTo() async {
    let world = await world()
    // Day 4 is a Thursday.
    let days = (1...3).map { DateInterval(start: world.at($0, 8), duration: 11 * 3600) }
    let waiting = { (day: Int) in
      world.planner.facts(at: world.at(day, 13)).value(.fullWeek, at: world.at(day, 13))
    }
    _ = await world.planner.send(.calendarWeek(Array(days.prefix(2))), at: world.at(4, 13))
    #expect(waiting(4) == nil)
    _ = await world.planner.send(.calendarWeek(days), at: world.at(4, 13))
    #expect(waiting(4) == world.night(8))
    #expect(waiting(8) == nil)
    let counted = {
      world.planner.facts(at: world.at(4, 13)).value(.fullWeekDays, at: world.at(4, 13))
    }
    #expect(counted() == 3)
    let fourth = DateInterval(start: world.at(4, 8), duration: 11 * 3600)
    _ = await world.planner.send(.calendarWeek(days + [fourth]), at: world.at(4, 13))
    #expect(counted() == 4)
    _ = await world.planner.send(.dontWait, at: world.at(4, 14))
    _ = await world.planner.send(.calendarWeek(days), at: world.at(5, 13))
    #expect(waiting(5) == nil)
  }

  @Test func aFullWeekHeardOnMondayMorningWaitsForTheMondayAfter() async {
    let world = await world()
    let days = (1...3).map { DateInterval(start: world.at($0, 8), duration: 11 * 3600) }
    // Day 8 is Monday, and 9 in the morning is still Sunday’s night.
    let morning = world.at(8, 9)
    _ = await world.planner.send(.calendarWeek(days), at: morning)
    #expect(world.planner.facts(at: morning).value(.fullWeek, at: morning) == world.night(15))
  }

  private func ramadan(_ first: Night) -> Ramadan {
    Ramadan(
      first: first, suhoor: .init(5, 10), backToSleep: .init(6, 15), up: .init(8, 30),
      lock: .init(23, 30), secondLockName: "Back to sleep")
  }

  @Test func ramadanTakesTheLockTheEveningBeforeAndGivesTheOldTimesBack() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    let asked = await world.planner.send(.ramadan(ramadan(world.night(10))), at: world.at(2, 13))
    #expect(asked == .done)
    #expect(world.lock.usual() == before)
    await world.planner.settle(at: world.at(9, 13))
    #expect(world.lock.usual()?.byWeekday[1]?.lock == TimeOfDay(23, 30))
    #expect(world.lock.usual()?.byWeekday[1]?.unlock == TimeOfDay(5, 10))
    let kinds = world.planner.tonight(world.night(12))?.lines.map(\.line.kind) ?? []
    #expect(!kinds.contains(.goOutside) && !kinds.contains(.lastCoffee))
    #expect(world.planner.offer(at: world.at(12, 18)) == nil)
    await world.planner.settle(at: world.at(39, 13))
    #expect(world.lock.usual() == before)
    #expect(world.lock.sent.last == .deleteDaytime(Ramadan.secondLockID))
    #expect(world.planner.facts(at: world.at(39, 13)).value(.ramadan, at: world.at(39, 13)) == nil)
  }

  @Test func endingItEarlyPutsTheOldTimesBackAtOnce() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.ramadan(ramadan(world.night(3))), at: world.at(2, 13))
    #expect(world.lock.usual() != before)
    _ = await world.planner.send(.set(.ramadan, false), at: world.at(6, 13))
    #expect(world.lock.usual() == before)
    #expect(!world.planner.situation(at: world.at(6, 13)).contains(.ramadan))
  }

  private var shifts: Shifts {
    Shifts(
      byWeekday: [1: .off, 2: .night, 3: .night, 4: .off, 5: .day, 6: .day, 7: .off],
      times: [
        .day: .init(asleep: .init(22), awake: .init(6)),
        .night: .init(asleep: .init(9), awake: .init(16)),
        .off: .init(asleep: .init(0), awake: .init(8)),
      ])
  }

  @Test func theLockFollowsEachDaysShiftAndGivesTheOldTimesBack() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    let asked = await world.planner.send(.shifts(shifts), at: world.at(2, 13))
    #expect(asked == .done)
    let hours = try #require(world.lock.usual())
    #expect(hours.byWeekday[2]?.lock == TimeOfDay(8, 30))
    #expect(hours.byWeekday[2]?.unlock == TimeOfDay(16))
    #expect(hours.byWeekday[5]?.lock == TimeOfDay(21, 30))
    #expect(world.planner.situation(at: world.at(3, 13)).contains(.shifts))
    _ = await world.planner.send(.set(.shifts, false), at: world.at(5, 13))
    #expect(world.lock.usual() == before)
    #expect(world.planner.facts(at: world.at(5, 13)).value(.shifts, at: world.at(5, 13)) == nil)
  }

  @Test func shiftsEndedDuringRamadanComeOffWhenItDoes() async throws {
    let world = await world()
    let before = try #require(world.lock.usual())
    _ = await world.planner.send(.shifts(shifts), at: world.at(2, 13))
    _ = await world.planner.send(.ramadan(ramadan(world.night(4))), at: world.at(3, 13))
    _ = await world.planner.send(.set(.shifts, false), at: world.at(5, 13))
    #expect(world.lock.usual()?.byWeekday[1]?.lock == TimeOfDay(23, 30))
    _ = await world.planner.send(.set(.ramadan, false), at: world.at(6, 13))
    #expect(world.lock.usual() == before)
  }
}
