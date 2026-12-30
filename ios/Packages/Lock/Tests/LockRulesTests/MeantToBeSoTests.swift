import Foundation
import Promises
import Testing

@testable import LockRules

/// Rules about clocks that could have been others. They're meant to be these: each is the simplest, and says what
/// the iPhone in their hand says.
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

  /// Two ways out by setting the clock, left open on purpose. "It's urgent" opens apps at any time, so nobody
  /// needs them, and closing them would lock someone whose clock really was wrong.
  ///
  /// The clock was two hours slow, and was put right in the evening. Set back by as much at night, it looks like
  /// one that had been ahead, and the lock ends until its time comes again.
  @Test func aClockThatWasSlowCanBeSetBackAtNight() throws {
    let lived = try OldPromisesTests.setUp()
    OldPromisesTests.use(lived, to: try lived.date(17, 18, month: 11))
    OldPromisesTests.set(lived, lived.now + 7200)
    OldPromisesTests.use(lived, to: try lived.date(17, 23, 30, month: 11))
    #expect(lived.isShut)
    OldPromisesTests.set(lived, lived.now - 7200)
    #expect(!lived.isShut && lived.broken() == nil)
    OldPromisesTests.use(lived, to: try lived.date(17, 22, 31, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// A minute before the lock it's set to ten minutes before the unlock time, when it's too late to lock, and put
  /// right once the lock would have begun. That night counts as over, and the next one locks.
  @Test func aNightCanBeSkippedByTheLastMinutesOfIt() throws {
    let lived = try OldPromisesTests.setUp()
    OldPromisesTests.use(lived, to: try lived.date(17, 22, 29, month: 11))
    OldPromisesTests.set(lived, try lived.date(18, 6, 50, month: 11))
    #expect(!lived.isShut)
    OldPromisesTests.use(lived, to: lived.now + 120)
    OldPromisesTests.set(lived, try lived.date(17, 22, 31, month: 11))
    #expect(!lived.isShut)
    OldPromisesTests.use(lived, to: try lived.date(18, 1, month: 11))
    #expect(!lived.isShut && lived.broken() == nil)
    OldPromisesTests.use(lived, to: try lived.date(18, 22, 31, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
  }
}
