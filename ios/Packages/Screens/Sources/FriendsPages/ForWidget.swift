import Foundation
import Promises

/// What the Home Screen widget asks Friends, by the rule the pages go by.
extension FriendPages {
  /// From when until when a friend's "Go to bed" may come with a button that locks tonight. Nil when
  /// it may not. It's a time and nothing about why.
  public static func friendMayLock(_ now: Snapshot) -> DateInterval? {
    guard now.takesEarlierLocks, now.lock.apps > 0, let span = now.lock.span, span.lock > now.now
    else { return nil }
    switch now.lock.state {
    case .open, .away: break
    default: return nil
    }
    let from = max(
      span.lock.addingTimeInterval(-Numbers.earliestLockSeconds),
      span.unlock.addingTimeInterval(-Numbers.longestLockSeconds))
    let to = span.lock.addingTimeInterval(-1)
    return from <= to ? DateInterval(start: from, end: to) : nil
  }
}
