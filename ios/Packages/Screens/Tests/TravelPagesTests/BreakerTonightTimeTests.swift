import Foundation
import Promises
import Testing
import Words

@testable import TravelPages

@Suite struct BreakerTonightTimeTests {
  /// Friday morning: the next lock is Friday's, which is later.
  @Test func theTimeSaidIsTheNextLocksOwn() async throws {
    let traveller = await Traveller(start: tripStart)
    var hours = try #require(traveller.lock.usual())
    for day in [6, 7] { hours.byWeekday[day]?.lock = TimeOfDay(0, 30) }
    _ = await traveller.lock.send(.setUsual(hours), at: traveller.now)
    traveller.land(in: "Asia/Tokyo")
    traveller.at(Night(year: 2027, month: 1, day: 15), 8)
    // What the lock says from 7:00 on Friday: the next one.
    let friday = Night(year: 2027, month: 1, day: 15)
    let next = try #require(
      friday.span(lock: TimeOfDay(0, 30), unlock: TimeOfDay(7), in: traveller.calendar))
    let status = LockStatus(.open, span: next, apps: 6, unlocksLeft: 3, version: 1)
    #expect(drawnTitle(traveller.snapshot(lock: status)) == "Apps now lock at 12:30 am in Tokyo.")
  }
}
