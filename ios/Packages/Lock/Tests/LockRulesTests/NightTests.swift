import Foundation
import Promises
import Testing

@testable import LockRules

/// What one night does, change by change.
struct NightTests {
  @Test func locksAndUnlocksByItself() throws {
    let lived = try Lived.setUp()
    #expect(lived.status.state == .open)
    #expect(
      lived.status.span == Span(lock: try lived.date(7, 23, 10), unlock: try lived.date(8, 7)))
    lived.use(to: try lived.date(7, 23, 9))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut && lived.status.isLocked)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut && lived.status.state == .open)
    let record = try #require(lived.book.nights.last)
    #expect(record.night == .dec(7) && record.start == .onTime && record.end == .onTime)
    #expect(record.version == LockNumbers.version)
  }

  @Test func anUnusedPhoneLocksAtItsFirstUse() throws {
    let lived = try Lived.setUp()
    try lived.go(8, 3)
    #expect(lived.status.state == .due)
    lived.hear()
    #expect(lived.isShut)
    try lived.pickUp(8, 8)
    let record = try #require(lived.book.nights.last)
    #expect(record.start == .firstUse)
    #expect(record.firstUse == (try lived.date(8, 3)))
    #expect(record.end == .onTime)
  }

  @Test func openingTheAppFirstIsStillAFirstUse() throws {
    let lived = try Lived.setUp()
    try lived.go(8, 3)
    lived.ask(nil)
    #expect(lived.isShut)
    lived.now += 5
    lived.hear()
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .firstUse)
  }

  @Test func aLostStartIsCaughtTenMinutesLater() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 9))
    lived.now += 60
    _ = lived.phone.calls(at: lived.now)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(7, 23, 20))
    #expect(lived.isShut)
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .late(minutes: 10))
  }

  @Test func aNightNobodyUsedThePhoneIsNotCalledMissed() throws {
    let lived = try Lived.setUp()
    try lived.pickUp(8, 9)
    #expect(!lived.isShut)
    #expect(lived.book.nights.map(\.start) == [.cantTell])
  }

  @Test func anOverdueLockOpensAtAnyWake() throws {
    for wake in [LockWake.app, .tap, .place] {
      let lived = try Lived.setUp()
      lived.use(to: try lived.date(7, 23, 30))
      try lived.go(8, 8)
      #expect(lived.status.state == .overdue(since: try lived.date(8, 7)))
      #expect(!lived.status.isLocked)
      lived.ask(wake == .tap ? .keepLocked : nil, wake)
      #expect(!lived.isShut && lived.status.state == .open)
    }
  }

  @Test func neverLocksForLessThanFifteenMinutes() throws {
    let lived = try Lived.setUp()
    try lived.pickUp(8, 6, 50)
    #expect(!lived.isShut && lived.status.state == .open)
  }

  @Test func nothingBoughtAndStillLocks() throws {
    let lived = try Lived.setUp()
    for day in 8...30 { try lived.pickUp(day, 8) }
    lived.use(to: try lived.date(30, 23, 30))
    #expect(lived.isShut)
  }

  // MARK: Lock now

  @Test func lockNowAndUndo() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 22)
    #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
    #expect(lived.isShut)
    guard case .locked(let on) = lived.status.state else {
      Issue.record("not locked")
      return
    }
    #expect(on.early && on.undoUntil == lived.now + 10)
    lived.now += 9
    #expect(lived.send(.undo(from: .app))?.refusal == nil)
    #expect(!lived.isShut && lived.status.tonight == nil)
    lived.use(to: try lived.date(7, 23, 11))
    #expect(lived.isShut)
  }

  @Test func undoIsLongerInAWidget() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 22)
    // Whatever made the lock, it's where the undo comes from that counts.
    for made in [Doorway.widget, .app] {
      lived.send(.lockNow(from: made))
      lived.now += 11
      #expect(lived.send(.undo(from: .app))?.refusal == .tooLate)
      #expect(lived.isShut)
      lived.now += 288
      #expect(lived.send(.undo(from: .widget), .tap)?.refusal == nil)
      #expect(!lived.isShut)
    }
  }

  /// Seed 108 of the proof's lives.
  @Test func gettingUpAtTheVeryMomentItLocked() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.ill, until: try lived.date(9, 12)))
    try lived.go(8, 6, 30)
    #expect(lived.send(.lockNow(from: .app))?.status.isLocked == true)
    #expect(lived.send(.imUp)?.status.isLocked == false && !lived.isShut)
  }

  @Test func undoAfterTheUsualTimeStaysLocked() throws {
    let lived = try Lived.setUp()
    lived.now = try lived.date(7, 23, 8)
    lived.send(.lockNow(from: .widget), .tap)
    lived.now = try lived.date(7, 23, 11)
    #expect(lived.send(.undo(from: .widget), .tap)?.refusal == .nothingToUndo)
    #expect(lived.isShut)
  }

  @Test func lockNowIsSixHoursEarlyAtMost() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 17, 9)
    #expect(lived.send(.lockNow(from: .app))?.refusal == .tooEarly)
    try lived.go(7, 17, 10)
    #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .early(minutes: 360))
    #expect(lived.book.nights.last?.from == .app)
  }

  @Test func noLockIsOverFourteenHours() throws {
    let lived = try Lived.setUp(lock: .init(22), unlock: .init(8))
    try lived.go(7, 17)
    #expect(lived.send(.lockNow(from: .app))?.refusal == .tooLong)
    let long = UsualHours(every: .init(lock: .init(18), unlock: .init(9)))
    #expect(lived.send(.setUsual(long))?.refusal == .tooLong)
    let planned = Span(lock: try lived.date(7, 19), unlock: try lived.date(8, 10))
    #expect(lived.send(.tonight(planned))?.refusal == .tooLong)
  }

  @Test func lockNowOnASkippedOrPausedNight() throws {
    for command in [LockCommand.skipTonight, .pause(.chosen, until: nil)] {
      let lived = try Lived.setUp()
      try lived.go(7, 20)
      lived.send(command)
      lived.now += 60
      #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
      #expect(lived.isShut)
      lived.now += 5
      lived.send(.undo(from: .app))
      #expect(!lived.isShut)
      lived.use(to: try lived.date(8, 1))
      #expect(!lived.isShut)
    }
  }

  @Test func anEarlyLockCanEndAfterAMinute() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 21)
    lived.send(.lockNow(from: .app))
    lived.now += 600
    let left = lived.status.unlocksLeft
    #expect(lived.ask(.endEarlyLock)?.refusal == nil)
    #expect(lived.isShut && lived.status.state == .waiting(opens: lived.now + 60))
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut && lived.status.state == .open && lived.status.unlocksLeft == left)
    lived.use(to: try lived.date(7, 23, 11))
    #expect(lived.isShut)
    #expect(lived.ask(.endEarlyLock)?.refusal == .notLocked)
  }

  // MARK: Later, skipped, planned

  @Test func laterIsTwoHoursInAll() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 23)
    let own = try lived.date(7, 23, 10)
    #expect(lived.send(.lockLater(own + 1800))?.refusal == nil)
    lived.use(to: own + 600)
    #expect(!lived.isShut)
    #expect(lived.send(.lockLater(own + 7200))?.refusal == nil)
    #expect(lived.send(.lockLater(own + 7260))?.refusal == .tooMuchLater)
    lived.use(to: own + 7200)
    #expect(lived.isShut && lived.status.tonight == .later)
    #expect(lived.send(.lockLater(lived.now + 60))?.refusal == .alreadyLocked)
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .onTime)
    lived.use(to: try lived.date(8, 23, 10))
    #expect(lived.isShut)
  }

  @Test func aSkipIsForOneNight() throws {
    let lived = try Lived.setUp()
    lived.send(.skipTonight)
    #expect(lived.status.state == .skipped)
    #expect(lived.status.span?.lock == (try lived.date(8, 23, 10)))
    lived.use(to: try lived.date(8, 2))
    #expect(!lived.isShut && lived.status.state == .skipped)
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.whyNotDue == .skipped)
    lived.use(to: try lived.date(8, 23, 10))
    #expect(lived.isShut)
  }

  @Test func usualAgainAfterAChange() throws {
    let lived = try Lived.setUp()
    lived.send(.skipTonight)
    lived.send(.useUsualTonight)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
  }

  @Test func aPlannedNightHasItsOwnTimes() throws {
    let lived = try Lived.setUp()
    let span = Span(lock: try lived.date(7, 22, 40), unlock: try lived.date(8, 6, 20))
    #expect(lived.send(.tonight(span))?.refusal == nil)
    lived.use(to: span.lock)
    #expect(lived.isShut && lived.status.span == span)
    lived.use(to: span.unlock)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 6, 50))
    #expect(!lived.isShut)
    #expect(lived.book.nights.last?.planned == span)
  }

  @Test func turningInIsNeverLater() throws {
    let lived = try Lived.setUp()
    let friend = UUID()
    try lived.go(7, 20)
    lived.send(.turnIn(try lived.date(7, 23, 30), with: friend))
    #expect(lived.status.tonight == nil)
    lived.send(.turnIn(try lived.date(7, 22, 50), with: friend))
    #expect(lived.status.tonight == .turnIn(with: friend))
    let other = UUID()
    lived.send(.turnIn(try lived.date(7, 22, 30), with: other))
    #expect(lived.status.tonight == .turnIn(with: other))
    try lived.go(7, 22, 31)
    #expect(
      lived.send(.turnIn(try lived.date(7, 22, 30), with: friend))?.refusal == .alreadyLocked
        && lived.isShut)
    let early = try Lived.setUp()
    #expect(
      early.send(.turnIn(try early.date(7, 16), with: friend))?.refusal == .tooEarly)
    #expect(early.send(.turnIn(try early.date(7, 13), with: friend))?.refusal == .tooLate)
  }
}
