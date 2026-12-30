import Foundation
import Promises
import Testing

@testable import StageRules

@Suite struct HeldTapTests {
  let start = Date(timeIntervalSince1970: 10_000)

  /// Someone sets the phone's clock back while a command hangs: that holds nothing.
  @Test func aClockSetBackHoldsNoTap() {
    var underway = Underway()
    let steps = [PageStep.send(.lock(.lockNow(from: .app)))]
    let first = underway.start(.tap("lock"), steps, at: start)
    let again = underway.start(.tap("lock"), steps, at: start.addingTimeInterval(-3_600))
    #expect(first != nil)
    #expect(again != nil)
  }
}

@Suite struct NightReachTests {
  @Test func aWarningsButtonIsInReach() {
    let night = page(
      .list, wayOut: .close,
      parts: [
        .warning(word("Don’t drive."), action: PageButton("maps", word("Show transit"))),
        .words(word("Coffee doesn’t replace sleep.")),
      ])
    let arranged = Arrangement.of(night, .locked, .large)
    #expect(!arranged.anchored.isEmpty)
  }
}
