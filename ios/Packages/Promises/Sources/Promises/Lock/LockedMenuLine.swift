import Foundation

/// A line of the menu on a locked app. iPhone tells only its place, and the page may have been drawn long
/// before the tap. So a place always does the same, and only the last can be missing.
public enum LockedMenuLine: Sendable, CaseIterable {
  /// "It's urgent".
  case first
  /// "I can't sleep" at night, and by day "I need 5 minutes". The app goes on from there, so nothing is
  /// spent if it was the other.
  case second
  /// "I need 5 minutes", at night.
  case third

  /// What it does by itself, before the app is open.
  public var command: LockCommand? {
    switch self {
    case .first: .unlock(.urgent)
    case .second: nil
    case .third: .unlock(.fiveMinutes)
    }
  }
}
