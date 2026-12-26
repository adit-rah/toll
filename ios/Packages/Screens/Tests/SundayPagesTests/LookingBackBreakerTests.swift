import Foundation
import Promises
import Testing

@testable import SundayPages

@Suite struct LookingBackBreakerPageTests {
  /// A week away with the lock paused, after three weeks that all locked.
  @Test func aWeekAwayIsNotCountedInTheMonth() async {
    let phone = await Phone()
    phone.wrote(0..<21)
    phone.at(21, 12)
    _ = await phone.planner.send(.set(.away, true), at: phone.now)
    phone.wrote(21..<28, .notDue)
    phone.at(28, 12)
    _ = await phone.planner.send(.set(.away, false), at: phone.now)
    phone.at(31, 12)
    phone.page = .month
    #expect(!phone.drawn.everything.contains("Your apps locked on 21 of 28 nights."))
  }
}
