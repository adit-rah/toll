import Foundation
import Promises

/// The clock ran ahead and was put right, so some of what's written down has yet to happen. Nothing may
/// wait for it: a lock, a night or a choice would stay away until that wrong date comes.
extension LockBook {
  /// After the locks that are on were moved by as much as the clock was.
  mutating func forgetTheFuture(at now: Date, in calendar: Calendar) {
    let today = Night(containing: now, in: calendar)
    putNightsRight(at: now, today, in: calendar)
    forgetChoices(at: now, today, in: calendar)

    if let last = ended, last.at > now { ended = nil }
    if let free = freeUntil, free > now { freeUntil = nil }
    if let over = pauseEnded, over > now { pauseEnded = nil }
    setUpAt = setUpAt.map { min($0, now) }
    // An unlock that was used stays used, this week.
    counted = counted.map { min($0, now) }
    countedByDay = countedByDay.map { min($0, now) }
    for index in seen.indices { seen[index].at = min(seen[index].at, now) }
    timers.forgetTheFuture(at: now)
  }

  /// The night that's on is the one it began in, and those that never were aren't told.
  private mutating func putNightsRight(at now: Date, _ today: Night, in calendar: Calendar) {
    if let on = night, on.night > today {
      let real = min(today, Night(containing: on.span.lock, in: calendar))
      night?.night = real
      if note?.night == on.night { note?.night = real }
      if tonight?.night == on.night { tonight?.night = real }
    }
    if let last = ended, last.night > today {
      ended?.night = today.adding(-1, in: calendar)
    }
    if let note, note.night > today { self.note = nil }
    guard let last = recorded, last > today else { return }
    nights.removeAll { night in
      night.night > today
        || night.night == today && night.planned.map { $0.unlock > now } ?? true
    }
    recorded = today.adding(-1, in: calendar)
  }

  private mutating func forgetChoices(at now: Date, _ today: Night, in calendar: Calendar) {
    // Only a skip is ever about a moment to come, and never past midnight.
    let midnight =
      calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
    skippedToday.removeAll { $0.until > ($0.isAsked == true ? midnight : now) }

    if let one = tonight, one.night != night?.night, one.at > now {
      tonight = nil
      // Still about the next lock, it counts. The next one after that isn't what they chose.
      if let next = target(at: now, in: calendar), one.night <= next.night { tonight = one }
      tonight?.at = now
    }
    guard var one = pause else { return }
    // As long as it was chosen for, in whole days: "until Sunday at 9" stays 9 o'clock.
    let days = Int((max(0, one.at.timeIntervalSince(now)) / 86_400).rounded())
    one.until = one.until.map { calendar.date(byAdding: .day, value: -days, to: $0) ?? $0 }
    one.at = min(one.at, now)
    // It starts when nothing is locked any more.
    one.from = min(one.from, max(lastUnlock ?? now, now))
    pause = one
  }
}

extension TimerBook {
  mutating func forgetTheFuture(at now: Date) {
    doubts = doubts.filter { $0.value <= now }
    for index in running.indices {
      running[index].since = min(running[index].since, now)
      if let heard = running[index].heard, heard > now { running[index].heard = nil }
    }
  }
}
