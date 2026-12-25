import Foundation
import Promises

/// Locks for hours of the day, such as studying.
extension LockBook {
  /// The time of this lock that's due now.
  func due(_ lock: DaytimeLock, at now: Date, in calendar: Calendar) -> Span? {
    spans(of: lock, at: now, in: calendar)
      .first { $0.contains(now) && !isSkipped(lock.id, $0) && !isPaused($0, at: now) }
  }

  /// Its hours hold this moment, also when it was let go, skipped or paused.
  func begun(_ lock: DaytimeLock, at now: Date, in calendar: Calendar) -> Bool {
    spans(of: lock, at: now, in: calendar).contains { $0.contains(now) }
  }

  /// Around now: the last ones, and the ones to come.
  func spans(of lock: DaytimeLock, at now: Date, in calendar: Calendar) -> [Span] {
    guard lock.on else { return [] }
    let night = Night(containing: now, in: calendar)
    return [night.adding(-1, in: calendar), night, night.adding(1, in: calendar)]
      .compactMap { span(of: lock, startingIn: $0, in: calendar) }
  }

  /// The next time its hours begin, also when that time is skipped or paused.
  func nextStart(of lock: DaytimeLock, after now: Date, in calendar: Calendar) -> Date? {
    guard lock.on else { return nil }
    let night = Night(containing: now, in: calendar)
    return (-1...8).lazy
      .compactMap { span(of: lock, startingIn: night.adding($0, in: calendar), in: calendar)?.lock }
      .first { $0 > now }
  }

  /// A morning start belongs to the evening before it, as every moment does, but its weekday is the
  /// day it's on.
  private func span(of lock: DaytimeLock, startingIn night: Night, in calendar: Calendar) -> Span? {
    let day = lock.from.minutes < 720 ? night.adding(1, in: calendar) : night
    guard lock.weekdays.contains(day.weekday(in: calendar)) else { return nil }
    return night.span(lock: lock.from, unlock: lock.to, in: calendar)?.capped
  }

  private func isSkipped(_ id: UUID, _ span: Span) -> Bool {
    skippedToday.contains { $0.id == id && span.lock < $0.until }
  }

  /// A pause is for every lock. One that began during it stays off until its next day.
  private func isPaused(_ span: Span, at now: Date) -> Bool {
    pause?.covers(now) == true || pauseEnded.map { span.lock < $0 } ?? false
  }

  func isOn(_ id: UUID) -> Bool { daytimeOn.contains { $0.id == id } }
}

extension DaytimeLock {
  struct Hours: Hashable {
    var from: TimeOfDay
    var to: TimeOfDay
  }
  var hours: Hours { Hours(from: from, to: to) }
}
