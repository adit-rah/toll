import Foundation
import Promises

/// The 5 minutes someone asked for are theirs. They outlast the lock that was opened, and whatever starts
/// meanwhile stays open until they're over. Only "Lock again" ends them sooner.
extension LockBook {
  /// The end of what will be locked when they're over: a lock that's on, or one that begins by then.
  /// Nil when nothing will be, and apps simply stay open.
  func endAfterUnlock(in calendar: Calendar) -> Date? {
    guard let at = unlock?.locksAgain else { return nil }
    var ends = daytimeOn.map(\.span.unlock)
    for lock in daytime
    where !isOn(lock.id) && canLock(lock.id) && !isAway(from: lock.place, at: at) {
      if let span = due(lock, at: at, in: calendar) { ends.append(span.unlock) }
    }
    if let on = night, on.span.unlock > at {
      ends.append(on.span.unlock)
    } else if canLock {
      var after = self
      after.night = nil
      if let on = night { after.ended = Ended(night: on.night, at: on.span.unlock) }
      let byHand = tonight?.why == .byHand
      if let next = after.due(at: at, in: calendar), byHand || !isAwayTonight(at: at) {
        ends.append(next.span.unlock)
      }
    }
    return ends.filter { $0 > at }.max()
  }
}
