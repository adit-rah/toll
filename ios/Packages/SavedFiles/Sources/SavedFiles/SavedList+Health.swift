import Promises

extension Saved {
  /// So that a flight doesn't move the nights slept before it.
  public static let zones = Saved(
    SavedFile(
      "zones.json", holds: "Which time zones this iPhone has been in lately, and when",
      writer: .app, kept: .days(95)), .kept, opens: .unlocked)

  static let healthRows: [Saved] = [zones]
}
