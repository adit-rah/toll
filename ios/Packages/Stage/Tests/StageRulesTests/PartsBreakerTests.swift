import Foundation
import Promises
import Testing

@testable import StageRules

@Suite struct HeldTapTests {
  let start = Date(timeIntervalSince1970: 10_000)

  /// Someone sets the phone's clock back while a command hangs: a hold still ends after a second.
  @Test func aClockSetBackDoesNotHoldTheUrgentTap() {
    var underway = Underway()
    let first = underway.start(.tap("five-minutes"), at: start)
    let urgent = underway.start(.tap("urgent"), at: start.addingTimeInterval(-3_600))
    #expect(first != nil)
    #expect(urgent != nil)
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
