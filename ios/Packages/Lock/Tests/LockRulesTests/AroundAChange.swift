import Foundation
import Promises
import Testing

@testable import LockRules

/// Where and when a short life is lived so that the clocks change in the middle of it, and stay in it
/// after a flight: every place here changes within a day of the others, or lies still.
struct AroundAChange {
  let zones: [String]
  /// The day two days before it, at noon.
  let month: Int
  let day: Int
  private let number: Int

  private static let american = [
    "America/Los_Angeles", "America/Denver", "America/Toronto", "America/Havana",
    "America/Halifax", "America/St_Johns", "Asia/Tokyo",
  ]
  private static let southern = [
    "Australia/Lord_Howe", "America/Santiago", "Australia/Sydney", "Pacific/Auckland",
    "Pacific/Easter", "Asia/Kathmandu",
  ]
  private static let european = [
    "Europe/London", "Europe/Athens", "Atlantic/Azores", "America/Nuuk", "Africa/Cairo",
    "Asia/Tokyo",
  ]
  private static let all: [(zones: [String], month: Int, day: Int)] = [
    // An hour comes twice.
    (american, 10, 30), (southern, 4, 3), (european, 10, 23),
    // An hour is missing.
    (american, 3, 6), (southern, 10, 2), (european, 3, 27),
  ]

  init(_ number: Int) {
    // Twice as many with an hour that comes twice.
    let one = Self.all[[0, 1, 2, 0, 1, 2, 3, 4, 5][number % 9]]
    (zones, month, day) = one
    self.number = number
  }

  func begin(_ lived: Lived) throws {
    lived.calendar.timeZone = try #require(
      TimeZone(identifier: zones[number / 9 % (zones.count - 1)]))
    try lived.go(day, 12, month: month)
    (lived.phone as? MadeUpIPhone)?.meansTheSecond = number % 4 > 1
  }

  /// Two in three have a lock or an unlock near the hour that changes. Nil for the others.
  func hours(lock: TimeOfDay, unlock: TimeOfDay, moved minutes: Int) -> UsualHours? {
    let near = TimeOfDay(minutes: 0).adding(number * 7 % 25 * 10 - 60 + minutes)
    switch number % 3 {
    case 0: return UsualHours(every: .init(lock: near.adding(-330), unlock: near))
    case 1: return UsualHours(every: .init(lock: near, unlock: near.adding(480)))
    default: return nil
    }
  }
}
