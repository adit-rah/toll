import Foundation
import Promises
import Testing

@testable import LockRules

/// More of what the lock before this one promised: the week's unlocks, what iPhone refuses, and clocks.
struct OldPromisesAgainTests {
  static func setUp() throws -> Lived { try OldPromisesTests.setUp() }
  static func use(_ lived: Lived, to date: Date) { OldPromisesTests.use(lived, to: date) }

  /// Three on Tuesday to Thursday, none on Sunday or before Monday noon, and three again after it.
  @Test func theWeekRefillsOnMondayAtNoon() throws {
    let lived = try Self.setUp()
    for day in 17...19 {
      Self.use(lived, to: try lived.date(day, 23, month: 11))
      #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
      Self.use(lived, to: lived.now + 420)
      #expect(lived.isShut)
    }
    for (day, hour, minute) in [(20, 23, 0), (22, 23, 0), (23, 1, 0)] {
      Self.use(lived, to: try lived.date(day, hour, minute, month: 11))
      #expect(lived.send(.unlock(.fiveMinutes))?.refusal == .noUnlocksLeft)
    }
    Self.use(lived, to: try lived.date(23, 11, 59, month: 11))
    lived.ask(nil)
    #expect(lived.status.unlocksLeft == 0)
    Self.use(lived, to: try lived.date(23, 12, month: 11))
    lived.ask(nil)
    #expect(lived.status.unlocksLeft == 3)
    Self.use(lived, to: try lived.date(23, 23, month: 11))
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
  }

  /// One used on Tuesday. The next week has three, not five, and a clock set back a week brings none back.
  @Test(arguments: [false, true]) func nothingIsCarriedOverOrComesBack(restarts: Bool) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(24, 23, month: 11))
    #expect(lived.status.unlocksLeft == 3)
    lived.send(.unlock(.fiveMinutes))
    Self.use(lived, to: try lived.date(25, 8, month: 11))
    #expect(lived.status.unlocksLeft == 2)
    if restarts { lived.phone.ticks = Ticks(boot: "b", seconds: 30) }
    OldPromisesTests.set(lived, try lived.date(18, 23, month: 11))
    #expect(lived.status.unlocksLeft == 2)
    guard !restarts else { return }
    let other = try Self.setUp()
    Self.use(other, to: try other.date(24, 23, month: 11))
    other.send(.unlock(.fiveMinutes))
    Self.use(other, to: try other.date(30, 23, month: 11))
    #expect(other.status.unlocksLeft == 3)
  }

  /// Each timer iPhone can refuse, at the lock time and at every way to open: never open without one that locks
  /// again, but by "It's urgent", which every later look makes up for. Never locked past 7.
  @Test(arguments: ["", "end", "check", "relock", "wait", "night", "midday", "soon", "again"])
  func whateverIsRefused(_ kind: String) throws {
    for command in [LockCommand.unlock(.urgent), .unlock(.fiveMinutes), .lockNow(from: .app)] {
      let lived = try Self.setUp()
      let isEarly = command == .lockNow(from: .app)
      Self.use(lived, to: try lived.date(17, isEarly ? 21 : 23, month: 11))
      lived.phone.refuses = { $0.name.hasPrefix(kind) }
      let refusal = lived.send(command)?.refusal
      let what = "\(kind) \(command) \(String(describing: refusal))"
      let end = try lived.date(18, 7, month: 11)
      if !lived.isShut, !isEarly {
        let hasTimer = lived.phone.timers.keys.contains { $0.hasPrefix("relock") }
        #expect(hasTimer || lived.status.hasNoTimerToLock, "\(what): open, and nobody says so")
        if command != .unlock(.urgent) { #expect(hasTimer, "\(what)") }
      }
      Self.use(lived, to: lived.now + 480)
      lived.ask(nil)
      if !isEarly { #expect(lived.isShut && lived.broken() == nil, "\(what): still open") }
      Self.use(lived, to: end)
      #expect(!lived.isShut, "\(what): locked past 7")
    }
  }

  /// The call that opens them for 5 minutes comes 20 minutes late.
  @Test func anUnlockThatNeverOpenedIsntSpent() throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 23, month: 11))
    lived.send(.unlock(.fiveMinutes))
    lived.phone.ticks?.seconds += 1200
    lived.now += 1200
    lived.hear()
    lived.ask(nil)
    let isOpen = !lived.isShut
    Self.use(lived, to: lived.now + 420)
    #expect(lived.isShut)
    #expect(lived.status.unlocksLeft == (isOpen ? 2 : 3))
  }

  /// iPhone corrects its clock by a second or a minute during the lock. The 5 minutes still end at their timer.
  @Test(arguments: [-59.0, -1, 1, 59]) func aSmallCorrectionKeepsTheFiveMinutes(_ by: Double) throws
  {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 23, month: 11))
    lived.send(.unlock(.fiveMinutes))
    Self.use(lived, to: lived.now + 60)
    #expect(!lived.isShut)
    lived.now += by
    Self.use(lived, to: lived.now + 360)
    #expect(lived.isShut)
  }

  /// Restarted at 11 pm, and the clock says 9:45 pm. The night is still to come.
  @Test func setBackAcrossARestartThereIsNoSpareHour() throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 23, month: 11))
    lived.phone.ticks = Ticks(boot: "b", seconds: 60)
    OldPromisesTests.set(lived, try lived.date(17, 21, 45, month: 11))
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(17, 22, 31, month: 11))
    #expect(lived.isShut)
    Self.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut)
  }

  /// The clocks go back in the night, and 2 minutes in they're in Paris, where they do too. Nine and a half hours.
  @Test func theHourMoreIsKeptAfterAZoneChange() throws {
    let lived = Lived("Europe/London")
    try lived.go(24, 14, month: 10)
    lived.phone.ticks = Ticks(boot: "a", seconds: 5 * 86_400)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7)))))
    Self.use(lived, to: try lived.date(24, 22, 33, month: 10))
    let end = try lived.date(25, 7, month: 10)
    lived.calendar.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
    lived.ask(nil)
    Self.use(lived, to: end - 60)
    #expect(lived.isShut && lived.broken() == nil)
    Self.use(lived, to: end)
    #expect(!lived.isShut)
  }

  /// Something is asked while the clock is ahead, and at 10:45 pm it's put right. That night still locks, and ends
  /// at 7.
  @Test(arguments: [
    LockCommand?.none, .unlock(.urgent), .unlock(.fiveMinutes), .lockAgain, .unlockForHelp,
  ])
  func askedWhileAheadAndPutRightInTheNight(_ command: LockCommand?) throws {
    for hours in [3.0, 5, 26, 30] {
      let lived = try Self.setUp()
      Self.use(lived, to: try lived.date(17, 20, month: 11))
      OldPromisesTests.set(lived, lived.now + hours * 3600)
      Self.use(lived, to: lived.now + 9780)
      if let command { lived.send(command) }
      Self.use(lived, to: lived.now + 120)
      OldPromisesTests.set(lived, lived.now - hours * 3600)
      let isHelp = command == .unlockForHelp
      Self.use(lived, to: lived.now + (isHelp ? 3700 : 420))
      #expect(lived.isShut && lived.broken() == nil, "\(hours) h ahead: open")
      Self.use(lived, to: try lived.date(18, 6, 59, month: 11))
      #expect(lived.isShut, "\(hours) h ahead: opened early")
      Self.use(lived, to: try lived.date(18, 7, month: 11))
      #expect(!lived.isShut, "\(hours) h ahead: past 7")
    }
  }
}
