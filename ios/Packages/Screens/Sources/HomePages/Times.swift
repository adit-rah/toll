import Alarm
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

  /// The night the lock's answer is about, or tonight when it names none.
  var lockNight: Night {
    lock.span.map { Night(containing: $0.lock, in: calendar) } ?? night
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

  /// Only what iPhone lists: the plan's wake time alone is no promise that anything rings.
  func ring(after night: Night) -> Date? {
    guard case .rings(let at) = alarmMornings?.first(where: { $0.night == night })?.answer,
      at > now
    else { return nil }
    return at
  }

  /// Whole minutes, the one that's going on counted in.
  func minutes(until date: Date) -> Int {
    max(1, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
  }

  var isFreeTime: Bool { freeTime.map { $0.start <= now && now < $0.end } ?? false }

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
    guard TimeOfDay(hour(of: start)).isInDay else { return false }
    let own = hours(of: Night(containing: start, in: calendar))
    return !(own.map { $0.lock.isInDay } ?? false)
  }

  /// For a lock made early: when apps would lock again if it were ended. Only the lock knows.
  var locksAgainIfEnded: Date? {
    guard case .locked(let locked) = lock.state, let again = locked.locksAgain, again > now else {
      return nil
    }
    return again
  }

  /// Whether tonight's lock can still be moved or skipped, so that page has something to choose.
  var canLockLater: Bool {
    guard lock.state == .open, lock.outlook.willLock else { return false }
    return TonightSheets.laterWindow(self).map { after(.lockLater($0.lowerBound)) != nil } == true
      || after(.skipTonight) != nil
  }
}
