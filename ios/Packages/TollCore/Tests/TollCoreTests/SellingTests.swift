import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D133: the price waits for the day, and a block whose apps can't be read back says so.
struct SellingTests {

  /// Off after the free nights, nothing blocks, yet inside the night's hours the price waits for
  /// the morning; the way to buy stays.
  @Test func thePriceWaitsOutTheNight() {
    var s = setUp()
    s.trial.start = date(2026, 11, 1, 12)
    run(&s, date(2026, 11, 17, 15))
    run(&s, date(2026, 11, 17, 23))
    #expect(!s.isBlocking)
    #expect(!Selling.allowed(s, now: date(2026, 11, 18, 6, 30), calendar: london))
    #expect(Selling.allowed(s, now: date(2026, 11, 18, 7, 30), calendar: london))
  }

  @Test func onlyAStoredCountWithNothingReadIsLost() {
    var block = sleepBlock()
    #expect(block.appsLost(read: 0))
    #expect(!block.appsLost(read: 4))
    block.appCount = 0
    block.categoryCount = 2
    #expect(block.appsLost(read: 0))
    // Counts from before they were kept are 0: nothing to compare.
    block.categoryCount = 0
    #expect(!block.appsLost(read: 0))
  }
}
