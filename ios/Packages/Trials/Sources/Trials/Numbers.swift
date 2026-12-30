import Promises

/// Every number a test can be tuned by.
public enum Numbers {
  // A test that runs until its answer is clear.

  public static let block = 4
  public static let firstLook = 20
  public static let lookEvery = 10
  /// Where it stops without one.
  public static let clearDays = 90
  /// Days from its start after which it ends, whatever is missing.
  static let longestDays = 130
  /// Days in a row with no counted night after which it ends.
  static let quietDays = 21
  static let noon = TimeOfDay(12, 0)
  /// The two kinds of day miss clearly different shares of their nights above this: the difference
  /// of the shares over its error.
  static let unlikeMissing = 2.5
  /// How many times its error a difference has to be.
  static let clearErrors = 2.82
  /// Minutes either way that the whole range is inside, for "no big difference".
  static let bigDifference = 30.0
  static let clearNightsOfEach = 6
  static let clearNightsOfWeek = 3
  /// Friday and Saturday, as a calendar numbers them.
  static let weekend: Set<Int> = [6, 7]
  /// A night further from the middle than this many robust spreads is pulled in to it.
  static let oddNight = 3.0
  static let robust = 1.4826
  /// For the usual distance, used where more than half the nights are the same and the middle one
  /// is nought.
  static let robustOfMean = 1.2533

  // A 10-day test.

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
  /// With no usual hours, a new day in the diary starts here.
  static let newDayFrom = TimeOfDay(5, 0)
}
