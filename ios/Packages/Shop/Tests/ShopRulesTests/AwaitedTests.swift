import Foundation
import Promises
import Testing

@testable import ShopRules

@Suite struct AwaitedTests {
  @Test func whatWasTriedAndThenAskedForIsSaidToBeWaiting() {
    let lake = WindowID(rawValue: "lake")
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let shelf = Shelf(
      trial: Trial(window: lake, until: now.addingTimeInterval(3600), before: .rooftops),
      waiting: [Product.window(lake).key])
    #expect(shelf.ownership(lake, at: now) == .waitingForApproval)
    #expect(!shelf.choosable.contains(lake))
  }
}
