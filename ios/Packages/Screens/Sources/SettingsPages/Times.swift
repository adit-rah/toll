import Foundation
import Promises
import Words

extension String {
  var phrase: Phrase { Phrase(self) }
}

extension Snapshot {
  func clock(_ date: Date) -> String { Format.time(date, in: calendar) }

  /// The night the lock that's on now belongs to.
  private var lockedNight: Night? {
    lock.isNight ? lock.span.map { Night(containing: $0.lock, in: calendar) } : nil
  }

  private func usualSpan(_ night: Night) -> Span? {
    usual?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
  }

  /// The first night a pause made now would leave unlocked. Never the one that's on.
  var firstNightPaused: Night {
    if let lockedNight { return lockedNight.adding(1, in: calendar) }
    if let span = usualSpan(night), span.unlock <= now { return night.adding(1, in: calendar) }
    return night
  }

  /// When a week's pause ends: as the last of its nights does, so nobody's apps lock halfway through
  /// the time they sleep.
  var endOfWeeksPause: Date? {
    let last = firstNightPaused.adding(Numbers.pauseNights - 1, in: calendar)
    let noon = last.adding(1, in: calendar).date(at: TimeOfDay(12), in: calendar)
    return usualSpan(last)?.unlock ?? noon
  }

  /// Whether the next lock is this evening's. "Tonight only" skips the next one, whichever that is.
  var locksThisEvening: Bool {
    lock.span.map {
      Night(containing: $0.lock, in: calendar) <= Night(evening: now, calendar)
    } == true
  }

  /// Whether apps would lock the moment the pause is lifted, as they do inside a lock's hours. With
  /// under 15 minutes left the lock leaves them open.
  var locksOnceTurnedOn: Bool {
    guard let pause, !pause.waits else { return false }
    // One the lock has written down is over, such as when they got up early.
    let spans = [night.adding(-1, in: calendar), night]
      .filter { night in !nights.contains { $0.night == night } }.compactMap(usualSpan)
    return spans.contains { $0.contains(now) && $0.unlock.timeIntervalSince(now) >= 900 }
      || daytimeToday.contains { $0.isOn(at: clockTime) }
  }

  /// The daytime locks that are on now or still to come today. Skipping the night leaves them.
  var daytimeToday: [DaytimeLock] {
    let today = calendar.component(.weekday, from: now)
    guard lock.outlook.willLock else { return [] }
    return daytime.filter {
      $0.on && $0.weekdays.contains(today) && ($0.to > clockTime || $0.to <= $0.from)
    }
  }

  private var clockTime: TimeOfDay {
    TimeOfDay(calendar.component(.hour, from: now), calendar.component(.minute, from: now))
  }

  /// The reminder's time, when the plan's lock time is the one the lock has.
  var reminder: TimeOfDay? {
    guard lock.outlook.willLock, let span = lock.span, let locks = plan?.line(.lock)?.time,
      clock(span.lock) == Format.time(locks)
    else { return nil }
    return plan?.line(.reminder)?.time.flatMap { sayable($0) ? $0 : nil }
  }

  /// The next alarm iPhone itself listed, and never one that's only wanted.
  var alarm: TimeOfDay? {
    guard allowed[.alarms] == true, let next = known(.alarmsHeld)?.rings.first(where: { $0 > now })
    else { return nil }
    return TimeOfDay(
      calendar.component(.hour, from: next), calendar.component(.minute, from: next))
  }

  /// "7:00 am", or nothing at night for a time that isn't the lock's own.
  func sayable(_ time: TimeOfDay) -> Bool {
    guard lock.isNight else { return true }
    guard let span = lock.span else { return false }
    return [span.lock, span.unlock].contains { clock($0) == Format.time(time) }
  }

  /// Since when something has been going on.
  func since(_ situation: Situation) -> Date? {
    let last = planHistory.first {
      if case .situation(situation, _) = $0.what { true } else { false }
    }
    guard case .situation(_, true) = last?.what else { return nil }
    return last?.at
  }
}

extension DaytimeLock {
  fileprivate func isOn(at time: TimeOfDay) -> Bool {
    from < to ? from <= time && time < to : time >= from || time < to
  }
}
