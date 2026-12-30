import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The app ends after any one of the calls of its own way out, and nobody opens it again. Only iPhone's timers
/// wake the lock from there.
struct OutEndedTests {
  enum Takes: CaseIterable, Sendable { case all, onlyTheLook, none }

  /// 1 am, locked from 11:10 pm to 7 am.
  private func locked() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(7, 23, 40))
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut)
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  /// How long apps are open at most, whichever call was the last.
  private func longest(_ way: LockCommand, _ takes: Takes) throws -> TimeInterval {
    let (before, _) = try locked()
    var longest: TimeInterval = 0
    for left in 0..<60 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      if takes != .all {
        phone.refuses = { $0.name.hasPrefix("wayout.") || takes == .none }
      }
      let tap = lived.now
      phone.steps = left
      // Nobody else is at it meanwhile.
      nonisolated(unsafe) let disk = phone
      _ = BareWayOut(phone, disk: { disk }).open(at: tap, in: lived.calendar, way)
      let isOver = phone.isAlive()
      phone.steps = nil
      phone.refuses = { _ in false }
      var open: TimeInterval = 0
      // Until just before the unlock time.
      while lived.now < tap + 21_000 {
        if !lived.isShut { open = lived.now.timeIntervalSince(tap) + 60 }
        lived.now += 60
        lived.hear()
        if lived.isShut, open > 0 { break }
      }
      longest = max(longest, open)
      if isOver { return longest }
    }
    Issue.record("it never ends")
    return longest
  }

  /// iPhone has the timer before the first app opens, so whatever ends the app, they lock on time.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func lockedAgainOnTime(_ way: LockCommand) throws {
    let lasts: TimeInterval = way == .unlockForHelp ? 3600 : 300
    let open = try longest(way, .all)
    #expect(open <= lasts + 60)
  }
  /// It refuses that one, and still takes the one for a look a minute later. That look reads the mark and sets
  /// a timer itself.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func refusedButLookedAt(_ way: LockCommand) throws {
    let lasts: TimeInterval = way == .unlockForHelp ? 3600 : 300
    let open = try longest(way, .onlyTheLook)
    #expect(open <= lasts + 60)
  }
  /// It takes none at all, or never got to hear of one, and the app is gone. They're open all the same,
  /// because nobody is kept in by that, and no timer of the night's own comes before the unlock time.
  @Test func withNoTimerUntilTheUnlockTime() throws {
    let open = try longest(.unlock(.urgent), .none)
    #expect(open == 21_000)
  }
}
