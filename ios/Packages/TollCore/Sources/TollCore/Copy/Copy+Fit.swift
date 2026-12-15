import Foundation

extension Copy {
  /// Dusk fitted to the person's sleep (#144): onboarding's steps from Health or a question, the
  /// time around sleep, the one-time flow for people already using Dusk, and Settings › Sleep.
  /// Sleep is when they fall asleep, never "bed" (D74 bans "bedtime").
  public enum Fit {
    /// Welcome, under the free nights: the whole purchase, quieter (#144).
    public static func start(nights: Int) -> String { "Start my \(nights) free nights" }
    /// Opens the choice (D163): two prices don't fit a link, and the choice says both.
    public static let buyNow = "Buy it now"

    public static let title = "Fit \(name) to your sleep"
    /// What Health is used for and where it stays, in the step's one line (D152). That nothing is
    /// written to Health is said by iOS's sheet and Settings' Apple Health row.
    public static let line =
      "Your sleep in Apple Health suggests your hours, and stays on this iPhone."
    public static let useHealth = "Use Apple Health"
    public static let setMyself = "Set my hours myself"

    /// Your sleep: found in Health, or asked. The rows hold the times and Fri and Sat apart.
    public static func found(asleep: String, wake: String) -> String {
      "You usually sleep \(asleep) – \(wake)"
    }
    public static let ask = "When do you sleep?"
    public static func foundNote(_ nights: Int) -> String {
      "From your last \(nights) nights in Apple Health."
    }
    public static let askNote = "Your best guess is fine."
    /// Health had too few recent nights, or reading was refused: iOS doesn't say which, and an
    /// iPhone alone writes no sleep. Why is said on Your sleep and Settings' Apple Health row.
    public static let askAfterHealth =
      "Apple Health has too few recent nights, so your best guess is fine."
    public static let fallAsleep = "Fall asleep"
    public static let wakeUp = "Wake up"
    /// The sleep drawn as moon asleep – wake sun, read out in one line.
    public static func sleepLabel(asleep: String, wake: String) -> String {
      "Asleep \(asleep) to \(wake)"
    }

    /// The time around sleep.
    public static let aroundTitle = "Apps lock around your sleep"
    public static let before = "Before sleep"
    public static let after = "After waking"
    /// The buffers are the same recommended start for everyone; only the hours come from Health.
    public static let suggested = "Recommended to start, and you can change either."
    /// Someone with weeks of their own nights: what each side grows to is fitted from them (#145).
    public static let fitted = "Fitted to your nights so far, and you can change either."
    public static let changeHint = "Changes how long, tonight and as it grows"
    /// Each side's sheet: what it does, and for after waking what it's for, claimed no more
    /// strongly than that.
    public static let beforeSheet =
      "Apps lock this long before you fall asleep, and longer after a week with few pauses."
    public static let afterSheet =
      "Apps stay locked this long after you wake, and longer after a week with few pauses."
    public static let done = "Done"
    /// A buffer's row: tonight's minutes and what it grows to, or none.
    public static func grows(_ minutes: Int, to target: Int) -> String {
      minutes == 0
        ? off
        : minutes >= target
          ? "\(minutes) min every night" : "\(minutes) min tonight, growing to \(target)"
    }
    public static let tonight = "Tonight"
    public static let growsTo = "Grows to"
    public static func minutes(_ minutes: Int) -> String { "\(minutes) min" }
    /// The drawing's ends: when apps lock, and when they open again.
    public static func lockAt(_ time: String) -> String { "Lock \(time)" }
    public static func openAt(_ time: String) -> String { "Open \(time)" }
    public static func pictureLabel(lock: String, asleep: String, wake: String, open: String)
      -> String
    {
      "Apps lock at \(lock), asleep \(asleep) to \(wake), apps open at \(open)"
    }

    /// A block's line: the buffer after waking, beside "15 min before sleep".
    public static let off = "None"
    public static func afterWaking(_ minutes: Int) -> String {
      minutes == 0 ? "None after waking" : "\(minutes) min after waking"
    }

    /// The one-time flow for people already using Dusk (#144), as Tonight's card and its sheet.
    public static let cardTitle = "Fit \(name) to your sleep"
    public static let cardDetail =
      "Set when you sleep, and a while before and after it with apps locked."
    public static let cardAction = "Start"
    public static let save = "Save"
    public static let cancel = "Cancel"

    /// Settings › Sleep: sleep and both buffers in one place.
    public static let row = "Sleep"
    /// "11:20 pm – 7:10 am · 15 min before · 10 min after".
    public static func rowDetail(sleep: String, before: Int, after: Int) -> String {
      [sleep, "\(before) min before", "\(after) min after"].joined(separator: middleDot)
    }
    public static let sheetTitle = "Sleep"
    public static let sheetBody =
      "When you usually sleep, and how long apps stay locked around it."
    public static let weekends = "Fri and Sat nights"
  }
}
