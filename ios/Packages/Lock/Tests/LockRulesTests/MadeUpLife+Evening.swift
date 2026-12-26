import Foundation
import Promises
import StandIns

@testable import LockRules

/// An evening with plans: hours of their own for tonight, the usual times moved, and "Skip tonight", in
/// any order. Whatever that night's usual lock is by then, it doesn't come.
extension MadeUpLife {
  /// No night's lock may begin from here to there.
  struct Free {
    var from: Date
    var until: Date
    /// What the lock says it was instead of. Nil after a skip.
    var hours: Span?
    /// They asked for something else, and nobody knows whether it was carried out.
    var isUnsure = false
  }

  /// The lives that once found a fault stay as they were.
  static func makesPlans(_ number: Int) -> Bool {
    number % 5 == 1 && !LifeTests.kept.contains(number) && !LifeTests.keptPhones.contains(number)
  }

  mutating func maybeMakePlans() {
    guard makesPlans, free == nil, wrong == nil, Int.random(in: 0..<5, using: &plans) == 0,
      lived.phone.access == .allowed, lived.phone.canWrite, lived.phone.saved == .book,
      lived.book.night == nil, let next = lived.book.target(at: lived.now, in: lived.calendar),
      lived.book.tonight == nil, let usual = lived.book.usualSpan(next.night, in: lived.calendar)
    else { return }
    let moved = hours(moved: 10 * Int.random(in: -9...9, using: &plans))
    guard let day = moved.byWeekday[next.night.weekday(in: lived.calendar)],
      let later = next.night.span(lock: day.lock, unlock: day.unlock, in: lived.calendar)
    else { return }
    // Theirs begin at most 6 hours before the usual lock, and 8 before what it's moved to.
    let first = max(lived.now + 3600, usual.lock - 6 * 3600, later.lock - 8 * 3600)
    let room = Int(min(usual.lock, later.lock).timeIntervalSince(first) / 60)
    guard room > 40, usual.lock < lived.now + 43_200 else { return }
    let lock = first + 60 * Double(Int.random(in: 0..<(room - 30), using: &plans))
    let most = Int(min(usual.lock, later.lock).timeIntervalSince(lock) / 60)
    let chosen = Span(
      lock: lock, unlock: lock + 60 * Double(Int.random(in: 15..<most, using: &plans)))

    var asks: [LockCommand] = [.tonight(chosen), .setUsual(moved), .skipTonight]
    asks.shuffle(using: &plans)
    // Sometimes without the skip.
    if Bool.random(using: &plans) { asks.removeAll { $0 == .skipTonight } }
    for ask in asks {
      look(ask, .app)
      guard wrong == nil, case .look(_, _, let answer?, _, _, _, stopped: false) = story.last,
        answer.refusal == nil
      else { return }
      pass(60 * Double(Int.random(in: 1...30, using: &plans)))
      hear()
      guard wrong == nil else { return }
    }
    let isSkipped = asks.last { $0 != .setUsual(moved) } == .skipTonight
    free = Free(
      from: isSkipped ? lived.now : chosen.unlock, until: later.unlock,
      hours: isSkipped ? nil : chosen)
    tally.plans += 1
  }

  /// After every look. Anything else they ask for about a night, or that happens to the phone, is a
  /// story of its own.
  mutating func judgePlans(_ ask: LockCommand?) {
    guard let plan = free else { return }
    let isTheirs = ask.map { !$0.isWayOut && $0 != .keepLocked && $0 != .lockAgain } ?? false
    guard !isTheirs, lived.now < plan.until, lived.phone.access == .allowed, lived.phone.canWrite,
      lived.phone.saved == .book
    else {
      free = nil
      return
    }
    guard wrong == nil, !plan.isUnsure, lived.now >= plan.from else { return }
    let status = lived.status
    if let on = lived.book.night {
      wrong = "\(on.span) locked in a night with other plans"
    } else if let next = status.next, next.daytime == nil, next.starts < plan.until {
      wrong = "says that \(next.starts) locks, in a night with other plans"
    } else if status.state == .skipped, status.hoursOver != plan.hours {
      wrong = "says \(status.hoursOver as Any) and not \(plan.hours as Any)"
    }
  }
}
