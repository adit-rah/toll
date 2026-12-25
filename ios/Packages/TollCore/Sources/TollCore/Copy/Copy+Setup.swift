import Foundation

extension Copy {
  /// The working name (decisions D35); every line that says it reads it from here.
  public static let name = "Dusk"
  static func capitalized(_ line: String) -> String {
    line.prefix(1).uppercased() + line.dropFirst()
  }
  static func uncapitalized(_ line: String) -> String {
    line.prefix(1).lowercased() + line.dropFirst()
  }

  /// Hours and minutes of a window: "8 h 30 m".
  public static func length(minutes: Int) -> String {
    let hours = unit(minutes / 60, "h")
    let rest = minutes % 60
    return rest == 0 ? hours : "\(hours) \(unit(rest, "m"))"
  }

  /// A number and its short unit joined by a no-break space, so a line that wraps at large text
  /// never leaves "m" alone under "2 h 5" (D139).
  static func unit(_ number: Int, _ unit: String) -> String { "\(number)\u{00A0}\(unit)" }

  /// "10:30 pm – 7:00 am", and "9:00 am – 5:00 pm" with whole hours: a time is written one way
  /// wherever it's a sentence or a row (D140). Only a chart's axis drops ":00" (`time(short:)`).
  public static func span(_ window: TimeWindow, in calendar: Calendar = .current) -> String {
    "\(time(window.start, in: calendar)) – \(time(window.end, in: calendar))"
  }

  /// The canvas's onboarding, as amended by docs/design-brief.md.
  public enum Setup {
    /// The night's block's stored name; people never see it as a block's name (D68).
    public static let nightName = "Night"
    public static let `continue` = "Continue"

    /// Dusk's one button (D165): someone new, and someone coming back (`SetupEntry.returning`).
    public static let getStarted = "Get started"
  }
}
