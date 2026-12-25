import Foundation

/// One night, named by the evening it starts: noon to noon. 12:30 am on Saturday is Friday's night.
public struct Night: Hashable, Comparable, Codable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init(year: Int, month: Int, day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }

  /// The night a moment belongs to, by the clock of the place it's in. Read from the clock's hour and
  /// not by taking 12 hours off, because the days the clocks change have 23 or 25.
  public init(containing date: Date, in calendar: Calendar) {
    let parts = calendar.dateComponents([.year, .month, .day, .hour], from: date)
    let today = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    self = (parts.hour ?? 12) < 12 ? today.adding(-1, in: calendar) : today
  }

  public static func < (a: Self, b: Self) -> Bool {
    (a.year, a.month, a.day) < (b.year, b.month, b.day)
  }

  /// When a clock time falls in this night: 11:10 pm is that evening, 7:00 am the next morning.
  /// A time the clocks skip becomes a real one close to it, in the same night.
  public func date(at time: TimeOfDay, in calendar: Calendar) -> Date? {
    let day = time.minutes < 720 ? adding(1, in: calendar) : self
    return calendar.date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute))
  }

  /// This night's lock, from a lock time to the first unlock time after it. Someone who sleeps 9 am to
  /// 4 pm has a lock that runs past noon, so the unlock isn't simply this night's 4 pm. By the clock,
  /// not by adding hours: a night with a clock change is an hour longer or shorter.
  public func span(lock: TimeOfDay, unlock: TimeOfDay, in calendar: Calendar) -> Span? {
    guard let start = date(at: lock, in: calendar) else { return nil }
    let first = [0, 1, 2].lazy.compactMap { day -> Date? in
      let at = Night(containing: start, in: calendar).adding(day, in: calendar)
      return calendar.date(
        from: DateComponents(
          year: at.year, month: at.month, day: at.day, hour: unlock.hour, minute: unlock.minute))
    }.first { $0 > start }
    return first.map { Span(lock: start, unlock: $0) }
  }

  public func adding(_ nights: Int, in calendar: Calendar) -> Self {
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
      let moved = calendar.date(byAdding: .day, value: nights, to: noon)
    else { return self }
    let parts = calendar.dateComponents([.year, .month, .day], from: moved)
    return Night(year: parts.year ?? year, month: parts.month ?? month, day: parts.day ?? day)
  }

  /// The weekday its evening is on: 1 is Sunday, as in `Calendar`.
  public func weekday(in calendar: Calendar) -> Int {
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    else { return 1 }
    return calendar.component(.weekday, from: noon)
  }

  /// Friday and Saturday nights, the ones with a free morning after them.
  public func isWeekend(in calendar: Calendar) -> Bool { [6, 7].contains(weekday(in: calendar)) }
}

/// From when apps lock to when they unlock, as real moments.
public struct Span: Hashable, Codable, Sendable {
  public let lock: Date
  public let unlock: Date

  public init(lock: Date, unlock: Date) {
    self.lock = lock
    self.unlock = unlock
  }

  public func contains(_ date: Date) -> Bool { lock <= date && date < unlock }
  public var minutes: Int { Int(unlock.timeIntervalSince(lock) / 60) }
}
