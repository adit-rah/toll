/// Every name the earlier app gave iPhone and its files, exactly as it wrote them. Whatever isn't
/// taken over under one of these has to go, or nothing would own it.
public enum EarlierNames {
  /// In the folder the app shares with its extensions.
  public static let state = "state.json"
  public static let windows = "windows.json"
  public static let nights = "nights.jsonl"
  /// Someone ended the earlier lock themselves.
  public static let ended = "old-lock-ended"

  /// What held apps shut. It never used another.
  public static let shields = (0..<8).map { "block.\($0)" } + ["sleep", "blocks"]
  /// What its own timers were called. The app before it left some under other names, so any timer that
  /// nobody knows goes too.
  public static let timers = ["w.", "s.", "t.", "door", "hold", "sleep."]
  public static let reminders = ["headsUp-", "dawn-", "skips-"]
  public static let places = "places"
  public static let task = "com.advan.toll.store-refresh"

  public static let keychain = "com.advan.toll"
  /// Written when someone finished setup, for this iPhone only. A new iPhone never has it.
  public static let setUpHere = "trialStart"
  /// Followed by the year.
  public static let nightsByYear = "nights."
  static let nightsHeader = "dusk-nights"
  static let nightsLock = "dusk"

  public static func isTimer(_ name: String) -> Bool { timers.contains { name.hasPrefix($0) } }
}
