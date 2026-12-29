import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// What once didn't hold around "It's urgent", a refused timer and a locked app's menu.
struct RefusedTimersFaultTests {
  private func locked(lock: TimeOfDay = .init(23, 10), unlock: TimeOfDay = .init(7)) throws -> Lived
  {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: lock, unlock: unlock))))
    lived.use(to: try lived.date(8, 2, 30) + 17)
    #expect(lived.isShut)
    return lived
  }

  /// iPhone has no room, and doesn't take the usual shape either. After room is made only the usual one
  /// is asked for again, so one it would take is never asked for and apps stay open.
  @Test(arguments: [false, true]) func theOtherShapesAreAskedForOnceThereIsRoom(bare: Bool) throws {
    let lived = try locked()
    let phone = try #require(lived.phone as? MadeUpIPhone)
    let tap = lived.now
    phone.refuses = { [unowned phone] timer in
      guard timer.name.hasPrefix("relock.") || timer.name.hasPrefix("wayout.") else { return false }
      if phone.timers[LockBook.middayName] != nil { return true }
      // The usual one starts at the moment. The way out's is the longest there is, the night's isn't.
      guard case .once(let span) = timer.hours, span.lock >= tap else { return false }
      return timer.name.hasPrefix("wayout.") || span.seconds < 14 * 3600
    }
    if bare {
      let opened = BareWayOut(phone) { _ in }.open(at: tap, in: lived.calendar)
      #expect(opened.locksAgain != nil)
    } else {
      lived.send(.unlock(.urgent), .tap)
      #expect(!lived.status.hasNoTimerToLock)
    }
  }

  /// The file can't be read at the tap. Apps open, but nothing remembers it, so the first look that can
  /// read the file shuts them again, seconds later.
  @Test func urgentLastsWhenTheFileCouldNotBeRead() throws {
    let lived = try locked()
    lived.phone.saved = .unreadable
    lived.send(.unlock(.urgent), .tap)
    #expect(!lived.isShut)
    lived.phone.saved = .book
    lived.now += 5
    lived.ask(nil, .app)
    #expect(!lived.isShut, "shut again 5 seconds after It's urgent")
  }

  /// With none left the second line of the menu is "I can't sleep". The week starts again at noon while
  /// the locked app's page is up.
  @Test func iCantSleepSpendsNothing() throws {
    let lived = try locked(lock: .init(2), unlock: .init(14))
    lived.send(.setRules(NightRules(unlocksAWeek: 0)))
    // Set while nothing's locked, so it holds from the next night.
    lived.use(to: try lived.date(8, 15))
    lived.send(.setRules(NightRules(unlocksAWeek: 1)))
    lived.use(to: try lived.date(13, 3))
    #expect(lived.send(.unlock(.fiveMinutes), .tap)?.refusal == nil)
    lived.use(to: try lived.date(14, 11, 59))
    // What the page was drawn from.
    #expect(lived.isShut && lived.status.unlocksLeft == 0)
    lived.use(to: try lived.date(14, 12) + 20)
    let left = lived.status.unlocksLeft
    let answer = LockedMenuLine.second.command.map { lived.send($0, .tap) } ?? lived.ask(nil, .tap)
    #expect(left == 1 && lived.status.unlocksLeft == 1)
    lived.use(to: lived.now + 90)
    #expect(lived.isShut, "tapped I can't sleep and apps opened: \(String(describing: answer))")
  }
}
