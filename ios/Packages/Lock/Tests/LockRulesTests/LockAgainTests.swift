import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// iPhone refuses the timer that locks apps again. It's asked for every other shape of it before
/// anything opens, and only "It's urgent" opens without one.
struct LockAgainTests {
  /// What it refuses: every shape before this one, by how each is made.
  enum Takes: CaseIterable {
    case longer, itsEnd, hoursOnly

    func refuses(_ timer: LockTimer, by now: Date) -> Bool {
      guard timer.name.hasPrefix("relock.") || timer.name.hasPrefix("wayout.") else { return false }
      switch (self, timer.hours) {
      case (.longer, .once(let span)): return span.seconds < 14 * 3600
      case (.itsEnd, .once(let span)): return span.lock > now
      case (.longer, .daily), (.itsEnd, .daily): return true
      case (.hoursOnly, .once): return true
      case (.hoursOnly, .daily): return false
      }
    }
  }

  private func locked(onIPhone: Bool = false) throws -> Lived {
    let lived = Lived(onIPhone: onIPhone)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1) + 17)
    #expect(lived.isShut)
    return lived
  }

  @Test(arguments: Takes.allCases, [UnlockKind.urgent, .fiveMinutes])
  func aShapeItTakesLocksAgain(takes: Takes, kind: UnlockKind) throws {
    let lived = try locked()
    let tap = lived.now
    lived.phone.refuses = { takes.refuses($0, by: tap) }
    #expect(lived.send(.unlock(kind), .tap)?.refusal == nil)
    let opens = kind == .urgent ? tap : tap + 60
    lived.use(to: opens + 60)
    #expect(!lived.isShut && !lived.status.hasNoTimerToLock && lived.broken() == nil)
    #expect(lived.book.timers.refused.isEmpty)
    // Looks go by, and it stays the one that runs.
    let before = Set(lived.phone.timers.keys)
    for wake in [LockWake.app, .tap, .place] { lived.ask(nil, wake) }
    #expect(Set(lived.phone.timers.keys) == before && lived.broken() == nil)
    lived.use(to: opens + 299)
    #expect(!lived.isShut)
    lived.use(to: opens + 360)
    #expect(lived.isShut && lived.broken() == nil)
    #expect(!lived.phone.timers.keys.contains { $0.hasPrefix("relock.") })
    lived.use(to: try lived.date(8, 7, 1))
    #expect(!lived.isShut)
  }

  /// The phone is put down before the 5 minutes are over, and picked up hours after.
  @Test(arguments: Takes.allCases) func thePhoneLiesUnusedAfter(takes: Takes) throws {
    let lived = try locked()
    let tap = lived.now
    lived.phone.refuses = { takes.refuses($0, by: tap) }
    lived.send(.unlock(.urgent), .tap)
    // The phone is in someone's hand, so what has begun already is heard at once.
    lived.use(to: tap + 5)
    #expect(!lived.isShut)
    try lived.pickUp(8, 5)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// It takes as many as it has room for, and this one is worth more than the midday look.
  @Test func whenThereIsNoRoomTheMiddayLookGoes() throws {
    let lived = try locked()
    lived.phone.refuses = { [unowned phone = lived.phone] in
      $0.name.hasPrefix("relock.") && phone.timers[LockBook.middayName] != nil
    }
    #expect(lived.send(.unlock(.fiveMinutes), .tap)?.refusal == nil)
    lived.phone.refuses = { _ in false }
    lived.use(to: lived.now + 120)
    #expect(!lived.isShut && !lived.status.hasNoTimerToLock && lived.broken() == nil)
    #expect(lived.phone.timers.keys.contains(LockBook.middayName))
    lived.use(to: lived.now + 240)
    #expect(lived.isShut)
  }

  /// With 2 minutes left it's urgent again, and now iPhone takes nothing. The timer of the one before
  /// stays, and its call is what gets this one a timer.
  @Test func theOneBeforeIsLeftRunning() throws {
    let lived = try locked()
    lived.send(.unlock(.urgent), .tap)
    lived.use(to: lived.now + 180)
    lived.phone.refuses = { _ in true }
    lived.send(.unlock(.urgent), .tap)
    let again = lived.now + 300
    #expect(!lived.isShut && lived.status.hasNoTimerToLock && lived.broken() == nil)
    lived.phone.refuses = { _ in false }
    lived.use(to: again - 60)
    #expect(!lived.isShut && !lived.status.hasNoTimerToLock)
    lived.use(to: again + 1)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Truly none. The widget goes on saying that they're open, also after the 5 minutes, until the lock is
  /// looked at. Then they lock, whatever it was that looked.
  @Test(arguments: [LockWake.app, .tap, .place, .timer("midday", isStart: true)])
  func withNoneAtAllTheyStayOpenAndItSaysSo(wake: LockWake) throws {
    let lived = try locked(onIPhone: true)
    lived.phone.refuses = { _ in true }
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
    lived.now += 1800
    let answer = try #require(lived.phone.answer)
    #expect(!lived.isShut && answer.isGood(lived) && answer.status.hasNoTimerToLock)
    #expect(lived.wrongAnswer(answer) == nil)
    #expect(lived.status.outlook == .unlocked(locksAgain: nil, lived.status.span))
    lived.ask(nil, wake)
    #expect(lived.isShut && lived.broken() == nil && lived.status.isLocked)
  }

  @Test(arguments: Takes.allCases) func theBareWayOutAsksForThemToo(takes: Takes) throws {
    let lived = try locked(onIPhone: true)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    let tap = lived.now
    phone.refuses = { takes.refuses($0, by: tap) }
    let opened = BareWayOut(phone, wait: { _ in Issue.record("it waited") })
      .open(at: tap, in: lived.calendar)
    #expect(opened.locksAgain == tap + 300 && !lived.isShut)
    phone.refuses = { _ in false }
    lived.use(to: tap + 299)
    #expect(!lived.isShut)
    lived.use(to: tap + 360)
    #expect(lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 1)
  }
}
