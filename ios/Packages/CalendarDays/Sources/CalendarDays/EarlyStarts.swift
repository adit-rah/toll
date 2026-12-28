import Foundation
import Promises

/// Whether early starts come often enough to ask which days they are.
public enum EarlyStarts {
  static let days = 28
  static let atLeast = 4
  /// Someone starts an hour before the first thing, and 20 minutes short of that changes nothing.
  static let beforeStart = 60
  static let byAtLeast = 20
  /// A first thing outside these hours isn't a morning's start.
  static let mornings = 4..<12
  static let longest: TimeInterval = 16 * 3600

  /// Monday to Friday of the last 4 weeks, each against the unlock time of that morning.
  public static func often(
    _ events: [DateInterval], usual: UsualHours, before now: Date, in calendar: Calendar
  ) -> Bool {
    let today = calendar.startOfDay(for: now)
    let early = (1...days).filter { back in
      guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return false }
      let weekday = calendar.component(.weekday, from: day)
      guard (2...6).contains(weekday),
        let unlock = usual.byWeekday[weekday - 1]?.unlock
      else { return false }
      let first = events.filter {
        $0.duration < longest && calendar.isDate($0.start, inSameDayAs: day)
      }
      .map { calendar.dateComponents([.hour, .minute], from: $0.start) }
      .map { TimeOfDay($0.hour ?? 0, $0.minute ?? 0) }
      .filter { mornings.contains($0.hour) }
      .map(\.minutes).min()
      return first.map { unlock.minutes - ($0 - beforeStart) >= byAtLeast } ?? false
    }
    return early.count >= atLeast
  }
}
