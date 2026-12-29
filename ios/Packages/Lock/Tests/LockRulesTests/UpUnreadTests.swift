import Foundation
import Promises
import Testing

@testable import LockRules

/// "I'm up" while the lock's file can't be read or written. The file goes on saying that apps are locked,
/// and the next look that can read it must not lock them again.
struct UpUnreadTests {
  enum Trouble: CaseIterable { case unreadable, full }

  private func gotUp(_ trouble: Trouble, takesNoTimer: Bool) throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 6, 20))
    #expect(lived.isShut)
    if trouble == .full { lived.phone.canWrite = false } else { lived.phone.saved = .unreadable }
    if takesNoTimer { lived.phone.refuses = { _ in true } }
    #expect(lived.send(.imUp)?.refusal == nil)
    #expect(!lived.isShut)
    lived.phone.refuses = { _ in false }
    lived.now += 30
    (lived.phone.canWrite, lived.phone.saved) = (true, .book)
    return lived
  }

  @Test(arguments: Trouble.allCases, [LockWake.app, .tap, .place])
  func appsStayOpen(trouble: Trouble, wake: LockWake) throws {
    let lived = try gotUp(trouble, takesNoTimer: false)
    lived.ask(nil, wake)
    #expect(!lived.isShut && !lived.status.isLocked)
    #expect(lived.book.nights.last?.end == .imUp || lived.book.note?.end == .imUp)
    #expect(!lived.phone.timers.keys.contains { $0.hasPrefix("wayout.") })
    #expect(lived.book.note?.urgent ?? 0 == 0)
    while lived.now < (try lived.date(8, 9)) {
      lived.use(to: lived.now + 300)
      #expect(!lived.isShut, "\(lived.now)")
    }
    // The next night is a night like any other.
    lived.use(to: try lived.date(8, 23, 11))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Nobody opens the app: the mark's own call is the look that reads the file.
  @Test(arguments: Trouble.allCases) func itsOwnTimerDoesntLockEither(trouble: Trouble) throws {
    let lived = try gotUp(trouble, takesNoTimer: false)
    while lived.now < (try lived.date(8, 8)) {
      lived.use(to: lived.now + 60)
      #expect(!lived.isShut, "\(lived.now)")
    }
  }

  @Test func withNoTimerEither() throws {
    let lived = try gotUp(.unreadable, takesNoTimer: true)
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 23, 11))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// "I'm up" is refused this early when the file can be read, so it ends no night then either. They were let
  /// out, and that's for five minutes and counted, as after "It's urgent".
  @Test func inTheMiddleOfTheNightItEndsNothing() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 2))
    lived.phone.saved = .unreadable
    lived.send(.imUp)
    lived.phone.saved = .book
    lived.now += 30
    lived.ask(nil)
    #expect(!lived.isShut && lived.book.note?.urgent == 1)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// One that couldn't be stopped says nothing about another night.
  @Test func anOldMarkEndsNoOtherNight() throws {
    let lived = try gotUp(.unreadable, takesNoTimer: false)
    let mark = try #require(lived.phone.timers.first { $0.key.hasPrefix("wayout.") })
    lived.ask(nil)
    lived.use(to: try lived.date(9, 6, 30))
    lived.phone.timers[mark.key] = mark.value
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
  }
}
