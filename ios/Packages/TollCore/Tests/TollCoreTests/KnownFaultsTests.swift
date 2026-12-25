import Foundation
import Testing

@testable import TollCore

/// The one known fault of the lock that only its host can show (`KnownFaultsTests` in `Lock`).
struct KnownFaultsTests {
  /// Locking is free for good.
  @Test func theNightLocksAfterTheFreeNights() {
    var state = setUp()
    state.setupFinishedAt = date(2026, 10, 1, 12)
    state.trial.start = date(2026, 10, 1, 12)
    let effects = run(&state, date(2026, 11, 17, 22, 30), .windowStart)
    withKnownIssue("once the free nights are over nothing locks, and its timers are stopped") {
      #expect(state.isBlocking)
      #expect(effects.windows != [])
    }
  }
}
