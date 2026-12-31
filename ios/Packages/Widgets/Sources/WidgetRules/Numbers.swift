import Foundation
import Promises

/// Every number the widget's rules turn on.
enum Numbers {
  /// How far ahead entries are drawn at most.
  static let ahead: TimeInterval = 24 * 3600
  /// How often a moment is looked at. Times the rules know of are looked at as well.
  static let step: TimeInterval = 5 * 60
  /// How often the picture is drawn again while the light comes down, though the words are the same.
  static let lightStep: TimeInterval = 10 * 60
  /// How long before the lock the light is worth drawing again for.
  static let lightComesDown: TimeInterval = 3 * 3600
  /// After the unlock the light comes up: how far into that it's part of the way, and when it's up.
  static let lightPartWayUp: TimeInterval = 8 * 60
  static let lightUp: TimeInterval = 30 * 60
  /// The longest a picture stands before it's drawn again, so that its sky is the hour's.
  static let pictureStep: TimeInterval = 30 * 60
  /// How long one friend's turn in the last place lasts, at most.
  static let friendTurn: TimeInterval = 2 * 3600
  /// How long before the lock the Friends widget stops changing who shows.
  static let friendsSettle: TimeInterval = 3 * 3600
  /// Used when the widget has no times of the person's.
  static let morningWithoutTimes = TimeOfDay(7)
  static let lockWithoutTimes = TimeOfDay(23)
  /// How many steps the Lock Screen ring has.
  static let ringSteps = 20.0
  /// How long past the lock time the hours stay up while the lock has yet to say anything.
  static let bridge: TimeInterval = 5 * 60
  /// A second tap this soon after the first is the same tap.
  static let sameTap: TimeInterval = 2
}
