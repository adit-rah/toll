import Foundation
import Promises

/// A daytime lock while it's being made or changed, and what's wrong or worth knowing about it.
struct DayDraft: Equatable, Sendable {
  let id: UUID
  var name = ""
  var weekdays: Set<Int> = [2, 3, 4, 5, 6]
  var from = TimeOfDay(9, 0)
  var to = TimeOfDay(17, 0)
  var place: UUID?
  var on = true
  /// How many apps were chosen here, for a lock the lock itself doesn't list yet.
  var apps: Int?

  init(_ lock: DaytimeLock) {
    (id, name, weekdays) = (lock.id, lock.name, lock.weekdays)
    (from, to, place, on) = (lock.from, lock.to, lock.place, lock.on)
  }

  /// A new one. Its id comes from the moment it was started, so nothing here is left to chance.
  init(at now: Date) {
    let tick = UInt64(bitPattern: Int64(now.timeIntervalSince1970 * 1000))
    let part = { (place: Int) in UInt8(truncatingIfNeeded: tick >> (8 * place)) }
    id = UUID(
      uuid: (
        0x44, 0x41, 0x59, 0, 0, 0, 0x40, 0, 0x80, 0, part(5), part(4), part(3), part(2), part(1),
        part(0)
      ))
  }

  var lock: DaytimeLock {
    DaytimeLock(
      id: id, name: name.trimmingCharacters(in: .whitespaces), weekdays: weekdays, from: from,
      to: to, place: place, on: on)
  }

  var minutes: Int { (to.minutes - from.minutes + 1440) % 1440 }

  enum Problem: Equatable { case noName, noDays, tooShort, tooLong, noApps }

  /// Why the lock would refuse it, said before it's sent.
  var problem: Problem? {
    if lock.name.isEmpty { return .noName }
    if weekdays.isEmpty { return .noDays }
    if minutes == 0 || minutes > Numbers.longestLockMinutes { return .tooLong }
    return minutes < Numbers.shortestLockMinutes ? .tooShort : nil
  }

  /// iPhone times only so many sets of hours, so the lock keeps a few.
  func isOneTooMany(among others: [DaytimeLock]) -> Bool {
    guard on else { return false }
    let rest = others.filter { $0.id != id && $0.on }
    let hours = Set(rest.map { [$0.from, $0.to] } + [[from, to]])
    return hours.count > Numbers.daytimePatterns || rest.count >= Numbers.mostDaytimeLocks
  }
}

/// Stretches of a week, in minutes from Sunday's midnight.
enum WeekHours {
  private static let week = 7 * 1440

  static func of(_ weekdays: Set<Int>, from: TimeOfDay, to: TimeOfDay) -> [Range<Int>] {
    weekdays.flatMap { day in
      cut(start: (day - 1) * 1440 + from.minutes, length: (to.minutes - from.minutes + 1440) % 1440)
    }
  }

  /// The night's are kept by their evening, so a lock after midnight is on the day after.
  static func night(_ usual: UsualHours) -> [Range<Int>] {
    usual.byWeekday.flatMap { day, hours in
      let after = hours.lock.minutes < 720 ? 1440 : 0
      return cut(
        start: (day - 1) * 1440 + after + hours.lock.minutes,
        length: (hours.unlock.minutes - hours.lock.minutes + 1440) % 1440)
    }
  }

  private static func cut(start: Int, length: Int) -> [Range<Int>] {
    let begins = start % week
    let ends = begins + length
    return ends <= week ? [begins..<ends] : [begins..<week, 0..<(ends - week)]
  }

  static func meet(_ a: [Range<Int>], _ b: [Range<Int>]) -> Bool {
    a.contains { one in b.contains { one.overlaps($0) } }
  }
}

/// A lock that was deleted here, and when.
struct Deleted: Equatable, Sendable {
  let lock: DaytimeLock
  let at: Date

  /// "Undo" works until the next noon, or the next one deleted.
  func until(in calendar: Calendar) -> Date? {
    calendar.nextDate(
      after: at, matching: DateComponents(hour: 12, minute: 0), matchingPolicy: .nextTime)
  }
}
