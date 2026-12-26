import Foundation
import Promises
import Testing

@testable import TravelPages

@Suite struct BreakerFreeNightTests {
  /// Lands on a night with no lock: there is still something to press, so it's said once.
  @Test func aNightWithNoLockStillHasAnOK() async throws {
    let traveller = await Traveller(start: tripStart)
    var hours = try #require(traveller.lock.usual())
    hours.byWeekday[6] = nil
    _ = await traveller.lock.send(.setUsual(hours), at: traveller.now)
    traveller.land(in: "Asia/Tokyo")
    traveller.at(Night(year: 2027, month: 1, day: 15), 13)
    #expect(traveller.snapshot.hasNewZoneToSay)
    #expect(Travel.page(.newZone, .init(), traveller.snapshot).main != nil)
  }
}
