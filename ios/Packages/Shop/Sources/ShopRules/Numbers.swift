import Promises

enum Numbers {
  static let nightsForOne = 30
  static let closesBeforeLock = 3600.0
  /// Closed from midnight until this hour, for everyone.
  static let shutUntilHour = 5
  /// For someone with no usual times yet.
  static let usualLock = TimeOfDay(22)
  static let usualUnlock = TimeOfDay(7)
  /// How long a purchase waits to be approved before it's no longer said to be waiting.
  static let waitsForApproval = 3.0 * 86400
  /// "You tried it last night" is true for a day.
  static let triedCardLasts = 86400.0
  /// Nights already counted that are remembered, so none counts twice.
  static let nightsRemembered = 60
  /// Gifts remembered while Apple has yet to say what came of them.
  static let giftsRemembered = 20
}
