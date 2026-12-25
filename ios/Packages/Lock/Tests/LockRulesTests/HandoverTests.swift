import Foundation
import Promises
import Testing

@testable import LockRules

/// One lock ends and another takes over while apps are open for 5 minutes. The 5 minutes belong to the
/// person who asked, not to the lock they opened.
struct HandoverTests {
  enum Handover: CaseIterable { case nightToDay, dayToNight, dayToDay, lockNow }

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay) -> DaytimeLock {
    DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: from, to: to)
  }
  func usual(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> LockCommand {
    .setUsual(UsualHours(every: .init(lock: lock, unlock: unlock)))
  }

  /// At 9:53 am, with a lock on until 10. The next begins `gap` minutes after that, or before it.
  func start(_ handover: Handover, gap: Int) throws -> Lived {
    let (end, next) = (TimeOfDay(10), TimeOfDay(10).adding(gap))
    let lived = Lived()
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    switch handover {
    case .nightToDay, .lockNow: lived.send(usual(.init(23, 10), end))
    case .dayToNight: lived.send(usual(next, .init(18)))
    case .dayToDay: lived.send(usual(.init(23, 10), .init(5)))
    }
    lived.use(to: try lived.date(7, 19))
    if handover == .dayToNight || handover == .dayToDay {
      lived.send(.saveDaytime(daytime(.init(8), end)))
    }
    if handover == .nightToDay || handover == .dayToDay {
      lived.send(.saveDaytime(daytime(next, next.adding(42))))
    }
    lived.use(to: try lived.date(8, 9, 53))
    #expect(lived.isShut)
    return lived
  }

  /// In use, with every timer heard on time.
  func go(_ lived: Lived, to date: Date) {
    while lived.now < date {
      let minute = (lived.now.timeIntervalSince1970 / 60).rounded(.down) * 60 + 60
      lived.now = min(date, Date(timeIntervalSince1970: minute))
      lived.hear()
    }
  }

  /// "It's urgent" at every second of the 6 minutes before the first lock ends, and "I need 5 minutes" at
  /// some of them. With its wait, the one 60 seconds before opens as the first lock ends.
  @Test(arguments: Handover.allCases, [-2, 0, 2])
  func theWholeFiveMinutes(handover: Handover, gap: Int) throws {
    let before = try start(handover, gap: gap)
    let end = try before.date(8, 10)
    for kind in [UnlockKind.urgent, .fiveMinutes] {
      for second in 0..<360 where kind == .urgent || second % 7 == 0 || 295...305 ~= second {
        let lived = Lived(copying: before)
        go(lived, to: end - 360 + Double(second))
        #expect(lived.send(.unlock(kind))?.refusal == nil)
        if kind == .fiveMinutes {
          go(lived, to: lived.now + 60)
          // Nothing was locked any more when the wait was over.
          if !lived.isShut, !lived.book.isAnythingOn { continue }
        }
        if let wrong = follow(lived, handover, end, end + Double(gap) * 60) {
          Issue.record("\(kind) \(360 - second) seconds before the end: \(wrong)")
          return
        }
      }
    }
  }

  /// Nil when it's all as it should be.
  private func follow(_ lived: Lived, _ handover: Handover, _ end: Date, _ next: Date) -> String? {
    let relock = lived.now + 300
    var willLock = relock < end || handover != .lockNow && next <= relock
    while lived.now < relock {
      if lived.isShut { return "shut after \(300 - relock.timeIntervalSince(lived.now)) seconds" }
      if let wrong = lived.broken() { return wrong }
      if willLock {
        guard case .unlocked(_, relock) = lived.status.state else {
          return "at \(lived.now) it says \(lived.status.state), and it's \(relock)"
        }
      }
      if handover == .lockNow, !willLock, lived.now >= end {
        lived.send(usual(.init(12), .init(18)))
        if lived.send(.lockNow(from: .widget), .tap)?.refusal != nil { return "couldn't lock now" }
        willLock = true
      } else {
        go(lived, to: min(relock, lived.now + 60))
      }
    }
    if lived.isShut != willLock { return "after the 5 minutes it's shut: \(lived.isShut)" }
    return lived.broken()
  }

  /// "Lock again" ends them, and so does nothing else someone taps.
  @Test func onlyLockAgainEndsThem() throws {
    for command in [LockCommand.imUp, .undo(from: .app), .keepLocked, .lockAgain] {
      let lived = try start(.nightToDay, gap: -5)
      go(lived, to: try lived.date(8, 9, 57))
      lived.send(.unlock(.urgent))
      lived.now += 5
      lived.send(command)
      #expect(lived.isShut == (command == .lockAgain), "\(command)")
      go(lived, to: try lived.date(8, 10, 1))
      #expect(lived.isShut == (command == .lockAgain), "\(command)")
      go(lived, to: try lived.date(8, 10, 2))
      #expect(lived.isShut && lived.broken() == nil, "\(command)")
    }
  }
}
