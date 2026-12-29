import Foundation
import Promises

/// The timer that locks apps again, in every shape iPhone might take. Apps open once one is accepted, so
/// when the usual one is refused the others are asked for, each made another way: iPhone never says what
/// it didn't like.
extension LockBook {
  /// The usual one first. Each wakes the lock at `again` or within a minute after, and still does when
  /// the phone lies unused past it. That's why none is just short.
  static func lockAgainTimers(
    _ kind: String, at again: Date, until last: Date, in calendar: Calendar
  ) -> [LockTimer] {
    let book = LockBook()
    let shortest = LockNumbers.shortest
    let end = max(last, again + shortest)
    let usual = book.once(kind, Span(lock: again, unlock: end), in: calendar)
    let others = [
      // Longer.
      book.once(kind, Span(lock: again, unlock: again + LockNumbers.longest), in: calendar),
      // Its end is what locks. It has begun already, so nothing about it is still to come but that.
      book.once(kind, Span(lock: again - shortest, unlock: again), in: calendar),
      hoursOnly(kind, from: again, to: end, in: calendar),
    ].compactMap { $0 }
    return others.reduce(into: [usual]) { all, one in
      guard one.wakes(for: again, in: calendar), !all.contains(where: { $0.name == one.name })
      else { return }
      all.append(one)
    }
  }

  /// No date in it, only the time of day, as the night's own timer has. From the next whole minute.
  private static func hoursOnly(
    _ kind: String, from start: Date, to end: Date, in calendar: Calendar
  ) -> LockTimer? {
    let from = start.nextMinute
    let isLongEnough = end.nextMinute.timeIntervalSince(from) >= LockNumbers.shortest
    let to = isLongEnough ? end.nextMinute : from + LockNumbers.longest
    guard let first = TimeOfDay(from, in: calendar), let last = TimeOfDay(to, in: calendar)
    else { return nil }
    return LockTimer(
      name: "\(kind).\(first.digits)-\(last.digits)", hours: .daily(from: first, to: last))
  }

  /// The one that's running, or the usual one to ask for.
  func relock(in calendar: Calendar) -> [LockTimer] {
    let all = relocks(in: calendar)
    return (all.first { timers.isRunning($0.name) } ?? all.first).map { [$0] } ?? []
  }

  /// From when apps lock again to when they'd unlock anyway, so the first use of the phone after it,
  /// a restart included, locks them.
  func relocks(in calendar: Calendar) -> [LockTimer] {
    guard let unlock, let last = endAfterUnlock(in: calendar) else { return [] }
    return Self.lockAgainTimers(
      "\(Self.relockName)\(unlock.name)", at: unlock.locksAgain, until: last, in: calendar)
  }

  static let relockName = "relock."

  /// Left running when iPhone took none for this unlock: one that locks sooner, from the way out or from
  /// the unlock before. Its call can't lock yet, but it's a look, and every look asks for a timer again.
  func isWorthKeeping(_ timer: String) -> Bool {
    guard let open = unlock, open.hasNoTimer else { return false }
    if let end = Self.endOfWayOut(timer) { return end <= open.locksAgain }
    return timer.hasPrefix(Self.relockName)
  }
}

extension LockRun {
  /// iPhone refused the usual timer for locking again. The first of the others that it takes.
  func anotherShape(
    of timer: LockTimer, for book: inout LockBook, _ refused: inout Set<String>
  ) -> LockTimer? {
    let all = book.relocks(in: calendar)
    guard timer == all.first else { return nil }
    for other in all.dropFirst() where !refused.contains(other.name) {
      if phone.start(other) {
        // Nothing is missing, so nothing may say that iPhone refused it.
        refused.subtract(all.map(\.name))
        return other
      }
      refused.insert(other.name)
    }
    // After a call for help nothing may say so, and when the midday look was last set would.
    guard book.unlock?.isForHelp != true else { return nil }
    // It may only have been the number of them. No lock leans on this one. This look asks for it again
    // when that didn't help, and the next one when it did.
    phone.stop([LockBook.middayName])
    book.timers.running.removeAll { $0.timer.name == LockBook.middayName }
    guard phone.start(timer) else { return nil }
    refused.subtract(all.map(\.name))
    refused.insert(LockBook.middayName)
    return timer
  }
}

extension LockTimer {
  /// Whether it wakes the lock for this moment, a minute late at most.
  func wakes(for date: Date, in calendar: Calendar) -> Bool {
    let isDaily = if case .daily = hours { true } else { false }
    return starts(at: isDaily ? date.nextMinute : date, in: calendar) || frees(date, in: calendar)
  }
}

extension Date {
  /// Itself when it's on a whole minute.
  fileprivate var nextMinute: Date {
    Date(timeIntervalSince1970: (timeIntervalSince1970 / 60).rounded(.up) * 60)
  }
}
