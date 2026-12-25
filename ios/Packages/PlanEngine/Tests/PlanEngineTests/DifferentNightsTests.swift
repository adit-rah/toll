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
