import Foundation
import Promises

extension Moment {
  /// No change is offered that would put a lock more than 6 hours before the usual one, or make one
  /// longer than 14 hours.
  func allows(_ change: PlanChange) -> Bool {
    switch change {
    case .earlyStart(let span):
      return isNear(span.lock, span.unlock)
    case .lateEvent(let lock):
      return Offers.usualSpan(night, self).map { isNear(lock, $0.unlock) } ?? false
    case .clocksChange: return true
    default:
      guard let old = hours, case .setUsual(let new) = commands(for: change).first else {
        return false
      }
      // The lock keeps 3 different sets of times at most.
      let patterns = Set(new.byWeekday.values.map { [$0.lock.minutes, $0.unlock.minutes] })
      return patterns.count <= Numbers.patterns
        && new.byWeekday.allSatisfy { day, held in
          let length = held.lock.forward(to: held.unlock)
          let early = old.byWeekday[day].map { held.lock.minutes(to: $0.lock) } ?? 0
          return length <= Numbers.longestLock && early <= Numbers.mostBeforeUsual
        }
    }
  }

  private func isNear(_ lock: Date, _ unlock: Date) -> Bool {
    guard let usual = Offers.usualSpan(night, self) else { return false }
    return usual.lock.timeIntervalSince(lock) <= Double(Numbers.mostBeforeUsual * 60)
      && Span(lock: lock, unlock: unlock).minutes <= Numbers.longestLock
  }
}
