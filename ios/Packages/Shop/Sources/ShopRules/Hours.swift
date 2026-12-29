import Foundation
import Promises

/// The shop is told when apps lock and unlock, and nothing else about anyone's night.
public enum Opening {
  /// Closed from an hour before the lock until apps unlock. On a night when nothing will lock, the
  /// usual times stand.
  public static func hours(
    at now: Date, lock: LockStatus, usual: UsualHours?, calendar: Calendar
  ) -> ShopHours {
    let spans = spans(around: now, lock: lock, usual: usual, calendar: calendar)
    let closed = spans.filter {
      now >= $0.lock.addingTimeInterval(-Numbers.closesBeforeLock) && now < $0.unlock
    }
    if lock.isNight {
      let until = lock.span.map(\.unlock) ?? closed.map(\.unlock).max()
      if let until = until ?? spans.map(\.unlock).filter({ $0 > now }).min() {
        return .closed(until: until)
      }
    }
    // Nor is anything sold in the small hours, whatever the lock time.
    if calendar.component(.hour, from: now) < Numbers.shutUntilHour {
      let morning =
        calendar.date(bySettingHour: Numbers.shutUntilHour, minute: 0, second: 0, of: now) ?? now
      // A lock that shuts the shop before then keeps it shut until that night's unlock.
      let later = spans.filter {
        $0.lock.addingTimeInterval(-Numbers.closesBeforeLock) <= morning && $0.unlock > now
      }
      let until = later.map(\.unlock).reduce(morning) { max($0, $1) }
      return .closed(until: until)
    }
    if let until = closed.map(\.unlock).max() { return .closed(until: until) }
    let midnight = calendar.nextDate(
      after: now, matching: DateComponents(hour: 0), matchingPolicy: .nextTime)
    let next =
      spans.map { $0.lock.addingTimeInterval(-Numbers.closesBeforeLock) }
      .filter { $0 > now } + [midnight].compactMap(\.self)
    return .open(until: next.min())
  }

  /// When apps next unlock after a moment: where a night's trial or a refunded window ends.
  public static func nextUnlock(
    after now: Date, lock: LockStatus, usual: UsualHours?, calendar: Calendar
  ) -> Date {
    spans(around: now, lock: lock, usual: usual, calendar: calendar)
      .map(\.unlock).filter { $0 > now }.min() ?? now.addingTimeInterval(86400)
  }

  /// Last night, tonight and tomorrow's. The lock's own span takes its night's place.
  private static func spans(
    around now: Date, lock: LockStatus, usual: UsualHours?, calendar: Calendar
  ) -> [Span] {
    let tonight = Night(containing: now, in: calendar)
    let will: Bool =
      switch lock.state {
      case .skipped, .paused: false
      default: true
      }
    let own = will ? lock.span : nil
    let ownNight = own.map { Night(containing: $0.lock, in: calendar) }
    let usualOnes = (-1...1).compactMap { offset -> Span? in
      let night = tonight.adding(offset, in: calendar)
      guard night != ownNight else { return nil }
      let hours = usual?.nearest(to: night.weekday(in: calendar))
      return night.span(
        lock: hours?.lock ?? Numbers.usualLock, unlock: hours?.unlock ?? Numbers.usualUnlock,
        in: calendar)
    }
    return usualOnes + (own.map { [$0] } ?? [])
  }
}
