import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Small things left after the mends.
struct LastLookBreakerTests {
  /// 14 hours by the clock in one place are 15 in another where an hour comes twice that night.
  @Test func aPlannedNightThatFliesIsntOver14Hours() throws {
    let lived = Lived("Asia/Tokyo", onIPhone: true)
    try lived.go(31, 10, month: 10)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(18), unlock: .init(7)))))
    let planned = Span(
      lock: try lived.date(31, 17, month: 10), unlock: try lived.date(1, 7, month: 11))
    #expect(lived.send(.tonight(planned))?.refusal == nil)
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    lived.ask(nil)
    lived.use(to: try lived.date(31, 17, month: 10))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The way out has just opened the earlier lock's shield, so it can't say nothing was locked.
  @Test func urgentOverTheEarlierLockSaysItOpened() throws {
    let lived = Lived(onIPhone: true)
    try lived.go(8, 1)
    (lived.phone.saved, lived.phone.oldShut) = (.earlier, true)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil)
    #expect(!lived.isShut)
  }

  /// The disk is full, so the file still has the daytime lock that ended at 3.
  @Test func aLockThatEndedIsntOnThePage() throws {
    let lived = try Lived.setUp()
    let id = UUID()
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: id, name: "Study", weekdays: Set(1...7), from: .init(0, 30), to: .init(3))))
    lived.send(.choose(AppChoice(data: Data([9]), count: 1), for: id))
    lived.use(to: try lived.date(8, 1))
    lived.phone.canWrite = false
    lived.use(to: try lived.date(8, 3, 30))
    #expect(lived.phone.shut.count == 1 && lived.status.isLocked)
    #expect(lived.status.daytime.isEmpty, "\(lived.status.daytime)")
  }
}
