import Foundation

/// A time on the clock, with no day: 11:10 pm.
public struct TimeOfDay: Hashable, Comparable, Codable, Sendable {
  /// Minutes after midnight, 0 to 1,439.
  public let minutes: Int

  /// Any number of minutes, wrapped into one day: -30 is 11:30 pm.
  public init(minutes: Int) { self.minutes = ((minutes % 1440) + 1440) % 1440 }

  public init(_ hour: Int, _ minute: Int = 0) { self.init(minutes: hour * 60 + minute) }

  public var hour: Int { minutes / 60 }
  public var minute: Int { minutes % 60 }

  /// A lock that starts at this time is for someone who sleeps by day.
  public var isInDay: Bool { (6..<18).contains(hour) }
  /// Waking before this hour, it may still be dark.
  public static let lightFromHour = 7
  /// Last night's sleep is said until this hour, by the pages and the messages alike.
  public static let morningUntilHour = 11

  /// By the clock, midnight first. To order an evening, compare `minutesAfterNoon`.
  public static func < (a: Self, b: Self) -> Bool { a.minutes < b.minutes }

  /// How far into a night this is, since a night runs noon to noon: 11:00 pm is 660, 1:00 am is 780.
  public var minutesAfterNoon: Int { (minutes + 720) % 1440 }

  public func adding(_ delta: Int) -> Self { .init(minutes: minutes + delta) }

  /// To the nearest `step` minutes.
  public func rounded(to step: Int) -> Self {
    .init(minutes: Int((Double(minutes) / Double(step)).rounded()) * step)
  }

  /// The shorter way round the clock, positive when `other` is later.
  public func minutes(to other: Self) -> Int {
    let forward = (other.minutes - minutes + 1440) % 1440
    return forward > 720 ? forward - 1440 : forward
  }
}
