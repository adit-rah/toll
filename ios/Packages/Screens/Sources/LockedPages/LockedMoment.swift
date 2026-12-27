import Foundation
import Promises

/// What someone who came to unlock their apps finds, whichever page they're on. A page can be left open
/// while the lock changes under it, so every page here asks this first.
enum LockedMoment: Equatable {
  case locked
  /// "I need 5 minutes" is waiting to open, in this many seconds.
  case waiting(seconds: Int)
  /// Open for this many minutes more. They then lock, unless the morning comes first.
  case unlockedFor(minutes: Int, thenLocks: Bool)
  /// Open, and nobody can say when they'll lock.
  case unlocked(locksByItself: Bool)
  /// Locked by mistake: the unlock time has passed.
  case overdue

  init(_ now: Snapshot) {
    let lock = now.lock
    func left(_ until: Date, _ unit: TimeInterval) -> Int {
      max(1, Int((until.timeIntervalSince(now.now) / unit).rounded(.up)))
    }
    switch lock.state {
    // `due` is a lock nobody has recorded yet: it may be on, so it can be opened.
    case .locked, .due: self = .locked
    case .waiting(let opens): self = .waiting(seconds: left(opens, 1))
    case .unlocked(_, let locks) where !lock.hasNoTimerToLock:
      let morning = lock.span.map { $0.unlock <= locks } ?? false
      self = .unlockedFor(minutes: left(locks, 60), thenLocks: !morning)
    case .overdue: self = .overdue
    case .notSetUp, .broken, .open, .skipped, .paused, .away, .unlocked:
      self = .unlocked(locksByItself: !lock.hasNoTimerToLock)
    }
  }
}

extension Snapshot {
  /// False after the lock's file was lost: it can open apps and not lock them again, so only what
  /// opens them for good is offered.
  var knowsWhatToLock: Bool { lock.apps > 0 }

  /// "I'm up" works in the last hour before the unlock time, and always when the lock has lost its
  /// times.
  var mayGetUp: Bool {
    guard case .locked(let locked) = lock.state else { return false }
    return locked.morning || !knowsWhatToLock
  }

  /// False once the lock time has passed with no lock recorded: apps may be open, so no page says
  /// they're locked.
  var isKnownLocked: Bool { lock.state != .due }

  var hasNoUnlocksLeft: Bool { lock.unlocksLeft == 0 }

  /// Only a daytime lock is on, which offers no help with sleep. When it can't tell, it's the night.
  var isOnlyDaytime: Bool {
    guard let last = lock.daytime.map(\.until).max() else { return false }
    if let span = lock.span, span.unlock > last { return false }
    return ![night, night.adding(-1, in: calendar)].contains { night in
      usual?.byWeekday[night.weekday(in: calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }?.contains(now) ?? false
    }
  }
}
