import Foundation
import PlanEngine
import Promises
import Testing

@testable import Evening

/// What's known afterwards of each evening's free time.
struct LookingTests {
  private let night = Night(year: 2027, month: 1, day: 5)
  private var calendar: Calendar { FreeTimeTests.calendar }

  private func day(_ back: Int) -> Night { night.adding(back, in: calendar) }

  private func locked(_ night: Night, _ start: NightRecord.Start = .onTime) -> NightRecord {
    NightRecord(
      night: night, planned: night.span(lock: .init(23, 10), unlock: .init(7), in: calendar),
      start: start, end: .onTime, version: 1)
  }

  private func looked(
    free: (TimeOfDay, TimeOfDay), _ records: [NightRecord], _ kept: inout EveningKept
  ) async -> [FreeNight] {
    let planner = await FreeTimeTests.planner(lock: .init(23, 10), free: free, on: night)
    var then = FreeTimeTests.snapshot(planner, at: FreeTimeTests.at(day(-3), 13))
    _ = kept.note(then)
    then.now = FreeTimeTests.at(night, 13)
    then.nights = records
    return FreeTime.past(then, kept)
  }

  @Test func aNightRunsToItsEndOrToWhenAppsShut() async {
    var kept = EveningKept()
    let found = await looked(
      free: (.init(21), .init(22, 30)),
      [locked(day(-2)), locked(day(-1), .early(minutes: 100))], &kept)
    #expect(found.map(\.minutes) == [90, 30])
  }

  @Test func nothingIsSaidOfNightsBeforeAnythingWasHeldOrSpentIll() async {
    var kept = EveningKept()
    let ill = NightRecord(
      night: day(-1), planned: nil, start: .notDue, end: .notDue, version: 1, whyNotDue: .ill)
    let found = await looked(free: (.init(21), .init(22)), [locked(day(-20)), ill], &kept)
    #expect(found.isEmpty)
  }

  @Test func aNewTimeDoesNotRewriteTheNightsBeforeIt() async {
    var kept = EveningKept()
    _ = await looked(free: (.init(21), .init(22)), [], &kept)
    let planner = await FreeTimeTests.planner(
      lock: .init(23, 10), free: (.init(20), .init(22)), on: night)
    _ = kept.note(FreeTimeTests.snapshot(planner, at: FreeTimeTests.at(night, 13)))
    var now = FreeTimeTests.snapshot(planner, at: FreeTimeTests.at(day(2), 13))
    now.nights = [locked(day(-1)), locked(day(1))]
    #expect(FreeTime.past(now, kept).map(\.minutes) == [60, 120])
  }

  @Test func addingOnOneNightIsStillThereAWeekOn() async throws {
    var kept = EveningKept()
    let planner = await FreeTimeTests.planner(
      lock: .init(23, 10), free: (.init(21), .init(22)), on: night)
    for (back, minutes) in [(-7, 30), (-6, 10)] {
      var during = FreeTimeTests.snapshot(planner, at: FreeTimeTests.at(day(back), 21, 30))
      _ = kept.note(during)
      during.nights = []
      let added = kept.apply(.addFreeTime(minutes: minutes), during)
      #expect(added)
    }
    var now = FreeTimeTests.snapshot(planner, at: FreeTimeTests.at(night, 13))
    now.nights = [locked(day(-7)), locked(day(-6))]
    #expect(FreeTime.past(now, kept).map(\.minutes) == [90, 70])
  }
}
