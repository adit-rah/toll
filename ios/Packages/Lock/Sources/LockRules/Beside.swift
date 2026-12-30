import Foundation
import Promises

/// Several programs can look at the lock at the same time. None waits for another's calls to iPhone, so each
/// asks, before a call and after its last, whether what it goes by is still so.
extension LockBook {
  /// When this book says something else than it does now, unless somebody writes a new one.
  package func holds(from now: Date, in calendar: Calendar) -> Date? {
    ([
      night?.span.unlock, unlock?.opens, unlock?.locksAgain, pause?.until,
      nextStart(after: now, in: calendar),
    ] + daytimeOn.map(\.span.unlock))
    .compactMap { $0 }.filter { $0 > now }.min()
  }

  /// Whether the phone was left as the newest book has it.
  package func isCarriedOut(
    isShut: Bool, _ timers: [String], ways: [String], at now: Date, in calendar: Calendar
  ) -> Bool {
    if isShut == shut.isEmpty { return false }
    if let clock, let end = holds(from: clock.at, in: calendar), end <= now { return false }
    // iPhone sometimes says there are none, and that's no answer.
    if !timers.isEmpty, !Set(timerNames).isSubset(of: timers) { return false }
    return !hasUntaken(timers + ways, at: now)
  }
}

extension LockRun {
  /// Another program is still at the lock. If it's stopped in the middle of a call to iPhone, nobody puts
  /// that right, so somebody looks again soon. A whole look is some forty calls, so for one that began long ago
  /// it's three an hour.
  package func lookAfterOthers(since began: Date, at now: Date) {
    let isNew = now.timeIntervalSince(began) < LockNumbers.mindedOften
    lookAgainSoon(at: now, after: isNew ? LockNumbers.retry : LockNumbers.mindedOften)
  }

  /// Everything was deleted, and nobody is left who could still shut an app.
  package func stopLookingAgain() {
    let left = phone.runningTimers().filter(LockBook.isRetry)
    if !left.isEmpty { phone.stop(left.sorted()) }
  }
}
