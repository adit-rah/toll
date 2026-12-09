import Foundation

extension Copy {
  /// The block screen (spec §7), drawn by the system from these strings.
  public enum Shield {
    public static func title(until end: String) -> String { "Locked until \(end)" }
    public static let title = "Locked"
    public static let subtitle = "This app is locked for the night."
    public static let siteSubtitle = "This site is locked for the night."
    /// When it can't tell which block is on, or can't read the state at all: no reason it can't
    /// stand behind (#218, D127).
    public static let blocked = "This app is locked."
    public static let siteBlocked = "This site is locked."
    /// Every block's title is "Locked until …"; the subtitle names the block (the audit).
    public static func blockOn(_ block: String) -> String { "This app is locked during \(block)." }
    public static func siteBlockOn(_ block: String) -> String {
      "This site is locked during \(block)."
    }
    /// D32, after Opal: the easy way out is the first button.
    public static let neverMind = "Never mind"
    /// Opens the app at the pause sheet (D67): the block screen can't start a wait itself. iOS 26
    /// draws it as a capsule as narrow as "Never mind", where "Open Dusk to pause" broke onto two
    /// lines; this one fits on one and answers "N of 3 pauses left this week" above it (D127).
    public static let unlock = "Use a pause"
    public static func pauses(_ left: Int, of max: Int) -> String {
      "\(left) of \(max) pauses left this week."
    }
    public static func noneLeft(back day: String) -> String {
      "No pauses left. They come back \(day)."
    }
    /// A block set to allow none (D136): no button, and the reason there's none.
    public static let noPauses = "No pauses for this block."
    /// More than one block that's on locks the app (D142). A pause lifts only its own block, so
    /// none is offered, and the reason is the person's own choice of blocks.
    public static func lockedByMore(_ names: [String], site: Bool) -> String {
      let all = names.count == 2 ? "both" : "all"
      let thing = site ? "site" : "app"
      return "\(list(names)) \(all) lock this \(thing), so a pause can't open it."
    }
    /// The night among other blocks' names, last: "Study and your night".
    public static let yourNight = "your night"
  }
}
