import Foundation
import Promises
import Testing

@testable import LockRules

/// Someone can always get out. "It's urgent" and "I'm up" open apps when nothing can be read or written
/// down, and what a page says is what the phone does.
struct WayOutTests {
  enum Trouble: CaseIterable { case fullDisk, gone, damaged, damagedAndFull, unreadable, noFolder }

  /// Locked from 11 pm to 7 am, and then something goes wrong with the file.
  func locked(_ trouble: Trouble, _ day: Int = 7, _ hour: Int = 23, _ minute: Int = 30) throws
    -> Lived
  {
    let lived = try Lived.setUp(lock: .init(23))
    lived.use(to: try lived.date(day, hour, minute))
    #expect(lived.isShut == lived.status.isLocked)
    lived.happens(trouble)
    return lived
  }

  @Test(arguments: Trouble.allCases, [LockWake.app, .tap])
  func urgentAlwaysOpens(trouble: Trouble, wake: LockWake) throws {
    try alwaysOpens(.unlock(.urgent), trouble, wake)
    try alwaysOpens(.unlockForHelp, trouble, wake)
  }

  private func alwaysOpens(_ command: LockCommand, _ trouble: Trouble, _ wake: LockWake) throws {
    let lived = try locked(trouble)
    let answer = try #require(lived.send(command, wake))
    #expect(!lived.isShut && answer.refusal == nil)
    #expect(!answer.status.isLocked && !lived.status.isLocked)
    // Nobody may promise when they lock again.
    #expect(answer.status.hasNoTimerToLock)
  }

  @Test(arguments: Trouble.allCases, [LockWake.app, .tap])
  func gettingUpAlwaysOpens(trouble: Trouble, wake: LockWake) throws {
    let lived = try locked(trouble, 8, 6, 30)
    let answer = try #require(lived.send(.imUp, wake))
    #expect(!lived.isShut && answer.refusal == nil)
    #expect(!answer.status.isLocked && !lived.status.isLocked)
  }

  /// Asked first, looked at after: a page is drawn before anyone taps.
  @Test(arguments: Trouble.allCases)
  func whatItSaysIsWhatThePhoneDoes(trouble: Trouble) throws {
    let lived = try locked(trouble)
    #expect(lived.isShut && lived.status.isLocked)
    lived.ask(nil)
    #expect(lived.isShut && lived.status.isLocked)
    for command in [LockCommand.skipTonight, .unlock(.fiveMinutes), .lockAgain, .resume] {
      let answer = try #require(lived.send(command))
      #expect(answer.status.isLocked == lived.isShut, "\(command)")
      #expect(lived.status.isLocked == lived.isShut, "\(command)")
    }
  }

  /// Seeds 6 and 231 of the proof's lives.
  @Test func aLockThatCouldntBeWrittenDownIsntCalledOne() throws {
    let lived = try Lived.setUp(lock: .init(23))
    lived.use(to: try lived.date(7, 22))
    lived.happens(.fullDisk)
    let answer = try #require(lived.send(.lockNow(from: .app)))
    #expect(answer.refusal == .readOnly && !answer.status.isLocked && !lived.isShut)
  }

  /// Seeds 50 and 116. Nothing knows which apps to lock again, so only the ways out open them.
  @Test(arguments: [Trouble.gone, .damaged])
  func fiveMinutesIsRefusedWhenNothingCanLockAgain(trouble: Trouble) throws {
    let lived = try locked(trouble)
    lived.ask(nil)
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == .readOnly)
    lived.use(to: try lived.date(7, 23, 45))
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  /// They're told, and choosing apps and times is all it takes.
  @Test(arguments: [Trouble.gone, .damaged], [true, false])
  func afterALostFileAppsAreChosenAgain(trouble: Trouble, duringALock: Bool) throws {
    let lived = try locked(trouble, 7, duringALock ? 23 : 21, 30)
    try lived.go(8, duringALock ? 1 : 12)
    #expect(duringALock || lived.status.state == .broken(.filesUnusable))
    lived.ask(nil)
    #expect(lived.book.needsApps)
    try lived.pickUp(8, duringALock ? 8 : 12)
    lived.ask(nil)
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone))
    lived.send(.choose(AppChoice(data: Data([1]), count: 6)))
    #expect(lived.status.state == .notSetUp(.times) && !lived.book.needsApps)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 23))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// A look that can't be written down leaves apps open, and says why.
  @Test func aFullDiskAtTheLockTime() throws {
    let lived = try Lived.setUp(lock: .init(23))
    lived.happens(.fullDisk)
    lived.use(to: try lived.date(7, 23, 30))
    #expect(!lived.isShut && !lived.status.isLocked)
    let result = lived.run.wake(.app, id: UUID(), at: lived.now)
    #expect(result?.status.state == .broken(.filesUnusable))
    #expect(result?.status.hasNoTimerToLock == true)
    lived.phone.canWrite = true
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  /// The disk fills up overnight. The lock is written down and its timer is set, so it stays.
  @Test func aFullDiskDuringALock() throws {
    let lived = try locked(.fullDisk)
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == .readOnly)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut && lived.status.isLocked && lived.broken() == nil)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut && !lived.status.isLocked)
  }

  /// The same, and then iPhone forgets every timer and takes no new one.
  @Test func aFullDiskAndNoTimers() throws {
    let lived = try locked(.fullDisk)
    lived.phone.timers = [:]
    lived.phone.refuses = { _ in true }
    lived.ask(nil)
    #expect(!lived.isShut && !lived.status.isLocked)
  }

  /// Seeds 37 and 301: the disk is full, and then the clock is set. The file can't be put right.
  @Test(arguments: [3.6, -8.5])
  func aFullDiskAndAnotherTime(hours: Double) throws {
    let lived = try Lived.setUp(lock: .init(23))
    lived.phone.ticks = Ticks(boot: "a", seconds: 0)
    lived.use(to: try lived.date(8, 1))
    lived.ask(nil)
    lived.happens(.fullDisk)
    lived.now += hours * 3600
    lived.ask(nil)
    #expect(!lived.isShut && !lived.status.isLocked)
  }

  /// Seed 289: the file is damaged and iPhone takes no timer, so nothing would open them in time.
  @Test func aDamagedFileAndNoTimers() throws {
    let lived = try locked(.damaged)
    lived.phone.refuses = { _ in true }
    lived.ask(nil)
    #expect(!lived.isShut)
  }

  /// Seed 135: that access is gone matters more than that it can't be written down.
  @Test func accessGoesWithAFullDisk() throws {
    let lived = try locked(.fullDisk)
    lived.phone.access = .off
    let result = lived.run.wake(.app, id: UUID(), at: lived.now)
    #expect(result?.status.state == .broken(.accessOff) && !lived.status.isLocked)
  }

  /// It opened, and there's room again: the next look finds a file that says "locked".
  @Test func whenThereIsRoomAgainEverythingAgrees() throws {
    let lived = try locked(.fullDisk)
    lived.send(.unlock(.urgent))
    for _ in 0..<3 { lived.ask(nil) }
    lived.use(to: lived.now + 300)
    #expect(!lived.isShut)
    lived.phone.canWrite = true
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Seeds 181 and 188: every timer was forgotten and iPhone takes no new one. Nothing would open apps
  /// in the morning, so they open now, and it says why.
  @Test func forgottenAndRefusedTimersOpen() throws {
    let lived = try Lived.setUp(lock: .init(23))
    lived.use(to: try lived.date(7, 23, 30))
    lived.phone.timers = [:]
    lived.phone.refuses = { _ in true }
    lived.ask(nil)
    #expect(!lived.isShut && lived.status.state == .broken(.timersRefused))
  }
}

extension Lived {
  func happens(_ trouble: WayOutTests.Trouble) {
    switch trouble {
    case .fullDisk: phone.canWrite = false
    case .gone:
      phone.hadOne = true
      phone.saved = .nothing
    case .damaged, .damagedAndFull:
      phone.data = Data("{".utf8)
      if trouble == .damagedAndFull { phone.canWrite = false }
    case .unreadable: phone.saved = .unreadable
    case .noFolder: phone.saved = .nowhere
    }
  }
}
