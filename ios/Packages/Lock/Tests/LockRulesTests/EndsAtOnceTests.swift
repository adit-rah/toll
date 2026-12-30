import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Two programs are at the lock at once, and iPhone ends one of them at any of its calls. Only iPhone's timers
/// wake the lock after that. Whatever the one that's gone left behind is put right by the next look, at most
/// 20 minutes later: iPhone takes no timer that's much shorter.
struct EndsAtOnceTests {
  typealias Two = TwoAtOnceBreakerTests

  /// The phone as it was when the first one ended, with the other's work all done.
  private static func left(
    _ base: Lived, _ first: AtTheLock, _ calls: Int, _ second: AtTheLock, _ more: Int, _ last: Int
  ) -> (Lived, isMidway: Bool, isMidwayToo: Bool)? {
    let lived = Lived(copying: base)
    guard let phone = lived.phone as? MadeUpIPhone else { return nil }
    let (calendar, now) = (lived.calendar, lived.now)
    phone.now = now
    func start(_ at: AtTheLock) -> Lane {
      let lane = Lane()
      let via = Via(phone, lane)
      lane.run {
        var known = PhoneLock.Known()
        (known.access, known.phone) = (.allowed, "this phone")
        _ = LookTurn.take(at.command, at.wake, alone: via.alone) {
          PhoneLock(via, via, in: calendar, known, clock: { now })
        } now: { _ in
          now
        } _: { lock, now, wake, command in
          LockRun(lock, in: calendar, opensStrays: false).wake(wake, command, id: UUID(), at: now)
        }
      }
      return lane
    }
    let one = start(first)
    one.goOn(calls)
    let isMidway = !one.isOver
    let two = start(second)
    two.goOn(more)
    let isMidwayToo = !two.isOver
    one.goOn(last)
    two.goOn()
    let copy = Lived(copying: lived)
    // So that no thread is left.
    one.goOn()
    return (copy, isMidway, isMidwayToo)
  }

  /// As `LockHere` has it, for each call that iPhone makes. How long it took until all was right for good.
  private static func lastWrong(_ lived: Lived) throws -> (TimeInterval, String) {
    guard let phone = lived.phone as? MadeUpIPhone else { return (0, "") }
    let byItself = { (body: () -> Void) in body() }
    let start = lived.now
    var last: (TimeInterval, String) = (0, "")
    let end = max(try lived.date(8, 7, 1), start + 1500) + 60
    while lived.now < end {
      // On the minute, and by tens of minutes when it's long.
      let grid: TimeInterval = lived.now < start + 1500 ? 60 : 600
      let step = grid - lived.now.timeIntervalSince1970.truncatingRemainder(dividingBy: grid)
      lived.now += step
      phone.now = lived.now
      phone.ticks?.seconds += step
      for wake in phone.calls(at: lived.now) {
        _ = LookTurn.take(nil, wake, alone: byItself) {
          var known = PhoneLock.Known()
          (known.access, known.phone, known.ticks) = (.allowed, "this phone", phone.ticks)
          return PhoneLock(phone, phone, in: lived.calendar, known, clock: { phone.now })
        } now: { _ in
          phone.now
        } _: { lock, now, wake, command in
          LockRun(lock, in: lived.calendar).wake(wake, command, id: UUID(), at: now)
        }
      }
      if let wrong = lived.broken() { last = (lived.now.timeIntervalSince(start), wrong) }
    }
    return last
  }

  private func judge(_ pair: Two.Pair) throws {
    let every = Two.every * 8
    let base = try Two.lived(pair.moment)
    var wrong: [String: (count: Int, first: String)] = [:]
    var known: [String: (TimeInterval, String)] = [:]
    var tried = 0
    for (first, second) in [(pair.one, pair.other), (pair.other, pair.one)] {
      outer: for calls in 0..<80 {
        for more in stride(from: calls % every, to: 80, by: every) {
          var isOver = false
          for last in 0...3 {
            guard
              let (lived, isMidway, isMidwayToo) = Self.left(base, first, calls, second, more, last)
            else { return }
            if !isMidway { break outer }
            isOver = !isMidwayToo
            tried += 1
            let state = Two.left(lived)
            let (after, what) = try known[state] ?? Self.lastWrong(lived)
            known[state] = (after, what)
            guard after > 1200 else { continue }
            let name = "\(what.prefix { !$0.isNumber })"
            wrong[name] = (
              (wrong[name]?.count ?? 0) + 1,
              wrong[name]?.first
                ?? "\(first) ends after \(calls) and \(last), the other between at \(more): \(Int(after)) s"
            )
          }
          if isOver { break }
        }
      }
    }
    #expect(wrong.isEmpty, "\(pair), of \(tried) ways: \(wrong)")
  }

  @Test(arguments: Two.looks) func twoLooks(pair: Two.Pair) throws { try judge(pair) }
  @Test(arguments: Two.asks) func aLookAndACommand(pair: Two.Pair) throws { try judge(pair) }
}
