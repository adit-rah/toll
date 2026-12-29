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
