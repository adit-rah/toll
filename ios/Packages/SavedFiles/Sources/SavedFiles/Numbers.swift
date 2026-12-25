import Foundation

/// Every adjustable number of this package.
enum Numbers {
  /// Each one costs about as much time as reading the file once more.
  static let mostLeftOut = 200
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
