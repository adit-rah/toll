import Foundation

/// The places a widget can stand. All say the same thing from the same rule.
public enum WidgetSize: String, CaseIterable, Sendable {
  case wide, large
  /// The Home Screen's small square, which is also what StandBy shows.
  case small
  case lockRectangle, lockCircle

  /// The others never ask a question and have no button.
  public var takesButtons: Bool { self == .wide || self == .large }
  /// The Lock Screen ones are words and a sign, with no window behind.
  var hasPicture: Bool { self != .lockRectangle && self != .lockCircle }
}
