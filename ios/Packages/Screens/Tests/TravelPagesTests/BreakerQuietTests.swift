import Foundation
import Promises
import Testing

@testable import TravelPages

@Suite struct BreakerQuietTests {
  @Test(arguments: [
    Situation.shifts, .newBaby, .ill, .hardTime, .away, .somethingBig,
  ])
  func nobodyWhoGetsNoSuggestionsIsToldWhenTheyStart(situation: Situation) async {
    let traveller = await Traveller(start: tripStart)
    _ = await traveller.planner.send(.set(situation, true), at: traveller.now)
    traveller.land(in: "Asia/Tokyo")
    traveller.at(tripStart.adding(1, in: traveller.calendar), 13)
    #expect(drawnLead(traveller.snapshot) == "Your times moved with you.")
  }
}
