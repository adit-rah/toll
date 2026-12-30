import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Locked by the earlier version, from 10:30 pm to 7 am, and at 11:30 pm the update comes. Nobody stays locked, their
/// times stay, and the next evening locks.
struct UpdatedWhileLockedTests {
  static let hours = UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7)))
  /// The oldest kept every shield in one store, the later ones one for each block.
  static let stores = [["sleep"], ["block.0", "block.1"], ["blocks"]]

  static func locked(_ stores: [String]) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    try lived.go(7, 22, 30)
    phone.saved = .earlier
    for name in stores { phone.shields[name] = AppChoice(data: Data([1]), count: 4) }
    func add(_ name: String, _ from: TimeOfDay, _ to: TimeOfDay) {
      let timer = LockTimer(name: name, hours: .daily(from: from, to: to))
      #expect(phone.start(name, TimerHours(timer, in: lived.calendar)))
    }
    add("w.2230-0700", .init(22, 30), .init(7))
    add("s.0701-0801", .init(7, 1), .init(8, 1))
    add("t.1201-1216", .init(12, 1), .init(12, 16))
    _ = phone.calls(at: lived.now)
    try lived.go(7, 23, 30)
    #expect(lived.isShut)
    return (lived, phone)
  }

  /// The app is opened at once, and is ended at any call. Or it's opened only in the morning.
  @Test(arguments: stores) func theyKeepTheirTimesAndLockTheNextEvening(_ stores: [String]) throws {
    let start = { (now: Date, end: Date) in
      LockStart(
        usual: Self.hours, apps: AppChoice(data: Data([1]), count: 4), isPaused: now < end,
        pausedUntil: now < end ? end : nil)
    }
    var tried = 0
    for steps in 0..<120 {
      let (lived, phone) = try Self.locked(stores)
      let end = try lived.date(8, 7)
      phone.steps = steps
      lived.run.begin(with: start(lived.now, end), id: UUID(), at: lived.now)
      let isDone = phone.isAlive()
      phone.steps = nil
      tried += 1
      // With nobody at the app only iPhone's calls come.
      lived.use(to: try lived.date(8, 8, 5))
      #expect(!lived.isShut, "\(steps): locked in the morning, \(phone.shields.keys.sorted())")
      lived.run.begin(with: start(lived.now, end), id: UUID(), at: lived.now)
      #expect(lived.book.usual == Self.hours && !lived.isShut, "\(steps)")
      lived.use(to: try lived.date(8, 22, 31))
      #expect(lived.isShut && lived.broken() == nil, "\(steps): not locked the next evening")
      #expect(!phone.oldShut && !phone.timers.keys.contains(where: OldNames.isTimer), "\(steps)")
      lived.use(to: try lived.date(9, 7))
      #expect(!lived.isShut, "\(steps): past the unlock time")
      if isDone { break }
    }
    #expect(tried > 10)
  }

  /// The app isn't opened at all. The first call of the earlier timers, or the button on a locked app, opens them.
  @Test(arguments: stores, [true, false]) func withoutTheAppTheyreOutToo(
    _ stores: [String], taps: Bool
  ) throws {
    let (lived, phone) = try Self.locked(stores)
    if taps { lived.ask(nil, .tap) } else { lived.use(to: try lived.date(8, 7, 1)) }
    #expect(!lived.isShut, "\(phone.shields.keys)")
    lived.use(to: try lived.date(9, 1))
    #expect(!lived.isShut)
    #expect(phone.read().isFirst, "the app would bring nothing over")
  }
}
