import Foundation

/// When a held note is given out. The sender's phone names it, by its own clock.
public enum Release {
  /// The next noon or 6 pm.
  public static func slot(after now: Date, in calendar: Calendar) -> Date {
    let slots = [12, 18].compactMap {
      calendar.nextDate(
        after: now, matching: DateComponents(hour: $0, minute: 0, second: 0),
        matchingPolicy: .nextTime)
    }
    return slots.min() ?? now.addingTimeInterval(86400)
  }

  /// A minute between 9 am and 9 pm in the day ahead, for an answer to a link that couldn't go by
  /// day: it arrives as one sent then would. `pick` chooses among that many.
  public static func answer(after now: Date, in calendar: Calendar, pick: (Int) -> Int) -> Date {
    let first = (Int(now.timeIntervalSince1970) / 60 + 1) * 60
    let minutes = (0..<1440).map { Date(timeIntervalSince1970: Double(first + $0 * 60)) }
      .filter { (9..<21).contains(calendar.component(.hour, from: $0)) }
    return minutes.isEmpty ? slot(after: now, in: calendar) : minutes[pick(minutes.count)]
  }

  public static func wholeHour(from date: Date) -> Date {
    Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 3600).rounded(.up) * 3600)
  }
}
