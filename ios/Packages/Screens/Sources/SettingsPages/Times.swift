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

  /// The next alarm, if iPhone will really ring it.
  var alarm: TimeOfDay? {
    guard allowed[.alarms] == true else { return nil }
    let moment = tonight?.lines.first { $0.line.kind == .alarm && $0.at > now }
    return moment?.line.time ?? plan?.line(.alarm)?.time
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
