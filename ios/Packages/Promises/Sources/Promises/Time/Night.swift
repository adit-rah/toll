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
    let zone = calendar.timeZone
    let local = Int(date.timeIntervalSince1970.rounded(.down)) + zone.secondsFromGMT(for: date)
    let whole = Self.floorDivide(local, 86_400)
    if (Self.firstDay...Self.lastDay).contains(whole) {
      self = Night(days: (local - whole * 86_400) / 3600 < 12 ? whole - 1 : whole)
      return
    }
    let calendar = calendar.counting
    let parts = calendar.dateComponents([.year, .month, .day, .hour], from: date)
    let today = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    self = (parts.hour ?? 12) < 12 ? today.adding(-1, in: calendar) : today
  }

  public static func < (a: Self, b: Self) -> Bool {
    (a.year, a.month, a.day) < (b.year, b.month, b.day)
  }

  /// When a clock time falls in this night: 11:10 pm is that evening, 7:00 am the next morning.
  /// A time the clocks skip is the first moment after the gap, and one they repeat is the first.
  public func date(at time: TimeOfDay, in calendar: Calendar) -> Date? {
    (time.minutes < 720 ? adding(1, in: calendar) : self).moment(time, in: calendar)
  }

  /// A clock time on this night's own calendar day.
  private func moment(_ time: TimeOfDay, in calendar: Calendar) -> Date? {
    guard let days else { return momentByCalendar(time, in: calendar) }
    return Self.instant(
      local: days * 86_400 + time.minutes * 60, in: calendar.timeZone)
  }

  /// The moment a clock reads this time in a zone. A time the clocks repeat is the first of them; one
  /// they skip is the moment the clocks jump. Asked of the zone's own offsets, not of `Calendar`.
  private static func instant(local: Int, in zone: TimeZone) -> Date? {
    func offset(_ seconds: Int) -> Int {
      zone.secondsFromGMT(for: Date(timeIntervalSince1970: Double(seconds)))
    }
    let tries = [local - offset(local - 86_400), local - offset(local + 86_400)]
    if let found = tries.filter({ offset($0) == local - $0 }).min() {
      return Date(timeIntervalSince1970: Double(found))
    }
    return zone.nextDaylightSavingTimeTransition(
      after: Date(timeIntervalSince1970: Double(tries.min() ?? local) - 1))
  }

  private static func floorDivide(_ a: Int, _ b: Int) -> Int {
    let q = a / b
    return a % b < 0 ? q - 1 : q
  }

  /// For nights the day count can't hold.
  private func momentByCalendar(_ time: TimeOfDay, in calendar: Calendar) -> Date? {
    let calendar = calendar.counting
    let asked = calendar.date(
      from: DateComponents(
        year: year, month: month, day: day, hour: time.hour, minute: time.minute))
    guard let asked else { return nil }
    let got = calendar.dateComponents([.hour, .minute], from: asked)
    if got.hour == time.hour, got.minute == time.minute { return asked }
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    else { return nil }
    // Asked of the time zone: `nextDate` goes a day too far where the clocks move by half an hour.
    return calendar.timeZone.nextDaylightSavingTimeTransition(
      after: calendar.startOfDay(for: noon).addingTimeInterval(-1))
  }

  /// This night's lock, from a lock time to the first unlock time after it. Someone who sleeps 9 am to
  /// 4 pm has a lock that runs past noon, so the unlock isn't simply this night's 4 pm. By the clock,
  /// not by adding hours: a night with a clock change is an hour longer or shorter. Nil when all of it
  /// falls in an hour the clocks skip: both ends are then one moment, and the next such unlock time is
  /// a day too far.
  public func span(lock: TimeOfDay, unlock: TimeOfDay, in calendar: Calendar) -> Span? {
    guard let start = date(at: lock, in: calendar) else { return nil }
    let first = [0, 1, 2].lazy.compactMap { day -> Date? in
      Night(containing: start, in: calendar).adding(day, in: calendar).moment(unlock, in: calendar)
    }.first { $0 > start }
    guard let end = first else { return nil }
    let byTheClock = (unlock.minutes - lock.minutes + 1440) % 1440
    let zone = calendar.timeZone
    let added = max(0, zone.secondsFromGMT(for: start) - zone.secondsFromGMT(for: end))
    let longest = (byTheClock == 0 ? 1440 : byTheClock) * 60 + added
    return end.timeIntervalSince(start) > Double(longest) ? nil : Span(lock: start, unlock: end)
  }

  public func adding(_ nights: Int, in calendar: Calendar) -> Self {
    if let days, abs(nights) < 100_000 { return Night(days: days + nights) }
    let calendar = calendar.counting
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
      let moved = calendar.date(byAdding: .day, value: nights, to: noon)
    else { return self }
    let parts = calendar.dateComponents([.year, .month, .day], from: moved)
    return Night(year: parts.year ?? year, month: parts.month ?? month, day: parts.day ?? day)
  }

  /// The weekday its evening is on: 1 is Sunday, as in `Calendar`.
  public func weekday(in calendar: Calendar) -> Int {
    // Day 0 is January 1, 1970, a Thursday.
    if let days { return ((days + 4) % 7 + 7) % 7 + 1 }
    let calendar = calendar.counting
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    else { return 1 }
    return calendar.component(.weekday, from: noon)
  }

  /// Friday and Saturday nights, the ones with a free morning after them.
  public func isWeekend(in calendar: Calendar) -> Bool { [6, 7].contains(weekday(in: calendar)) }
}

/// A night as a number of days, without asking `Calendar`: the rules count nights thousands of times, and
/// each question is slow. Counted from March, so a leap day is its year's last.
extension Night {
  private static let daysIn400Years = 146_097
  /// January 1, 1600 and December 31, 9999, as days since 1970: the nights `days` holds.
  private static let firstDay = -135_140
  private static let lastDay = 2_932_896
  /// From March 1 of the year 0 to January 1, 1970.
  private static let to1970 = 719_468

  /// Days since January 1, 1970. Nil for what no phone would write, such as month 13 in a damaged file.
  private var days: Int? {
    guard (1600...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else {
      return nil
    }
    let years = month > 2 ? year : year - 1
    let months = month > 2 ? month - 3 : month + 9
    return years * 365 + years / 4 - years / 100 + years / 400
      + (153 * months + 2) / 5 + day - 1 - Self.to1970
  }

  private init(days: Int) {
    let all = days + Self.to1970
    let left = all % Self.daysIn400Years
    let years = (left - left / 1460 + left / 36_524 - left / 146_096) / 365
    let day = left - (365 * years + years / 4 - years / 100)
    let months = (5 * day + 2) / 153
    self.init(
      year: all / Self.daysIn400Years * 400 + years + (months < 10 ? 0 : 1),
      month: months < 10 ? months + 3 : months - 9, day: day - (153 * months + 2) / 5 + 1)
  }
}

extension Calendar {
  /// Nights are named by the same year, month and day on every phone, so a saved night, or one in a
  /// friend's note, means the same evening to a phone set to the Buddhist or Japanese calendar.
  fileprivate var counting: Calendar {
    if identifier == .gregorian { return self }
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = timeZone
    return gregorian
  }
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
