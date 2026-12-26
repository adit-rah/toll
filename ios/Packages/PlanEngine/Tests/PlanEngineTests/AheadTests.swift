import Foundation
import Promises
import Testing

@testable import PlanEngine

/// The widget asks for the next two weeks each time the app is looked at.
@Suite struct AheadTests {
  @Test func askingAboutNightsToComeNotesNothingDown() async {
    let world = World()
    _ = await world.setUp()
    let now = world.at(35, 12)
    _ = world.planner.facts(at: now)
    let before = world.planner.kept.withLock { $0.state }
    let tonight = Night(containing: now, in: world.planner.calendar())
    for ahead in 0..<14 {
      #expect(world.planner.tonight(tonight.adding(ahead, in: world.planner.calendar())) != nil)
    }
    #expect(world.planner.kept.withLock { $0.state } == before)
  }
}
