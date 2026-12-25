import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Steps agreed for Toronto's clocks, then a flight to where they don't change.
@Suite struct BreakerClockStepAbroadTests {
  @Test func noEarlierLockForClocksThatWontChange() async throws {
    let toronto = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await toronto.setUp()
    let monday = toronto.at(1, 13)
    let offer = try #require(toronto.planner.offer(at: monday))
    #expect(offer.change.name == "clocksChange")
    _ = await toronto.planner.send(.answer(offer.id, yes: true), at: monday)
    let tokyo = World(
      zone: "Asia/Tokyo", lock: toronto.lock, store: toronto.store, first: toronto.first)
    let before = tokyo.lock.sent.count
    for day in 3...6 {
      await tokyo.planner.settle(at: tokyo.at(day, 13))
      #expect(tokyo.lock.sent.count == before, "night \(day): \(tokyo.lock.sent.suffix(1))")
    }
  }
}
