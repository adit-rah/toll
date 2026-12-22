import Foundation

extension Copy {
  /// The buffers around sleep (D76, #144): apps lock a little before sleep and stay locked a little
  /// after waking. "Before sleep", never "bedtime" (D74).
  public enum Gap {
    /// Under Tonight's "Apps lock at 10:15 pm".
    public static func beforeBed(_ minutes: Int) -> String { "\(minutes) min before sleep" }
    /// The strip's snippet: sleep inside the lock.
    public static func sleepSpan(_ asleep: String, _ wake: String) -> String {
      "Sleep \(asleep) – \(wake)"
    }

    /// Monday's card: this week's number, and last week's when it grew. An ease says only the new
    /// number (D65).
    public static func weekCard(_ minutes: Int) -> String {
      "This week, apps lock \(minutes) min before sleep"
    }
    public static func afterWeekCard(_ minutes: Int) -> String {
      "This week, apps stay locked \(minutes) min after you wake"
    }
    /// Both sides changed the same Monday: one line names both, so neither goes unsaid.
    public static func bothWeekCard(before: Int, after: Int) -> String {
      "This week, apps lock \(before) min before sleep and stay locked \(after) min after you wake"
    }
    /// The week's nights, Monday's to Sunday's (D135): "Mon 14 Dec – Sun 20 Dec".
    public static func dates(_ first: Date, _ last: Date, calendar: Calendar = .current) -> String {
      "\(Sky.night(first, calendar: calendar)) – \(Sky.night(last, calendar: calendar))"
    }
    /// The next lock, so the card's minutes and the time agree (D135): "10:00 pm tonight".
    public static func tonightAt(_ time: String) -> String { "\(time) tonight" }
    /// Why it grew. An ease gives no reason (D65).
    public static func upFrom(_ minutes: Int) -> String {
      "Up from \(minutes) after a week with few pauses"
    }
    public static func upFromBoth(_ before: Int, _ after: Int) -> String {
      "Up from \(before) and \(after) after a week with few pauses"
    }
    /// With a week's start held, the title's minutes are the lock's, so the buffer is named as the
    /// person's own time.
    public static func ownTime(_ minutes: Int, upFrom: Int?) -> String {
      let own = "Your own time is \(minutes) min before sleep"
      return upFrom.map { "\(own), up from \($0) after a week with few pauses" } ?? own
    }
    public static func afterUpFrom(_ minutes: Int) -> String {
      "After waking, up from \(minutes) after a week with few pauses"
    }
    /// Keeping last week's number fixes it: the rule won't grow it back (D135).
    public static func keep(_ minutes: Int) -> String { "Keep \(minutes) every night" }
    public static let keepBoth = "Keep last week's"
    public static let okay = "OK"

    /// The one card for an install from before D76.
    public static func offerCard(_ minutes: Int) -> String {
      "Lock apps \(minutes) min before sleep?"
    }
    public static func offerDetail(lock: String, wake: String) -> String {
      "Apps lock at \(lock). Your night still ends at \(wake)."
    }
    public static let turnOn = Home.turnOn

    /// Settings › Sleep, each side.
    public static let grows = "Grows over time"
    /// Beside "Grows over time" in Settings' sheets: it's the default, and where it starts (D140).
    public static func growsDefault(_ start: Int, to target: Int) -> String {
      "Default: \(start) min, growing to \(target)"
    }
    public static let fixed = "Fixed"
    public static func now(_ minutes: Int) -> String { "now \(minutes) min" }
    public static func next(_ minutes: Int) -> String { "next \(minutes)" }
    public static func fixedDetail(_ minutes: Int) -> String {
      minutes == 0 ? "None" : "\(fixed)\(middleDot)\(minutes) min"
    }
    /// "Grows over time · now 30 min · next 45".
    public static func growsDetail(_ minutes: Int, next: Int?) -> String {
      ([grows, now(minutes)] + [next.map(Self.next)].compactMap { $0 })
        .joined(separator: middleDot)
    }
    public static let fromTomorrow = "From tomorrow night"
    /// Settings › Sleep's row for the week (D135): the change still to come, if the weeks go well.
    public static func canGrow(_ minutes: Int, from day: String, weeks: Int) -> String {
      weeks == 1
        ? "Can grow to \(minutes) min from \(day), if this week has few pauses"
        : "Can grow to \(minutes) min from \(day), after \(weeks) weeks with few pauses"
    }

    public static let fixedOption = "The same every night"
    public static let tonightStays = "Tonight stays as it is. This applies from tomorrow night."
  }
}
