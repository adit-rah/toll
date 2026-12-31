import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct HeldTapTests {
  let start = ContinuousClock.now

  /// Someone sets the phone's clock back while a command hangs: that holds nothing.
  @Test func aClockSetBackHoldsNoTap() {
    var underway = Between()
    let steps = [PageStep.send(.lock(.lockNow(from: .app)))]
    let first = underway.start(.tap("lock"), steps, at: start)
    let again = underway.start(.tap("lock"), steps, at: start.advanced(by: .seconds(-3_600)))
    #expect(first != nil)
    #expect(again != nil)
  }
}
