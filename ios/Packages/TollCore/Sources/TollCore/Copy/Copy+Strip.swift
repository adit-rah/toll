import Foundation

extension Copy {
  /// Tonight's strip of the day and the snippet a tap on it opens (D75). The night is "Your night",
  /// never a block (D68); each state says when, in words anyone uses.
  public enum Strip {
    public static let yourNight = "Your night"
    public static let onNow = Home.onNow
    public static let paused = "Paused"
    public static let tonight = "Tonight"
    public static let laterToday = "Later today"
    public static let tomorrow = "Tomorrow"
    public static let ended = "Ended"
    public static let off = Home.off
    public static let waiting = Blocks.waiting
    public static let whenHome = "Apps lock when you're home"
    public static let whenThere = "Apps lock when you're there"
    public static let edit = "Edit"
    /// The strip's VoiceOver action and the snippet link's label: "Edit Your night", "Edit Study".
    public static func edit(_ title: String) -> String { "Edit \(title)" }
    /// What a tap on the strip does, for VoiceOver.
    public static let hint = "Shows its hours, apps and place"
    public static func now(_ time: String) -> String { "Now, \(time)" }

    /// The night in one sentence, before the strip's parts (D157), with the lock's own times and
    /// "lock" as the state's word (D137).
    public static func summary(_ state: DayTimeline.Segment.State, from: String, to: String)
      -> String
    {
      switch state {
      case .later: "Tonight, apps lock at \(from) and open at \(to)."
      case .on: "Apps are locked until \(to)."
      case .paused: "Your night is paused and ends at \(to)."
      case .away: "Apps lock once you're home, until \(to)."
      case .waiting: "Your night waits for Always location to know when you're home."
      case .ended: "Your night ended at \(to)."
      case .off: "Nothing locks tonight."
      }
    }
  }
}
