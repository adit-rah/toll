import Foundation

/// Every number the widget's rules turn on.
enum Numbers {
  /// How far ahead entries are drawn at most.
  static let ahead: TimeInterval = 24 * 3600
  /// How often a moment is looked at. Times the rules know of are looked at as well.
  static let step: TimeInterval = 5 * 60
  /// How often the picture is drawn again while the light comes down, though the words are the same.
  static let lightStep: TimeInterval = 10 * 60
  /// How long before the lock the light is worth drawing again for.
  static let lightComesDown: TimeInterval = 5 * 3600
  /// How many steps the Lock Screen ring has.
  static let ringSteps = 20.0
  /// A second tap this soon after the first is the same tap.
  static let sameTap: TimeInterval = 2
}
