import Foundation

extension Format {
  private static let weekdays = [
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
  ]
  private static let months = [
    "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December",
  ]

  /// "today", "tomorrow", "yesterday", "Saturday" for the rest of the week ahead, and
  /// "Saturday, January 9" for anything further off or already past.
  public static func day(_ date: Date, now: Date, in calendar: Calendar) -> String {
    let calendar = gregorian(calendar)
    switch daysApart(now, date, calendar) {
    case 0: return "today"
    case 1: return "tomorrow"
    case -1: return "yesterday"
    case 2...6: return weekday(date, in: calendar)
    default: return "\(weekday(date, in: calendar)), \(monthDay(date, in: calendar))"
    }
  }

  /// A moment still to come: "7:00 am" today or the coming morning, "tomorrow at 11:10 pm",
  /// "Saturday at 9:00 am", "Saturday, January 9 at 9:00 am".
  public static func moment(_ date: Date, now: Date, in calendar: Calendar) -> String {
    let calendar = gregorian(calendar)
    let clock = time(date, in: calendar)
    let apart = daysApart(now, date, calendar)
    let comingMorning =
      apart == 1 && calendar.component(.hour, from: now) >= 12
      && calendar.component(.hour, from: date) < 12
    if apart == 0 || comingMorning { return clock }
    return "\(day(date, now: now, in: calendar)) at \(clock)"
  }

  /// "Saturday".
  public static func weekday(_ date: Date, in calendar: Calendar) -> String {
    weekdays[(gregorian(calendar).component(.weekday, from: date) - 1) % 7]
  }

  /// "January 9".
  public static func monthDay(_ date: Date, in calendar: Calendar) -> String {
    let parts = gregorian(calendar).dateComponents([.month, .day], from: date)
    return "\(month(date, in: calendar))\(glue)\(parts.day ?? 1)"
  }

  /// "December".
  public static func month(_ date: Date, in calendar: Calendar) -> String {
    months[(gregorian(calendar).component(.month, from: date) - 1) % 12]
  }

  /// The words are English, so the days are counted the way they're named, whatever the phone's
  /// calendar. The time zone is the one given.
  private static func gregorian(_ calendar: Calendar) -> Calendar {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    return gregorian
  }

  /// Days on the calendar, not spans of 24 hours, which are wrong when the clocks change.
  private static func daysApart(_ from: Date, _ to: Date, _ calendar: Calendar) -> Int {
    calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)
    ).day ?? 0
  }
}
