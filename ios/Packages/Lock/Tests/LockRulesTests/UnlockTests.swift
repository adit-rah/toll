import Foundation
import Promises
import Testing

@testable import LockRules

/// Opening apps for 5 minutes, and getting up.
struct UnlockTests {
  /// 1:00 am, locked since 11:10 pm.
  func night() throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 10))
    try lived.pickUp(8, 1)
    return lived
  }

  @Test func urgentOpensNowAndLocksAgain() throws {
    let lived = try night()
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
    #expect(!lived.isShut)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: lived.now + 300))
    lived.use(to: lived.now + 299)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 1)
    #expect(lived.isShut && lived.status.unlocksLeft == 3)
    for _ in 0..<10 {
      #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
      lived.use(to: lived.now + 300)
      #expect(lived.isShut)
    }
  }

  @Test func fiveMinutesAfterAMinute() throws {
    let lived = try night()
    lived.send(.unlock(.fiveMinutes), .tap)
    #expect(lived.isShut && lived.status.unlocksLeft == 3)
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut && lived.status.unlocksLeft == 2)
    // Counted from when apps opened, not from when it was asked for.
    lived.use(to: lived.now + 299)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 1)
    #expect(lived.isShut)
  }

  @Test func threeAWeekThenOnlyUrgent() throws {
    let lived = try night()
    for _ in 0..<3 {
      #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
      lived.use(to: lived.now + 360)
    }
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == .noUnlocksLeft)
    #expect(lived.isShut)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil)
    #expect(!lived.isShut)
  }

  @Test func theWeekStartsOnMondayAtNoon() throws {
    let lived = try Lived.setUp()
    try lived.pickUp(14, 1)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 360)
    #expect(lived.status.unlocksLeft == 2)
    try lived.pickUp(14, 11, 59)
    #expect(lived.status.unlocksLeft == 2)
    try lived.pickUp(14, 12)
    #expect(lived.status.unlocksLeft == 3)
  }

  @Test func keepThemLocked() throws {
    let lived = try night()
    lived.send(.unlock(.fiveMinutes))
    lived.now += 30
    lived.send(.keepLocked, .tap)
    lived.use(to: lived.now + 120)
    #expect(lived.isShut && lived.status.unlocksLeft == 3)
  }

  @Test func urgentDuringTheWaitCountsNothing() throws {
    let lived = try night()
    lived.send(.unlock(.fiveMinutes))
    lived.now += 30
    lived.send(.unlock(.urgent))
    #expect(!lived.isShut && lived.status.unlocksLeft == 3)
    let open = lived.status.state
    lived.now += 100
    lived.send(.unlock(.fiveMinutes))
    #expect(lived.status.state == open)
    lived.use(to: lived.now + 200)
    #expect(lived.isShut)
  }

  @Test func putDownDuringTheWaitCountsNothing() throws {
    let lived = try night()
    lived.send(.unlock(.fiveMinutes))
    lived.now += 3600
    lived.hear()
    #expect(lived.isShut && lived.status.unlocksLeft == 3)
  }

  @Test func lockedAgainSoonIsGivenBack() throws {
    for (after, left) in [(100.0, 3), (130, 2)] {
      let lived = try night()
      lived.send(.unlock(.fiveMinutes))
      lived.use(to: lived.now + 60)
      lived.now += after
      #expect(lived.send(.lockAgain)?.refusal == nil)
      #expect(lived.isShut && lived.status.unlocksLeft == left)
      #expect(lived.send(.lockAgain)?.refusal == .alreadyLocked)
    }
  }

  @Test func nearTheMorningItStaysOpen() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 10))
    try lived.pickUp(8, 6, 56)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut && lived.status.unlocksLeft == 3)
    for _ in 0..<10 {
      lived.use(to: lived.now + 60)
      #expect(!lived.isShut)
    }
  }

  /// The phone restarts, or is put down, while apps are open: the first use after it locks them.
  @Test func locksAgainHoursLater() throws {
    let lived = try night()
    lived.send(.unlock(.urgent))
    try lived.pickUp(8, 5)
    #expect(lived.isShut)
  }

  @Test func imUp() throws {
    let lived = try night()
    #expect(lived.send(.imUp)?.refusal == .tooEarly)
    try lived.pickUp(8, 6, 10)
    #expect(lived.send(.imUp)?.refusal == nil)
    #expect(!lived.isShut && lived.status.unlocksLeft == 3)
    lived.use(to: try lived.date(8, 9))
    #expect(!lived.isShut)
    #expect(lived.book.nights.last?.end == .imUp)
    lived.use(to: try lived.date(8, 23, 10))
    #expect(lived.isShut)
  }

  /// With 30 seconds left of either kind, "It's urgent" gives its whole time again, also when iPhone
  /// takes no timer for it or the disk is full.
  @Test(arguments: [UnlockKind.fiveMinutes, .urgent], ["", "relock", "disk"])
  func urgentWhileOpenStartsAgain(first: UnlockKind, trouble: String) throws {
    let lived = try night()
    lived.send(.unlock(first), .tap)
    if first == .fiveMinutes { lived.use(to: lived.now + 60) }
    lived.now += 270
    let left = lived.status.unlocksLeft
    lived.phone.refuses = { !trouble.isEmpty && $0.name.hasPrefix(trouble) }
    lived.phone.canWrite = trouble != "disk"
    let tap = lived.now
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
    #expect(!lived.isShut)
    (lived.phone.canWrite, lived.phone.refuses) = (true, { _ in false })
    if trouble != "disk" {
      #expect(lived.status.state == .unlocked(.urgent, locksAgain: tap + 300))
      #expect(lived.status.hasNoTimerToLock == (trouble == "relock"))
      #expect(lived.status.unlocksLeft == left)
      lived.use(to: tap + 299)
      #expect(!lived.isShut)
      lived.use(to: tap + 360)
      if trouble == "relock" { lived.ask(nil, .tap) }
      #expect(lived.isShut && lived.broken() == nil)
      #expect(!lived.phone.timers.keys.contains { $0.hasPrefix("relock.") })
    }
    lived.use(to: try lived.date(8, 7, 1))
    #expect(!lived.isShut)
  }

  @Test func urgentAfterImUpChangesNothing() throws {
    let lived = try night()
    try lived.pickUp(8, 6, 30)
    lived.send(.imUp)
    let before = lived.status
    #expect(lived.send(.unlock(.urgent)) == .refused(.notLocked, before))
    #expect(!lived.isShut && lived.status == before)
  }

  @Test func nothingToOpen() throws {
    let lived = try Lived.setUp()
    #expect(lived.send(.unlock(.urgent))?.refusal == .notLocked)
    #expect(lived.send(.imUp)?.refusal == .notLocked)
    #expect(lived.send(.lockAgain)?.refusal == .notLocked)
  }

  @Test func theRecordKeepsWhatWasOpened() throws {
    let lived = try night()
    let first = lived.now
    lived.send(.unlock(.urgent))
    lived.use(to: lived.now + 600)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 600)
    try lived.pickUp(8, 8)
    let record = try #require(lived.book.nights.last)
    #expect(record.urgent == 1 && record.unlocks == 1)
    #expect(record.unlockedAt == [first, first + 660])
  }
}
