import Foundation

extension Copy {
  /// The Lock Screen (D159): the pause's Live Activity and the widget. The rest of their words are
  /// the pause sheet's and Tonight's own.
  public enum LockScreen {
    /// The widget while the night is locked.
    public static func opensAt(_ time: String) -> String { "Apps open at \(time)" }
    /// The Live Activity's words once its time has passed and Dusk hasn't run to end it.
    public static func lockedAgain(_ time: String) -> String { "Locked again at \(time)" }
    /// What's paused, under "Locks again at": the night as the pause sheet's chip names it.
    public static func pauseOf(_ block: String?) -> String {
      "Pause\(middleDot)\(block ?? Door.night)"
    }
    /// The same, as VoiceOver reads it: no dot to read out.
    public static func pauseSpoken(_ block: String?) -> String {
      "Pause for \(block ?? "the night")"
    }
    /// The countdown, spoken: iOS reads the timer's own value after it.
    public static let timeLeft = "Time left"
    /// The widget gallery's name and line for it.
    public static let widgetName = "Tonight"
    public static let widgetDescription = "When apps lock and open again."
  }
}
