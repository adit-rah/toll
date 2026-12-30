import Foundation
import Promises
import Testing

@testable import LockRules

/// The clock is put right in the middle of a lock's own hours. From then on it goes by the hours they chose.
struct PutRightByDayBreakerTests {
  /// Six days ahead for two hours, or since the day before, and right again at 10 am. The daytime lock from 9 to 5 is
  /// on by the wrong clock, and by the right one it's on too. That the wrong clock ended one the day before is no
  /// reason to open it.
  @Test(arguments: [2, 24]) func aDaytimeLockGoesOn(hoursAhead: Double) throws {
    let lived = try OldPromisesTests.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(17))))
    let right = try lived.date(19, 10, month: 11)
    OldPromisesTests.use(lived, to: right - hoursAhead * 3600)
    OldPromisesTests.set(lived, lived.now + 6 * 86_400)
    OldPromisesTests.use(lived, to: right + 6 * 86_400)
    #expect(lived.isShut)
    OldPromisesTests.set(lived, right)
    OldPromisesTests.use(lived, 60)
    #expect(lived.isShut && lived.broken() == nil, "open in its own hours")
    OldPromisesTests.use(lived, to: try lived.date(19, 17, month: 11))
    #expect(!lived.isShut)
  }

  /// Three hours behind since the evening, and right again in the night. It ends at 7, not three hours later.
  @Test(arguments: [1.5, 3, 6]) func aSlowClockPutRightInTheNightEndsAtSeven(_ behind: Double)
    throws
  {
    let lived = try OldPromisesTests.setUp()
    OldPromisesTests.use(lived, to: try lived.date(17, 20, month: 11))
    OldPromisesTests.set(lived, lived.now - behind * 3600)
    OldPromisesTests.use(lived, to: try lived.date(17, 23, month: 11))
    #expect(lived.isShut)
    OldPromisesTests.set(lived, lived.now + behind * 3600)
    #expect(lived.isShut)
    OldPromisesTests.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut, "locked past 7 by the right clock")
  }
}
