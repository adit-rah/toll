import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D148 after the independent review: each finding reproduced before its fix.
struct TimeZoneReviewTests {
  let tokyo = calendar("Asia/Tokyo")

  func state(_ window: TimeWindow = usual) -> DuskState {
    var s = setUp()
    s.blocks = [sleepBlock(window)]
    s.setupFinishedAt = date(2026, 11, 10, 9)
    s.trial.start = date(2026, 11, 10, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    return s
  }

  // MARK: 2. Records after travelling east

  /// The buffers' tally keeps the night as it began, not Tokyo's next one.
  @Test func theTallyDoesntGainTokyosNight() {
    var s = state()
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    run(&s, date(2026, 11, 18, 3, 1), .weekTurn, calendar: tokyo)
    #expect(s.isBlocking)
    #expect(!s.gap.tally.nights.contains(nightKey(date(2026, 11, 18, 3, 1), tokyo)))
  }

  // MARK: 3. What held mustn't keep

  /// A purchase refunded mid-lock lifts it at once, as in one zone (D130's Off runs nothing).
  @Test func aRefundMidLockLiftsAHeldLock() {
    var s = state()
    s.trial.start = date(2026, 10, 1, 9)
    run(&s, date(2026, 11, 17, 23), .windowStart)
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    #expect(s.isBlocking)
    s.trial.purchased = false
    run(&s, date(2026, 11, 17, 23, 30), .entitlement, calendar: tokyo)
    #expect(!s.trial.entitled)
    #expect(!s.isBlocking)
  }
}
