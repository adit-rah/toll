import Foundation
import Promises
import Testing

@testable import TravelPages

@Suite struct BreakerStopoverTests {
  @Test func aSecondNewClockOnTheSameNightIsSaidToo() async {
    let traveller = await Traveller(start: tripStart)
    traveller.land(in: "Europe/London")
    traveller.at(tripStart.adding(1, in: traveller.calendar), 13)
    #expect(traveller.snapshot.hasNewZoneToSay)
    sayOK(traveller)
    traveller.at(tripStart.adding(1, in: traveller.calendar), 19)
    traveller.land(in: "Asia/Tokyo")
    #expect(traveller.snapshot.hasNewZoneToSay)
  }
}
