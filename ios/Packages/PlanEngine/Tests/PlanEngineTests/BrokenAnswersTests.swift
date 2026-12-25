import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Health answers that can't be read are never taken for "no", or for never given.
struct BrokenAnswersTests {
  @Test(arguments: [PlanStored.unreadable, .data(Data("not a plan".utf8))])
  func nothingThatDependsOnThemIsOffered(_ stored: PlanStored) async {
    let world = World(store: FakeStore(stored))
    for day in 0..<14 {
      let now = world.at(day, 12)
      #expect(world.planner.healthAnswer() == .careful)
      #expect(world.planner.facts(at: now).value(.healthAnswer, at: now) != .clear)
      #expect(world.planner.offer(at: now) == nil)
    }
  }
}
