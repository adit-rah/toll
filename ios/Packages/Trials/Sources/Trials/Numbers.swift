import Promises

/// Every number a test can be tuned by.
public enum Numbers {
  /// Of each of the two.
  public static let daysOfEach = 5
  /// With the days added for those left out.
  public static let mostDays = 14
  /// Of each, before there's anything to show.
  public static let nightsOfEach = 4
  /// Between one test and the next that's offered.
  public static let nightsBetween = 30
  /// Known, before the first is offered.
  public static let nightsBefore = 7

  // Minutes before the lock.
  static let coffee = 500
  static let lights = 70
  static let exercise = 190
  static let rounding = 10

  /// When the lock's own times aren't known.
  static let lock = TimeOfDay(23, 10)
  static let dayStarts = TimeOfDay(5, 0)
}
