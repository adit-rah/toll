import Foundation

/// The day, or the first and last days, of something big they're getting ready for. Each is the date
/// of the day itself.
public struct ComingUp: Codable, Sendable, Equatable {
  public let first: Night
  public let last: Night

  public init(first: Night, last: Night) {
    self.first = first
    self.last = last
  }
}

/// Ramadan, at the times they set: up before dawn, back to sleep, then up for the day.
public struct Ramadan: Codable, Sendable, Equatable {
  /// The date of the first day.
  public let first: Night
  public let suhoor: TimeOfDay
  public let backToSleep: TimeOfDay
  public let up: TimeOfDay
  public let lock: TimeOfDay
  /// What the second lock, while they're back asleep, is called.
  public let secondLockName: String

  public init(
    first: Night, suhoor: TimeOfDay, backToSleep: TimeOfDay, up: TimeOfDay, lock: TimeOfDay,
    secondLockName: String
  ) {
    self.first = first
    self.suhoor = suhoor
    self.backToSleep = backToSleep
    self.up = up
    self.lock = lock
    self.secondLockName = secondLockName
  }

  /// The second lock's own id, so the apps for it can be chosen.
  public static let secondLockID = UUID(
    uuid: (0x52, 0x41, 0x4d, 0x41, 0x44, 0x41, 0x4e, 0x00, 0x80, 0, 0, 0, 0, 0, 0, 0x02))
}

extension FactKey where Value == Night {
  /// The night the clock of the place changed. Only there while the new place is still settling.
  public static var zoneChanged: Self { .init("plan.zoneChanged") }
  /// The Monday a full week waits for. Only there while it's waiting.
  public static var fullWeek: Self { .init("plan.fullWeek") }
}

extension FactKey where Value == ComingUp {
  public static var comingUp: Self { .init("plan.comingUp") }
}

extension FactKey where Value == Date {
  /// A second alarm on the morning of the big day, a little after the first.
  public static var secondAlarm: Self { .init("plan.secondAlarm") }
}

extension FactKey where Value == Ramadan {
  /// From when they save it until it ends.
  public static var ramadan: Self { .init("plan.ramadan") }
}
