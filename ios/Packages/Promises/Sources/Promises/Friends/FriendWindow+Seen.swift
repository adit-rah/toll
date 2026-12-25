import Foundation

/// A friend's window at one moment, for the app, a notification and the widget alike, so no two can
/// disagree. Nothing that came from their phone but a goodnight can change it before the next noon.
extension FriendWindow {
  /// By the clock where they are, or by `calendar` when they don't share theirs. `saidGoodnight` is
  /// the night they last said it, and nil for someone this person has made quiet.
  public static func seen(
    look: WindowLook, timeZone: String?, goesOutAt: TimeOfDay?, saidGoodnight: Night?,
    at now: Date, calendar: Calendar
  ) -> FriendWindow {
    var there = calendar
    if let zone = timeZone.flatMap(TimeZone.init(identifier:)) { there.timeZone = zone }
    let clock = there.component(.hour, from: now)
    let part: Hour =
      switch clock {
      case FriendHours.night: .night
      case FriendHours.morning: .morning
      case FriendHours.day: .day
      default: .evening
      }
    // Only in the evening: the light is on by day whatever anyone said, so it never says someone's up.
    var isOut = false
    if part == .evening {
      isOut = saidGoodnight == Night(containing: now, in: there)
      if let out = goesOutAt, out.hour >= FriendHours.day.upperBound {
        isOut = isOut || clock * 60 + there.component(.minute, from: now) >= out.minutes
      }
    }
    return FriendWindow(look: look, hour: part, lightIsOn: !isOut)
  }
}

private enum FriendHours {
  /// Every window is dark in these, by its owner's clock.
  static let night = 0..<6
  static let morning = 6..<11
  static let day = 11..<18
}
