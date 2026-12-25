import Foundation

extension Copy {
  /// Dawn (D123): plain facts about the screen, the battery and the night. It's a light, not a
  /// promise about sleep; nothing about waking well. It isn't an alarm either, so the offer, the
  /// start sheet and Settings › Dawn say it makes no sound (D134).
  public enum Dawn {
    /// VoiceOver's way out, and its confirmation.
    public static let leave = "Leave dawn"

    /// The reminder at bed.
    public static func reminderTitle(_ bed: String) -> String { "Bed at \(bed)" }
    public static let reminderBody = "Start dawn and leave Dusk open on the charger."

    /// Last night's card, when Dawn stopped before the morning.
    public static func stopped(at time: String, _ stop: DawnRun.Stop) -> String {
      "Dawn stopped at \(time): " + reason(stop)
    }
    public static func reason(_ stop: DawnRun.Stop) -> String {
      switch stop {
      case .closed: "Dusk was closed"
      case .battery:
        "the battery was at \(Int((TollConfig.defaults.dawn.stopBattery * 100).rounded()))%"
      case .heat: "the phone was too hot"
      case .ended, .left: "you left it"
      }
    }
  }
}
