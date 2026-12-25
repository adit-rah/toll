import Foundation

extension Copy {
  /// The pause (D67): plain words, no Dusk-only terms (D65). The code keeps the spec's `Door`.
  public enum Door {
    /// The day the week's pauses come back: "Monday", or "today" on the morning of it.
    public static func refillDay(_ refill: Date, now: Date, in calendar: Calendar = .current)
      -> String
    {
      calendar.isDate(refill, inSameDayAs: now) ? "today" : weekday(refill, in: calendar)
    }
  }

  /// The day's short name in the phone's language ("Mon").
  public static func shortWeekday(_ date: Date, in calendar: Calendar = .current) -> String {
    date.formatted(
      Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).weekday(.abbreviated))
  }

  /// The day's name in the phone's language ("Monday").
  public static func weekday(_ date: Date, in calendar: Calendar = .current) -> String {
    let locale = calendar.locale.flatMap { $0.identifier.isEmpty ? nil : $0 } ?? .current
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.calendar = calendar
    formatter.timeZone = calendar.timeZone
    formatter.setLocalizedDateFormatFromTemplate("EEEE")
    return formatter.string(from: date)
  }
}
