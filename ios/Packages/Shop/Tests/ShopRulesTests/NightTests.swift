import Foundation
import Promises
import Testing

@testable import ShopRules

/// The hours in which the shop is shut for everyone.
struct NightTests {
  @Test func nothingIsSoldBetweenMidnightAndFiveWhateverTheLock() {
    let late = UsualHours(every: .init(lock: TimeOfDay(2), unlock: TimeOfDay(10)))
    #expect(!at(date(1, 16, 0, 30), usual: late).isOpen)
  }
}
