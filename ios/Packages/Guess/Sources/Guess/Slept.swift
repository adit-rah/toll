import Foundation
import Promises

/// Falling asleep and waking as clock times, in minutes after the noon the night starts at. Waking is
/// always the later number.
public struct Clock: Codable, Sendable, Equatable {
  public var asleep: Int
  public var wake: Int

  public init(asleep: Int, wake: Int) {
    self.asleep = asleep
    self.wake = wake
  }
}

/// One night as the guess reads it, on the clock of the place it was slept in.
struct Slept: Equatable {
  let night: Night
  let times: Clock
  let from: SleepDay.From

  private static let shortest: TimeInterval = 2 * 3600
  private static let longest: TimeInterval = 16 * 3600
  private static let sleepNights = 7
  private static let lookingBack = 28

  /// One stretch for each night and kind of record, the longest, oldest first.
  static func all(_ days: [SleepDay]) -> [SleepDay.From: [Slept]] {
    var best: [SleepDay.From: [Night: (length: TimeInterval, slept: Slept)]] = [:]
    // Making a calendar costs more than the rest, so each zone has one.
    var calendars: [String: Calendar] = [:]
    for day in days {
      let length = day.wake.timeIntervalSince(day.asleep)
      guard length >= shortest, length <= longest else { continue }
      if calendars[day.zone] == nil, let zone = TimeZone(identifier: day.zone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        calendars[day.zone] = calendar
      }
      guard let calendar = calendars[day.zone] else { continue }
      let night = Night(containing: day.asleep, in: calendar)
      if let other = best[day.from]?[night], other.length >= length { continue }
      let asleep = afterNoon(day.asleep, calendar)
      var wake = afterNoon(day.wake, calendar)
      if wake <= asleep { wake += 1440 }
      let slept = Slept(night: night, times: Clock(asleep: asleep, wake: wake), from: day.from)
      best[day.from, default: [:]][night] = (length, slept)
    }
    return best.mapValues { $0.values.map(\.slept).sorted { $0.night < $1.night } }
  }

  /// The nights before `tonight`, from one kind of record only: steps when there are too few of sleep
  /// lately.
  static func before(_ tonight: Night, in days: [SleepDay], calendar: Calendar) -> [Slept] {
    let all = all(days).mapValues { $0.filter { $0.night < tonight } }
    let sleep = all[.sleep] ?? []
    let steps = all[.steps] ?? []
    let since = tonight.adding(-lookingBack, in: calendar)
    let lately = sleep.filter { $0.night >= since }.count
    if lately >= sleepNights { return sleep }
    return steps.filter { $0.night >= since }.count > lately ? steps : sleep
  }

  private static func afterNoon(_ date: Date, _ calendar: Calendar) -> Int {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return ((parts.hour ?? 0) * 60 + (parts.minute ?? 0) + 720) % 1440
  }
}
