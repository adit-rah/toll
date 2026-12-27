import Foundation
import Promises

/// The round one on the Lock Screen has room for a time and a sign, not a sentence. It only ever
/// speaks of the lock, so a time there can't be taken for anything else.
public enum CircleFace: Sendable, Equatable {
  /// The lock's time, and how much of the way there from the last unlock is behind, for the ring.
  case locksAt(String, done: Double)
  /// Locked, with the unlock time.
  case lockedUntil(String)
  case wontLock
  /// Nothing can be said: there's a sign and no time.
  case unknown

  static func of(_ status: LockStatus?, at now: Date, in calendar: Calendar) -> CircleFace {
    switch status?.outlook {
    case .locked(let span?) where now < span.unlock:
      return .lockedUntil(time(span.unlock, in: calendar))
    case .locks(let span?) where now < span.lock:
      // The night before is taken to have ended a day before this one will.
      let last = span.unlock.addingTimeInterval(-24 * 3600)
      let done = now.timeIntervalSince(last) / max(1, span.lock.timeIntervalSince(last))
      // In steps, so the ring doesn't call for a new drawing every few minutes.
      let step = Numbers.ringSteps
      return .locksAt(
        time(span.lock, in: calendar), done: (min(1, max(0, done)) * step).rounded() / step)
    case .wontLock: return .wontLock
    default: return .unknown
    }
  }

  /// "11:10": the circle has no room for am or pm, and the card's voice says them.
  private static func time(_ date: Date, in calendar: Calendar) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    let minute = parts.minute ?? 0
    return "\(((parts.hour ?? 0) + 11) % 12 + 1):\(minute < 10 ? "0" : "")\(minute)"
  }
}
