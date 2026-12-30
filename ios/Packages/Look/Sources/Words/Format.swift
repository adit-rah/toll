import Foundation
import Promises

/// Times, spans and counts, written one way everywhere. A number stays on one line with its unit.
public enum Format {
  static let glue = "\u{a0}"

  public enum Hour: Sendable {
    /// "7:00 am", as on the screens.
    case withMinutes
    /// "7 am" on the hour, for chart labels and prose such as "Dim lights at 10 pm".
    case short
  }

  /// "11:10 pm", "noon" or "midnight". Always am or pm, whatever the phone's 24-hour setting.
  public static func time(_ time: TimeOfDay, _ hour: Hour = .withMinutes) -> String {
    if time.minutes == 0 { return "midnight" }
    if time.minutes == 720 { return "noon" }
    let twelve = (time.hour + 11) % 12 + 1
    let half = time.hour < 12 ? "am" : "pm"
    if hour == .short, time.minute == 0 { return "\(twelve)\(glue)\(half)" }
    return "\(twelve):\(two(time.minute))\(glue)\(half)"
  }

  public static func time(_ date: Date, in calendar: Calendar, _ hour: Hour = .withMinutes)
    -> String
  {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return time(TimeOfDay(parts.hour ?? 0, parts.minute ?? 0), hour)
  }

  /// The same words with ordinary spaces, for what's written outside the pages.
  public static func plain(_ text: String) -> String {
    text.replacingOccurrences(of: glue, with: " ")
  }

  /// "7 h 5 min", with both parts even when one is nought.
  public static func hoursAndMinutes(_ total: Int) -> String {
    "\(total / 60)\(glue)h \(total % 60)\(glue)min"
  }

  /// "9:30 pm to 10:30 pm".
  public static func range(_ from: TimeOfDay, _ to: TimeOfDay) -> String {
    "\(time(from)) to \(time(to))"
  }

  /// A length of time: "5 minutes", "1 hour", "7 h 05 min". VoiceOver hears the words in full.
  public static func length(minutes total: Int) -> Phrase {
    let total = max(0, total)
    let (hours, rest) = (total / 60, total % 60)
    if hours == 0 { return Phrase(minutes(rest)) }
    if rest == 0 { return Phrase(self.hours(hours)) }
    return Phrase(
      "\(hours)\(glue)h \(two(rest))\(glue)min", spoken: "\(self.hours(hours)) \(minutes(rest))")
  }

  public static func minutes(_ n: Int) -> String { count(n, "minute") }
  public static func hours(_ n: Int) -> String { count(n, "hour") }
  public static func apps(_ n: Int) -> String { count(n, "app") }
  public static func nights(_ n: Int) -> String { count(n, "night") }

  /// "1 app", "6 apps".
  public static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
    "\(n)\(glue)\(n == 1 ? one : many ?? one + "s")"
  }

  /// "9 of 28 nights".
  public static func count(_ n: Int, of total: Int, _ many: String) -> String {
    "\(n) of \(total)\(glue)\(many)"
  }

  private static func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
}
