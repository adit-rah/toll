import Foundation

extension Copy {
  /// The pause (D67): plain words, no Dusk-only terms (D65). The code keeps the spec's `Door`.
  public enum Door {
    /// What the dots say, spoken and beside them.
    public static func pausesLeft(_ left: Int, of max: Int) -> String {
      "\(left) of \(max) pauses left this week"
    }
    /// A day block's dots on Tonight, spoken with its name (D136).
    public static func pausesLeftFor(_ block: String, _ left: Int, of max: Int) -> String {
      "\(left) of \(max) pauses left for \(block)"
    }
    public static func pausesOf(_ left: Int, _ max: Int) -> String {
      "\(left) of \(max) left this week"
    }
    public static func noneOf(_ max: Int) -> String { "0 of \(max)" }
    /// Choosing, beside the dot it would spend, so the words count what the picture shows (#129).
    public static func spends(_ left: Int) -> String {
      left == 1 ? "This uses the last one this week" : "This uses 1 of \(left) left this week"
    }
    public static func spendsSpoken(_ left: Int, of max: Int) -> String {
      "\(pausesLeft(left, of: max)). \(spends(left))."
    }
    /// The day the week's pauses come back: "Monday", or "today" on the morning of it.
    public static func refillDay(_ refill: Date, now: Date, in calendar: Calendar = .current)
      -> String
    {
      calendar.isDate(refill, inSameDayAs: now) ? "today" : weekday(refill, in: calendar)
    }
    public static func back(_ day: String) -> String { "back \(day)" }
    public static func noneLeftBack(_ day: String) -> String { "No pauses left · back \(day)" }
    /// Under This week while any is spent.
    public static func comeBack(_ day: String) -> String { "Pauses come back \(day)." }

    // Choosing
    /// Names what's paused (D136): the night as "the lock" (D137), a block by its name.
    public static func question(minutes: Int, block: String? = nil) -> String {
      "Pause \(block ?? "the lock") for \(minutes) minutes?"
    }
    public static func pauseFor(minutes: Int) -> String { "Pause for \(minutes) min" }
    public static let notNow = "Not now"
    public static func waitFirst(seconds: Int) -> String {
      // The night's stays "60 seconds", as the sheet has always said; longer waits in minutes.
      let wait = seconds >= 120 ? Settings.duration(seconds) : "\(seconds) seconds"
      return "You wait \(wait) first. Cancelling costs nothing."
    }
    /// Over the chips that change which block is paused, with more than one on (D136).
    public static let which = "Which block"
    /// The night's chip; other blocks' say their names.
    public static let night = "Night"
    public static func chipSpoken(_ block: String) -> String { "Pause \(block)" }

    // Waiting
    /// Locked apps, not "every app": nothing else was closed (the audit). Only the block's
    /// (D136); nil is the night.
    public static func onceWaitEnds(minutes: Int, block: String? = nil) -> String {
      "\(locked(block)) open for \(minutes) minutes when the wait ends."
    }
    /// "Locked apps", "Apps locked during Study": the block screen's own words (D137).
    static func locked(_ block: String?) -> String {
      block.map { "Apps locked during \($0)" } ?? "Locked apps"
    }
    public static let leaveFreely = "You can leave this screen. The wait keeps going."
    public static func opensInSpoken(minutes: Int, seconds: Int) -> String {
      switch (minutes, seconds) {
      case (0, let s): "Opens in \(s) seconds."
      case (let m, 0): m == 1 ? "Opens in 1 minute." : "Opens in \(m) minutes."
      case (let m, let s): "Opens in \(m) minute\(m == 1 ? "" : "s") \(s) seconds."
      }
    }
    public static let cancel = "Cancel"
    /// Said to VoiceOver as the wait starts (D139).
    public static func waitStartedSpoken(minutes: Int, seconds: Int) -> String {
      "Wait started. \(opensInSpoken(minutes: minutes, seconds: seconds))"
    }

    // Open
    public static let isOpen = "Paused"
    public static func locksAt(_ time: String) -> String { "Locks again at \(time)" }
    /// With another block on, a pause lifts only its own (D136), and says so.
    public static func opensUntilThen(_ block: String? = nil, othersOn: Bool = false) -> String {
      let open =
        block.map { "Apps locked during \($0) are open until then." }
        ?? "The locked apps are open until then."
      return othersOn ? "\(open) Other blocks stay on." : open
    }
    /// Said to VoiceOver as the wait ends and the apps open (D139); nil is the night.
    public static func openedSpoken(until time: String, block: String? = nil) -> String {
      let paused = block.map { "\($0) paused" } ?? isOpen
      return "\(paused). \(locked(block)) are open until \(time)."
    }
    public static let leftWord = "left"
    public static func leftSpoken(minutes: Int, seconds: Int) -> String {
      switch (minutes, seconds) {
      case (0, let s): "\(s) seconds left"
      case (let m, 0): m == 1 ? "1 minute left" : "\(m) minutes left"
      case (let m, let s): "\(m) minute\(m == 1 ? "" : "s") \(s) seconds left"
      }
    }
    /// D-4: said here and nowhere else. A time, not a second countdown beside the big one; the
    /// bar's tick marks the same moment (#129).
    public static func regretBefore(_ time: String) -> String {
      "Lock again before \(time) and you keep the pause."
    }
    public static let lockAgain = "Lock again"
    /// Over "Lock again" once the regret window is over: the button now ends a pause that's spent.
    public static let pauseUsed = "This pause is used. Locking ends it early."

    // None left
    public static let noneTitle = "No pauses left"
    /// Nil is the night; a block's are said as its own (D136).
    public static func weekly(
      _ max: Int, refill: Date, block: String? = nil, in calendar: Calendar = .current
    ) -> String {
      let who = block.map { "\($0) has" } ?? "You get"
      return "\(who) \(max) a week. They come back every \(weekday(refill, in: calendar)) at noon."
    }
    /// No block that's on allows pauses (D136).
    public static let noPausesTitle = "No pauses"
    public static let noPausesBody =
      "The block that's on allows none. You can change that on Blocks."
    public static let othersWork = "Everything you didn't lock still works."
    public static let ok = "OK"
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
