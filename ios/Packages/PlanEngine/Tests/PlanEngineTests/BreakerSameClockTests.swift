import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Another zone's name with the very same clock is not a new clock.
@Suite struct BreakerSameClockTests {
  @Test(arguments: [
    ("America/Toronto", "America/New_York"), ("Europe/Paris", "Europe/Zurich"),
  ])
  func theSameClockIsNotSaidToHaveChanged(from: String, to: String) async {
    let home = World(zone: from)
    _ = await home.setUp()
    let there = World(zone: to, lock: home.lock, store: home.store)
    let now = there.at(3, 13)
    #expect(there.planner.facts(at: now).value(.zoneChanged, at: now) == nil)
  }
}
