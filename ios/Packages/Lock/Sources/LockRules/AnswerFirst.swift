import Foundation
import Promises

/// Each timer is a call to another program, and whoever changed their times is waiting. So a change that
/// lasts, made while nothing is locked, is answered once it's written down and iPhone has the timer that
/// starts the next lock. The rest is for a look right after the answer.
///
/// If the program ends in between, the timers from before are all still there, and so is that one. Any of
/// their calls is a look, and every look compares the timers iPhone has with those the book asks for.
/// One that runs once is only leant on while a daily one is there too.
/// So nothing has to be noted: the next look, at the latest as the next lock starts, sets the rest before
/// it shuts anything.
extension LockRun {
  /// Nothing is locked, or open for a while, before the change or after it.
  func mayAnswerFirst(_ command: LockCommand?, _ before: LockBook, _ after: LockBook) -> Bool {
    func isQuiet(_ book: LockBook) -> Bool { !book.isAnythingOn && book.unlock == nil }
    guard answersFirst, let command, command.mayAnswerFirst else { return false }
    return isQuiet(before) && isQuiet(after) && !before.timers.isUnsure
  }

  /// Makes sure of the timer that starts the next lock. True when others are left for later, and nil when
  /// everything has to be done now.
  func startOnlyNext(
    for book: inout LockBook, _ there: Set<String>, at now: Date
  ) -> Bool? {
    var next = book
    let wanted = next.wantedTimers(at: now, in: calendar)
    next.adopt(wanted, there, at: now)
    if let start = next.nextStart(after: now, in: calendar) {
      guard let timer = wanted.first(where: { $0.starts(at: start, in: calendar) }) else {
        return nil
      }
      // It never calls again if the phone is off then, and with no daily one nothing else would.
      if case .once = timer.hours, !next.timers.running.contains(where: { $0.timer.isDaily }) {
        return nil
      }
      if !next.timers.running.contains(where: { $0.timer == timer }) {
        let count = there.union(next.timerNames).count
        // One that would be replaced is left as it is until everything is set.
        guard !next.timers.isRunning(timer.name), count < LockNumbers.timers, phone.start(timer)
        else { return nil }
        next.timers.running.append(.init(timer: timer, since: now))
      }
    }
    let missing = wanted.filter { timer in !next.timers.running.contains { $0.timer == timer } }
    let names = Set(wanted.map(\.name))
    // What was refused before still is, as far as anyone knows.
    next.timers.refused = book.timers.refused.filter { name in
      missing.contains { $0.name == name }
    }
    book = next
    return !missing.isEmpty || !there.union(next.timerNames).isSubset(of: names)
  }
}

extension LockCommand {
  /// It lasts, and it neither opens nor shuts anything by itself.
  fileprivate var mayAnswerFirst: Bool {
    switch self {
    case .deleteEverything: false
    case .pause, .resume: true
    default: lasts
    }
  }
}

extension LockBook {
  /// The first moment anything may lock.
  fileprivate func nextStart(after now: Date, in calendar: Calendar) -> Date? {
    let days = daytime.map { nextStart(of: $0, after: now, in: calendar) }
    return ([next(after: now, in: calendar)?.span.lock] + days).compactMap { $0 }.min()
  }

  /// Started by a look that couldn't be saved. Its name says all of it, and starting it again would
  /// wake the lock again, without end.
  mutating func adopt(_ wanted: [LockTimer], _ there: Set<String>, at now: Date) {
    for timer in wanted where there.contains(timer.name) && !timers.isRunning(timer.name) {
      timers.running.append(.init(timer: timer, since: now))
    }
  }
}

extension LockTimer {
  fileprivate var isDaily: Bool { if case .daily = hours { true } else { false } }
}
