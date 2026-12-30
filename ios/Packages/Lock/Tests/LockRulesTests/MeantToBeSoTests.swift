import Foundation
import Promises
import Testing

@testable import LockRules

/// Two rules about clocks that could have been others. They're meant to be these: each is the simplest, and says
/// what the iPhone in their hand says.
struct MeantToBeSoTests {
  /// Locked in Tokyo and flown to London. That night ends at the moment it said, and there it's 10 pm. Where
  /// apps would have locked before that, the evening has had its lock. Where it's later, it locks as always.
  @Test(arguments: [(TimeOfDay(21, 30), false), (TimeOfDay(22, 30), true)])
  func aNightFromFurtherEastCountsForTheEveningItEndsIn(_ lock: TimeOfDay, locks: Bool) throws {
    let lived = Lived("Asia/Tokyo")
    try lived.go(17, 14, month: 11)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: lock, unlock: .init(7)))))
    lived.use(to: try lived.date(17, 23, month: 11))
    let end = try #require(lived.status.span?.unlock)
    try OtherZoneTests.move(lived, to: "Europe/London")
    let local = try lived.date(17, 22, month: 11)
    #expect(end == local)
    lived.use(to: end - 60)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: end)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(17, 23, month: 11))
    #expect(lived.isShut == locks)
    lived.use(to: try lived.date(18, 23, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// "Until Thursday" is over when the iPhone says it's Thursday, also when someone set it forward. Set back, it
  /// goes on: it was never over.
  @Test func untilThursdayGoesByTheClockOnTheIPhone() throws {
    let lived = try OldPromisesTests.setUp()
    let until = try lived.date(19, 9, month: 11)
    lived.send(.pause(.chosen, until: until))
    let real = lived.now
    OldPromisesTests.set(lived, try lived.date(18, 23, month: 11))
    #expect(!lived.isShut)
    OldPromisesTests.set(lived, try lived.date(19, 23, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
    OldPromisesTests.set(lived, real)
    #expect(!lived.isShut && lived.status.state == .paused(.chosen, until: until))
    OldPromisesTests.use(lived, to: try lived.date(18, 23, month: 11))
    #expect(!lived.isShut)
  }
}
