import Foundation

extension Copy {
  /// The Lock Screen (D159): the pause's Live Activity and the widget. Anyone holding the phone can
  /// read them, so they name no block. The rest of their words are the pause sheet's and Tonight's.
  public enum LockScreen {
    /// The widget before the lock: Tonight's eyebrow ("Apps lock at", "Apps lock tomorrow at") and
    /// the time.
    public static func locksAt(_ eyebrow: String, _ time: String) -> String { "\(eyebrow) \(time)" }
    /// The widget while the night is locked.
    public static func opensAt(_ time: String) -> String { "Apps open at \(time)" }
    /// The widget while the night's pause is open.
    public static func pausedUntil(_ time: String) -> String { "\(Home.pausedUntil) \(time)" }
    /// Under the line, another block on, unnamed; several use Tonight's "2 blocks on until …".
    public static func otherOn(_ time: String) -> String { "Another block on until \(time)" }
    public static func otherPaused(_ time: String) -> String {
      "Another block paused until \(time)"
    }
    /// The widget's line and the other block's, read as two sentences.
    public static func spoken(_ line: String, _ other: String?) -> String {
      other.map { "\(line). \($0)" } ?? line
    }

    /// The Live Activity in the wait: both times, so nothing says the apps are open before they
    /// are.
    public static func opensFromTo(_ from: String, _ to: String) -> String {
      "Apps open \(from) – \(to)"
    }
    public static func opensFromToSpoken(_ from: String, _ to: String) -> String {
      "Apps open from \(from) to \(to)"
    }
    /// The Live Activity's words once its time has passed and Dusk hasn't run to end it.
    public static func lockedAgain(_ time: String) -> String { "Locked again at \(time)" }
    /// Under its words: what it is, with no block's name.
    public static let pause = "Pause"
    /// What VoiceOver reads for the whole activity.
    public static func activitySpoken(_ words: String) -> String { "\(pause). \(words)." }
    /// The countdown, spoken, in every phase: iOS reads the timer's own value after it.
    public static let endsIn = "Ends in"
    /// The widget gallery's name and line for it.
    public static let widgetName = "Tonight"
    public static let widgetDescription = "When apps lock and open again."
  }
}
