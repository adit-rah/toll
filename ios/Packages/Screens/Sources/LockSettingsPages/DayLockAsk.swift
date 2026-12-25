import Foundation

/// What only the app can do for a daytime lock. It's sent as the app's own command for this part.
public enum DayLockAsk: Codable, Sendable, Equatable {
  public static let part = "day-locks"
  /// iPhone's picker, for this lock's apps.
  case chooseApps(UUID)
  /// Where the phone is now, saved as a place with this id and name.
  case savePlaceHere(UUID, name: String)
}
