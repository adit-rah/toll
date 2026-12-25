import Foundation

/// Every adjustable number of this package.
enum Numbers {
  /// Each one costs about as much time as reading the file once more.
  static let mostLeftOut = 200
  /// Openings that a file may stop before it's left alone.
  static let mostStops = 2
  /// A little less than a day, so that opening the app at the same time each day is enough.
  static let jobsEvery: TimeInterval = 20 * 3600
  /// How long a file that couldn't be read stays, or one from before a step.
  static let asideLasts: TimeInterval = 60 * 86400
  /// Longer than any write takes.
  static let halfWrittenLasts: TimeInterval = 86400
  /// The earlier app's own files, counted from when upkeep first ran.
  static let earlierLasts: TimeInterval = 60 * 86400
  /// No real night or moment is outside these. A day that's only ahead of the phone's clock stays: the
  /// clock may be what's wrong.
  static let years = 2020...2060
  /// The same as moments, by days of 24 hours.
  static let moments =
    Date(
      timeIntervalSince1970: 50 * 365.25 * 86400)...Date(
      timeIntervalSince1970: 91 * 365.25 * 86400)
  /// A night of 24 hours, and the hour the clocks can add.
  static let longestLock: TimeInterval = 25 * 3600
}
