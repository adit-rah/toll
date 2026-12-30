import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Lord Howe's clocks move 30 minutes, so the two steps are Friday's and Saturday's.
@Suite struct BreakerHalfHourClocksTests {
  @Test func theDayNamedIsTheDayTheStepsStart() async throws {
    let world = World(zone: "Australia/Lord_Howe", first: Night(year: 2027, month: 9, day: 26))
    _ = await world.setUp()
    let monday = world.at(1, 13)
    let offer = try #require(world.planner.offer(at: monday))
    #expect(offer.change.name == "clocksChange")
    let words = world.planner.words(for: offer, name: "App", at: monday)
    #expect(!"\(words)".contains("from Wednesday"), "\(words)")
  }
}

/// The first step may be tonight's.
@Suite struct FromTonightClocksTests {
  @Test func theDayTheStepsStartIsCalledTonight() async throws {
    let world = World(zone: "America/Toronto", first: Night(year: 2027, month: 3, day: 1))
    _ = await world.setUp()
    let wednesday = world.at(9, 13)
    let offer = try #require(world.planner.offer(at: wednesday))
    #expect(offer.change.name == "clocksChange")
    let words = world.planner.words(for: offer, name: "App", at: wednesday)
    #expect("\(words)".contains("from tonight"), "\(words)")
  }
}
