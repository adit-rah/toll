import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// B-1 to B-5 for the Sleep block, against every kind of missed or odd event (spec §11).
struct ReconcileTests {
  @Test(arguments: [(Bool?.some(false), true), (nil, true), (true, false)])
  func anyMissingPartIsOff(home: Bool?, entitled: Bool) {
    var s = setUp(home: home)
    s.trial.start = entitled ? nil : date(2026, 10, 1, 12)
    let effects = run(&s, date(2026, 11, 17, 23))
    #expect(!s.isBlocking)
    #expect(effects.shield.isOff)
  }
}
