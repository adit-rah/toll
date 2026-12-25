import Foundation
import Promises
import Words

extension Snapshot {
  func clock(_ date: Date) -> String { Format.time(date, in: calendar) }

  func hour(of date: Date) -> Int { calendar.component(.hour, from: date) }

  /// A clock hour on the date of `day`.
  func onDate(of day: Date, hour: Int) -> Date? {
    calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
  }

  func hours(of night: Night) -> UsualHours.Hours? {
    usual?.byWeekday[night.weekday(in: calendar)]
  }

  /// When a night would lock with nothing changed. Only for what the lock's answer doesn't carry:
  /// the time behind an early, later or skipped night.
  func usualLock(of night: Night) -> Date? {
    hours(of: night).flatMap { night.date(at: $0.lock, in: calendar) }
  }

  /// The first night after `night` that has a lock.
  func nextUsualLock(after night: Night) -> Date? {
    (1...7).lazy.compactMap { usualLock(of: night.adding($0, in: calendar)) }.first
  }

  /// "Today", "tomorrow" or a weekday.
  func day(_ date: Date) -> String { Format.day(date, now: now, in: calendar) }

  func moment(_ kind: PlanLineKind) -> Tonight.Moment? {
    tonight?.lines.first { $0.line.kind == kind }
  }

  /// Whether a lock made now would be worth offering: not so early that it takes the whole day.
  var mayLockNow: Bool {
    guard let span = lock.span else { return false }
    switch lock.state {
    case .due: return true
    case .open, .away:
      return span.lock.timeIntervalSince(now) <= Numbers.earliestLockSeconds
        && span.unlock.timeIntervalSince(now) <= Numbers.longestLockSeconds
    default: return false
    }
  }

  /// A lock that starts in the daytime, for someone whose usual one doesn't.
  func asksAboutDaySleep(lockingAt start: Date) -> Bool {
    guard Numbers.dayLockHours.contains(hour(of: start)) else { return false }
    let own = hours(of: Night(containing: start, in: calendar))
    return !(own.map { Numbers.dayLockHours.contains($0.lock.hour) } ?? false)
  }

  /// The usual time behind a lock someone made early, while that time is still to come.
  var usualAfterEarlyLock: Date? {
    guard case .locked(let locked) = lock.state, locked.early,
      let usual = usualLock(of: night), usual > now
    else { return nil }
    return usual
  }
}
