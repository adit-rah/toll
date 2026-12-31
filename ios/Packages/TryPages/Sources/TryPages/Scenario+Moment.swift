import Foundation
import Promises
import StandIns

/// Words that set one exact moment, so a page can be shown with the same times, people and numbers each
/// time it's looked at.
extension Scenario {
  /// Takes one of the words below. False when it's none of them.
  mutating func take(moment word: String) -> Bool {
    if word == "screen-time" {
      allowsScreenTime = true
    } else if word == "just-lock" {
      isJustTheLock = true
    } else if word == "one-used" {
      hasUsedOne = true
    } else if word == "snowy" {
      isSnowy = true
    } else if word == "later-weekends" {
      hasLaterWeekends = true
    } else if word == "measured-22" {
      isMeasuredFor22 = true
    } else if let window = Self.windows.first(where: { "window-\($0)" == word }) {
      self.window = WindowID(rawValue: window)
    } else if let time = Self.time(word, after: "asleep-") {
      asleep = time
    } else if let date = Self.night(word) {
      night = date
    } else {
      return false
    }
    return true
  }

  private static let windows = [
    "roofs", "sea", "plain", "lake", "rain", "train", "snow", "wing", "orbit",
  ]

  private static func time(_ word: String, after prefix: String) -> TimeOfDay? {
    word.hasPrefix(prefix) ? time(String(word.dropFirst(prefix.count))) : nil
  }

  /// `on-1221`: the evening of December 21. January is the one after that December.
  private static func night(_ word: String) -> Night? {
    guard word.hasPrefix("on-"), word.count == 7, let number = Int(word.dropFirst(3)) else {
      return nil
    }
    let month = number / 100
    let day = number % 100
    guard month == 12 || month == 1, (1...31).contains(day) else { return nil }
    return Night(year: month == 12 ? 2026 : 2027, month: month, day: day)
  }
}

extension StandInFriends {
  /// Four friends with a name and a window each: two in their evening, one who has said goodnight, and
  /// one still in the day.
  static func named(on night: Night) -> [Friend] {
    let four: [(String, String, WindowLook.Shape, WindowLook.Frame, String, Bool)] = [
      ("Sam", "sea", .arch, .white, "America/Toronto", false),
      ("Noor", "snow", .panes, .night, "America/Toronto", true),
      ("Leo", "train", .round, .blue, "America/Chicago", false),
      ("Maya", "lake", .plain, .wood, "America/Los_Angeles", false),
    ]
    return zip(some(four.count), four).map { made, one in
      Friend(
        id: made.id, name: one.0,
        look: .init(window: WindowID(rawValue: one.1), shape: one.2, frame: one.3),
        timeZone: one.4, saidGoodnight: one.5 ? night : nil, since: made.since)
    }
  }
}
