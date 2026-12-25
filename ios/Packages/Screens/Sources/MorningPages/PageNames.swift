import Promises

extension PageID {
  public static let yourMornings = PageID("your-mornings")
  /// Choosing when to wake up. Home's alarm row and the plan's "Wake up" open it.
  public static let alarmTime = PageID("alarm-time")
  static let anotherTime = PageID("alarm-another-time")
  /// Whether iPhone holds what they chose.
  public static let alarmSet = PageID("alarm-set")
  /// Asked on Friday evening.
  public static let saturday = PageID("ask-saturday")
}
