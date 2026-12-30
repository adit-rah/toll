import Promises

/// Every number the day can be tuned by, in minutes unless it says otherwise.
public enum Numbers {
  /// The timer.
  public static let away = 10
  /// A shorter gap isn't one.
  static let shortestGap = 30
  /// Still to go, so the timer ends well before the next event.
  static let leftOfGap = 20
  /// Hours of the day a gap is spoken of.
  static let gapHours = 9..<18
  static let nightsBetween = 7
  /// Where the day went is told in the evening, this long before the lock.
  static let evening = 130
  /// Less work than this and there's nothing to tell.
  static let leastWork = 60
  /// Where the day went is counted from here when no unlock time says.
  static let countedFrom = TimeOfDay(7, 0)
}
