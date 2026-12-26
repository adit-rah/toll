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

/// The times the night before a big day and its morning would have, for a weekday's evening and a
/// weekend's. Nil where their plan has no such line.
public struct ComingUpTimes: Codable, Sendable, Equatable {
  public let tasks: TimeOfDay?
  public let weekendTasks: TimeOfDay?
  public let secondAlarm: TimeOfDay?
  public let weekendSecondAlarm: TimeOfDay?

  public init(
    tasks: TimeOfDay?, weekendTasks: TimeOfDay?, secondAlarm: TimeOfDay?,
    weekendSecondAlarm: TimeOfDay?
  ) {
    self.tasks = tasks
    self.weekendTasks = weekendTasks
    self.secondAlarm = secondAlarm
    self.weekendSecondAlarm = weekendSecondAlarm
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

/// Which shift each day is, and when they sleep after each kind.
public struct Shifts: Codable, Sendable, Equatable {
  public enum Kind: String, Codable, Sendable, CaseIterable {
    case day, night, off
  }

  public struct Sleep: Codable, Sendable, Equatable {
    public let asleep: TimeOfDay
    public let awake: TimeOfDay

    public init(asleep: TimeOfDay, awake: TimeOfDay) {
      self.asleep = asleep
      self.awake = awake
    }
  }

  /// By the day of the shift, 1 is Sunday.
  public let byWeekday: [Int: Kind]
  public let times: [Kind: Sleep]
  /// They'd rather be asked each day.
  public let askEachDay: Bool

  public init(byWeekday: [Int: Kind], times: [Kind: Sleep], askEachDay: Bool = false) {
    self.byWeekday = byWeekday
    self.times = times
    self.askEachDay = askEachDay
  }
}

extension FactKey where Value == Shifts {
  public static var shifts: Self { .init("plan.shifts") }
}

extension FactKey where Value == Night {
  /// The night the clock of the place changed. Only there while the new place is still settling.
  public static var zoneChanged: Self { .init("plan.zoneChanged") }
  /// The Monday a full week waits for. Only there while it's waiting.
  public static var fullWeek: Self { .init("plan.fullWeek") }
}

extension FactKey where Value == Int {
  /// How many long days made the week a full one. There when `fullWeek` is.
  public static var fullWeekDays: Self { .init("plan.fullWeekDays") }
}

extension FactKey where Value == ComingUp {
  public static var comingUp: Self { .init("plan.comingUp") }
}

extension FactKey where Value == ComingUpTimes {
  /// There whenever there's a plan, so a page can show them before anything is saved.
  public static var comingUpTimes: Self { .init("plan.comingUpTimes") }
}

extension FactKey where Value == Date {
  /// A second alarm on the morning of the big day, a little after the first.
  public static var secondAlarm: Self { .init("plan.secondAlarm") }
}

extension FactKey where Value == Ramadan {
  /// From when they save it until it ends.
  public static var ramadan: Self { .init("plan.ramadan") }
}
