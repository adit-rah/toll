import Foundation
import Promises
import Testing

@testable import LockRules

/// What happens when iPhone itself lets the lock down. Nothing here may unlock
/// by accident, and nothing may say "locked" when nothing is.
struct FailureTests {
  func locked() throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    return lived
  }

  // MARK: Timers

  @Test func noLockWithoutATimerThatUnlocks() throws {
    let lived = try Lived.setUp()
    lived.phone.timers = [:]
    lived.phone.refuses = { !$0.name.hasPrefix("day") }
    try lived.go(7, 22)
    #expect(lived.send(.lockNow(from: .app))?.refusal == .timerRefused)
    #expect(!lived.isShut && lived.status.state == .broken(.timersRefused))
    lived.now = try lived.date(7, 23, 10)
    lived.ask(nil)
    #expect(!lived.isShut && lived.status.state == .broken(.timersRefused))
    #expect(lived.book.faults.contains { $0.kind == .timerRefused })
    lived.phone.refuses = { _ in false }
    lived.now += 600
    lived.ask(nil)
    #expect(lived.isShut)
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .late(minutes: 10))
  }

  /// Whoever saves new times hears at once that iPhone took no timer for them, not at the lock time.
  @Test func aRefusedTimerIsReported() throws {
    let lived = try Lived.setUp()
    lived.phone.refuses = { _ in true }
    let answer = try #require(
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(6))))))
    #expect(answer.status.state == .broken(.timersRefused))
    #expect(lived.book.faults.contains { $0.kind == .timerRefused })
  }

  /// Tonight already had its own times, and its timer goes when they change. It can't be what unlocks.
  @Test func aTimerAboutToBeStoppedUnlocksNothing() throws {
    let lived = try Lived.setUp()
    let tonight = Span(lock: try lived.date(7, 23, 40), unlock: try lived.date(8, 5))
    lived.phone.refuses = { $0.name.hasPrefix("end.") }
    #expect(lived.send(.tonight(tonight))?.refusal == nil)
    lived.phone.refuses = { _ in true }
    lived.use(to: try lived.date(7, 22))
    #expect(lived.send(.lockNow(from: .app))?.refusal == .timerRefused)
    #expect(!lived.isShut && lived.broken() == nil)
    lived.use(to: tonight.lock)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The clock is set back, so the timers iPhone has are for the wrong moment, and it takes no other.
  @Test func aLockThatNothingWouldEndOpens() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.ticks = Ticks(boot: "a", seconds: 0)
    lived.ask(nil)
    lived.now -= 3 * 3600
    lived.phone.refuses = { _ in true }
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.book.faults.contains { $0.kind == .timerRefused })
    lived.phone.refuses = { _ in false }
    // By the clock it's 10 pm again, and that evening's lock comes at its time.
    lived.use(to: try lived.date(7, 23, 9))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
  }

  /// Each timer refused in turn, on every kind of night.
  @Test func neverOpenWithoutATimerThatLocks() throws {
    let kinds = ["end", "check", "relock", "tonight", "night", "wait", "midday"]
    for kind in kinds {
      for unlock in [UnlockKind.urgent, .fiveMinutes] {
        let lived = try locked()
        lived.phone.refuses = { $0.name.hasPrefix(kind) }
        let refusal = lived.send(.unlock(unlock), .tap)?.refusal
        let needs = unlock == .fiveMinutes && ["relock", "wait"].contains(kind)
        #expect(refusal == (needs ? .timerRefused : nil), "\(kind) \(unlock)")
        #expect(lived.isShut == (unlock == .fiveMinutes))
        #expect(lived.status.hasNoTimerToLock == (unlock == .urgent && kind == "relock"))
        lived.use(to: lived.now + 360)
        if unlock == .urgent, kind == "relock" { lived.ask(nil, .tap) }
        #expect(lived.isShut)
        lived.use(to: try lived.date(8, 7, 1))
        #expect(!lived.isShut)
      }
    }
  }

  /// "It's urgent" is the one that opens without a timer. Until its time is over every look tries to
  /// set one, and any look after it locks.
  @Test func urgentWithoutATimer() throws {
    let lived = try locked()
    lived.phone.refuses = { $0.name.hasPrefix("relock") }
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
    #expect(!lived.isShut && lived.status.hasNoTimerToLock)
    lived.phone.refuses = { _ in false }
    lived.now += 60
    lived.ask(nil)
    #expect(!lived.isShut && !lived.status.hasNoTimerToLock)
    lived.use(to: lived.now + 240)
    #expect(lived.isShut)
  }

  @Test func aLostRelockTimerShutsAppsAtOnce() throws {
    let lived = try locked()
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut)
    lived.phone.timers = lived.phone.timers.filter { !$0.key.hasPrefix("relock") }
    lived.phone.refuses = { $0.name.hasPrefix("relock") }
    lived.now += 60
    lived.ask(nil)
    #expect(lived.isShut)
  }

  @Test func timersIPhoneDroppedComeBack() throws {
    let lived = try Lived.setUp()
    let all = lived.phone.timers.keys.sorted()
    lived.phone.timers = lived.phone.timers.filter { $0.key.hasPrefix("midday") }
    // One an earlier version of the app left behind.
    lived.phone.timers["door"] = lived.phone.timers["midday.1201-1800"]
    lived.ask(nil)
    #expect(lived.phone.timers.keys.sorted() == all)
  }

  /// iPhone forgot every timer, and then an old call comes in. Seeds 27 and 833 of the proof's lives.
  @Test(arguments: [true, false], [true, false])
  func anOldCallAfterEveryTimerWasForgotten(locked: Bool, refuses: Bool) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, locked ? 23 : 22, 30))
    lived.phone.timers = [:]
    lived.phone.refuses = { _ in refuses }
    try lived.go(7, 23, 40)
    lived.ask(nil, .timer("midday", isStart: false))
    // Nothing else is sure to wake the lock in the morning.
    let end = try lived.date(8, 7)
    #expect(lived.isShut == !refuses && lived.broken() == nil)
    #expect(
      lived.isShut == lived.phone.timers.values.contains { $0.timer.frees(end, in: lived.calendar) }
    )
    lived.phone.refuses = { _ in false }
    lived.ask(nil)
    #expect(lived.phone.timers.keys.contains("night.2310-0700") && lived.broken() == nil)
  }

  @Test func aWakeThatNeverCameIsNoticed() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 9))
    try lived.go(7, 23, 30)
    lived.ask(nil)
    #expect(lived.isShut)
    #expect(!lived.book.faults.contains { $0.kind == .wakeMissed })
    lived.now += 180
    lived.ask(nil)
    #expect(lived.book.faults.contains { $0.kind == .wakeMissed && $0.detail.hasPrefix("night") })
    #expect(lived.phone.timers.values.allSatisfy { $0.since == lived.now })
    try lived.pickUp(8, 8)
    #expect(lived.book.nights.last?.start == .late(minutes: 20))
  }

  @Test func aWakeThatWasCutOffIsNoticed() throws {
    let lived = try Lived.setUp()
    lived.phone.steps = 3
    lived.send(.skipTonight)
    lived.phone.steps = nil
    lived.ask(nil)
    #expect(lived.book.faults.contains { $0.kind == .wakeCutOff })
    lived.now += 7200
    lived.ask(nil)
    #expect(lived.book.faults.count { $0.kind == .wakeCutOff } == 1)
  }

  /// iPhone's call can come a moment before the minute it was set for.
  @Test func aCallJustBeforeItsTimeCounts() throws {
    let lived = try Lived.setUp()
    lived.now = try lived.date(7, 23, 10) - 1
    lived.ask(nil, .timer("night.2310-0700", isStart: true))
    #expect(lived.isShut)
    lived.now = try lived.date(8, 1)
    lived.send(.unlock(.fiveMinutes))
    let wait = try #require(lived.phone.timers.keys.first { $0.hasPrefix("wait") })
    let relock = try #require(lived.phone.timers.keys.first { $0.hasPrefix("relock") })
    lived.now += 59
    lived.ask(nil, .timer(wait, isStart: true))
    #expect(!lived.isShut)
    lived.now += 300
    lived.ask(nil, .timer(relock, isStart: true))
    #expect(lived.isShut)
    lived.now = try lived.date(8, 7) - 1
    lived.ask(nil, .timer("night.2310-0700", isStart: false))
    #expect(!lived.isShut)
  }

  /// "It's urgent" during the wait is a new unlock, with a timer of its own from the first step.
  @Test func anUnlockThatReplacesAnotherHasItsOwnTimer() throws {
    let lived = try locked()
    lived.send(.unlock(.fiveMinutes))
    let old = try #require(lived.phone.timers.keys.first { $0.hasPrefix("relock") })
    lived.now += 20
    lived.send(.unlock(.urgent))
    let new = lived.phone.timers.keys.filter { $0.hasPrefix("relock") }
    #expect(new.count == 1 && !new.contains(old))
    #expect(!lived.phone.timers.keys.contains { $0.hasPrefix("wait") })
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
  }

  // MARK: Permission and apps

  @Test func withoutAccessItSaysSoAtOnce() throws {
    let lived = try locked()
    lived.phone.access = .off
    lived.ask(nil)
    #expect(lived.status.state == .broken(.accessOff) && !lived.status.isLocked)
    #expect(lived.book.faults.last?.kind == .accessOff)
    #expect(lived.send(.unlock(.urgent))?.status.isLocked == false)
    lived.phone.access = .allowed
    lived.now += 600
    lived.ask(nil)
    // iPhone no longer knows what was chosen, so nothing may be called locked.
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone))
    lived.ask(.choose(AppChoice(data: Data([2]), count: 1)))
    #expect(lived.isShut && lived.status.isLocked)
  }

  @Test func aNightWithoutAccessWasMissed() throws {
    let lived = try Lived.setUp()
    lived.phone.access = .off
    lived.use(to: try lived.date(8, 9))
    #expect(!lived.isShut && lived.book.nights.last?.start == .never)
  }

  @Test func appsThatCantBeReadAreNotLocked() throws {
    let lived = try Lived.setUp()
    lived.phone.appsReadable = false
    lived.use(to: try lived.date(7, 23, 30))
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone))
    #expect(lived.book.faults.contains { $0.kind == .appsUnreadable })
    lived.phone.appsReadable = true
    #expect(lived.ask(.choose(AppChoice(data: Data([2]), count: 1)))?.refusal == nil)
    #expect(lived.isShut)
  }

  @Test func aFileFromLaterNamesAnAccessThisOneDoesntKnow() throws {
    let lived = try locked()
    try lived.edit { $0["access"] = "approvedForTheWeek" }
    #expect(lived.status.state == .broken(.accessOff))
  }

  @Test func beforeSetupItSaysWhatIsMissing() throws {
    let lived = Lived()
    lived.phone.access = .notAsked
    lived.run.begin(
      with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: lived.now)
    #expect(lived.status.state == .notSetUp(.access))
    lived.phone.access = .allowed
    lived.ask(nil)
    #expect(lived.status.state == .notSetUp(.apps))
    lived.ask(.choose(AppChoice(data: Data([1]), count: 1)))
    #expect(lived.status.state == .notSetUp(.times))
    #expect(lived.phone.timers.isEmpty)
  }

  @Test func deletingEverythingUnlocksFirst() throws {
    let lived = try locked()
    #expect(lived.send(.deleteEverything)?.refusal == nil)
    #expect(!lived.isShut && lived.phone.timers.isEmpty)
    #expect(lived.book.usual == nil && lived.status.state == .notSetUp(.apps))
    lived.use(to: try lived.date(9, 1))
    #expect(!lived.isShut)
  }
}
