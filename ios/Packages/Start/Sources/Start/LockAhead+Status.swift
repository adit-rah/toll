import Foundation
import Promises

extension LockStatus {
  /// Whether the same apps are shut, or open for a while, as in the other.
  func holds(asSameAs other: LockStatus) -> Bool {
    func holding(_ status: LockStatus) -> LockState? {
      switch status.state {
      case .locked, .waiting, .unlocked, .overdue: status.state
      default: nil
      }
    }
    return holding(self) == holding(other) && daytime == other.daytime
  }

  /// Its version counts looks, and nobody is shown it.
  func says(theSameAs other: LockStatus) -> Bool {
    state == other.state && span == other.span && tonight == other.tonight
      && waiting == other.waiting && daytime == other.daytime && next == other.next
      && hasNoTimerToLock == other.hasNoTimerToLock && skippedToday == other.skippedToday
      && daytimeWaiting == other.daytimeWaiting && unlocksLeft == other.unlocksLeft
  }
}

extension LockAnswer {
  /// It says yes, with nothing that could lock again: that's also how it says it couldn't be saved.
  fileprivate var maySayTooMuch: Bool {
    guard case .done(let status) = self, status.hasNoTimerToLock else { return false }
    return switch status.state {
    case .broken, .notSetUp: true
    default: false
    }
  }
  func refusing(_ why: Refusal) -> LockAnswer { .refused(why, status) }
}

extension StartingLock {
  /// Nil when the lock says something its book alone doesn't, such as that its files are gone.
  func mind(at now: Date) -> (any LockInMind)? {
    inMind().flatMap { $0.status(at: now) == status(at: now) ? $0 : nil }
  }

  /// The lock said yes and couldn't write it down, so it's as it was before.
  func hasLost(_ command: LockCommand, after answer: LockAnswer, at now: Date) -> Bool {
    guard command.canFollow, answer.maySayTooMuch else { return false }
    guard let mind = mind(at: now) else { return true }
    return mind.after(command, at: now)?.lock.isJust(mind, at: now) != true
  }
}
