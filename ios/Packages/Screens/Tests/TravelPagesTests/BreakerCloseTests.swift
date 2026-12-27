import Foundation
import Promises
import Testing

@testable import TravelPages

@Suite struct BreakerCloseTests {
  /// The X sends nothing, so a page closed by it comes back. The picture has none.
  @Test func everyWayOffThePageCountsAsTold() async {
    let traveller = await Traveller(start: tripStart)
    traveller.land(in: "Asia/Tokyo")
    traveller.at(tripStart.adding(1, in: traveller.calendar), 13)
    #expect(Travel.page(.newZone, .init(), traveller.snapshot).wayOut == nil)
  }
}
