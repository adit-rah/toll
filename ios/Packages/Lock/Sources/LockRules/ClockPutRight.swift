import Foundation
import Promises

/// What time used up: locks that ended, choices about one night and pauses that ran out. When the clock is
/// put right after running ahead, they may be about a lock that's still to come.
struct Past: Codable, Equatable, Sendable {
  var ended: [Ended] = []
  var choices: [Tonight] = []
  var pauses: [Pause] = []

  static func adding<T: Equatable>(_ one: T, to all: [T]) -> [T] {
    all.last == one ? all : (all + [one]).suffix(LockNumbers.pastKept)
  }
}

extension LockBook {
  /// The clock went back since the last look. After a small step everything holds as it is: what's over
  /// or was chosen a moment ago is about the same locks, and the next lock is further off than that.
  /// After a longer one the clock had run ahead, and nothing may wait for a date that was wrong. What was
  /// used up there comes back for the lock it was about. A choice made there holds only if it's for the
  /// next lock: nobody can tell which other night they meant.
  mutating func clockWentBack(by seconds: TimeInterval, at now: Date, in calendar: Calendar) {
    if let until = freeUntil, until > now { freeUntil = nil }
    setUpAt = setUpAt.map { min($0, now) }
    // An unlock that was used stays used, this week.
    counted = counted.map { min($0, now) }
    countedByDay = countedByDay.map { min($0, now) }
    // They're still where they were.
    for index in seen.indices { seen[index].at = min(seen[index].at, now) }
    timers.forgetTheFuture(at: now)
    // A pause starts when nothing is locked any more.
    let free = max(lastUnlock ?? now, now)
    if let from = pause?.from, from > free { pause?.from = free }
    if seconds > LockNumbers.clockStep {
      putRight(at: now, in: calendar)
    } else {
      keepWhatWasOver(at: now + seconds, now, in: calendar)
    }
  }

  /// The clock was set forward, that began a lock, and now it's put right. By the right clock that lock is
  /// either still to come, and then it ends, or on, and then it has the end they chose. What a tap began
  /// stays, and so does a lock that began before the clock was wrong.
  mutating func endWhatOnlyTheWrongClockBegan(at now: Date, in calendar: Calendar) {
    let ahead = clock?.ahead ?? 0
    guard abs(ahead) <= LockNumbers.nearlyRight else { return }
    func isWrong(_ then: TimeInterval?) -> Bool { then ?? 0 > LockNumbers.clockStep }
    if let on = night, on.from == nil, isWrong(on.ahead) {
      // What they chose for this night was about the right clock. It has moved with the lock since.
      if let one = tonight, one.night == on.night {
        tonight?.span = one.span.moved(by: (on.ahead ?? 0) - ahead)
      }
      if let due = due(at: now, in: calendar) {
        night?.span = due.span
        // From here on it's one that the right clock began.
        night?.ahead = nil
        note?.planned = due.span
        if tonight?.night == on.night { tonight?.span = due.span }
      } else {
        night = nil
        note = nil
      }
    }
    daytimeOn = daytimeOn.compactMap { on in
      guard isWrong(on.ahead) else { return on }
      return daytime.first { $0.id == on.id }.flatMap { due($0, at: now, in: calendar) }
        .map { DaytimeLockOn(id: on.id, span: $0, isAway: on.isAway) }
    }
  }

  /// Hours that had ended by the last look don't come twice. Nobody may have written that down: they
  /// were saved after their end, or the phone lay unused.
  private mutating func keepWhatWasOver(at last: Date, _ now: Date, in calendar: Calendar) {
    func wasOver(_ span: Span) -> Bool { span.unlock > now && span.unlock <= last }
    for lock in daytime {
      for span in spans(of: lock, at: now, in: calendar) where wasOver(span) {
        skippedToday.append(SkippedToday(id: lock.id, until: span.unlock))
      }
    }
    let today = Night(containing: now, in: calendar)
    for night in [today.adding(-1, in: calendar), today] where self.night?.night != night {
      if let span = plannedSpan(night, in: calendar), wasOver(span), !isOver(span) {
        ended = Ended(night: night, at: span.unlock)
      }
    }
  }

  private mutating func putRight(at now: Date, in calendar: Calendar) {
    let today = Night(containing: now, in: calendar)
    if let on = night, on.night > today {
      let real = min(today, Night(containing: on.span.lock, in: calendar))
      night?.night = real
      if note?.night == on.night { note?.night = real }
      if tonight?.night == on.night { tonight?.night = real }
    }
    if let note, note.night > today { self.note = nil }
    putEndsRight(at: now, today, in: calendar)
    putPauseRight(at: now, in: calendar)
    putChoiceRight(at: now, in: calendar)
    putNightsRight(at: now, today, in: calendar)
  }

  /// What had ended before the clock ran ahead still has, and so has a lock that was on all along.
  private mutating func putEndsRight(at now: Date, _ today: Night, in calendar: Calendar) {
    past.ended.removeAll { $0.at > now }
    if let last = ended, last.at > now {
      ended =
        begun(at: now, in: calendar)?.night == last.night
        ? Ended(night: last.night, at: now) : past.ended.last
    } else if let last = ended, last.night > today {
      ended?.night = today.adding(-1, in: calendar)
    }
    pauseEnded = pauseEnded.map { min($0, now) }

    // Only a skip is about a moment to come, and never past midnight.
    let midnight =
      calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
    skippedToday = skippedToday.compactMap { one in
      if one.until <= (one.isAsked == true ? midnight : now) { return one }
      let hasBegun =
        daytime.first { $0.id == one.id }.map { begun($0, at: now, in: calendar) } ?? false
      return hasBegun ? SkippedToday(id: one.id, until: now) : nil
    }
  }

  private mutating func putPauseRight(at now: Date, in calendar: Calendar) {
    past.pauses.removeAll { $0.at > now }
    guard var one = pause else {
      pause = past.pauses.last { $0.until.map { $0 > now } ?? true }
      return
    }
    guard one.at > now else { return }
    // As long as it was chosen for, in whole days: "until Sunday at 9" stays 9 o'clock.
    let days = Int((one.at.timeIntervalSince(now) / 86_400).rounded())
    one.until = one.until.map { calendar.date(byAdding: .day, value: -days, to: $0) ?? $0 }
    one.at = now
    pause = one
  }

  /// A choice made there counts for the next lock. The next one after that isn't what they chose.
  private mutating func putChoiceRight(at now: Date, in calendar: Calendar) {
    past.choices.removeAll { $0.at > now }
    if var one = tonight, one.at > now, one.night != night?.night {
      let isLater = pause.map { one.at > $0.at } ?? true
      tonight = nil
      if let next = target(at: now, in: calendar), one.night <= next.night {
        // One made there after a pause still wins over it.
        one.at = isLater ? now : now - 1
        tonight = one
      }
    }
    guard tonight == nil else { return }
    tonight = past.choices.last { $0.span.lock > now || $0.isSkipped && $0.span.unlock > now }
  }

  /// A night that isn't over hasn't been told yet, whatever was written down about it there.
  private mutating func putNightsRight(at now: Date, _ today: Night, in calendar: Calendar) {
    let isToCome = [today.adding(-1, in: calendar), today].first { night in
      night != ended?.night && plannedSpan(night, in: calendar).map { $0.unlock > now } ?? false
    }
    let first = night?.night ?? isToCome ?? today.adding(1, in: calendar)
    guard let last = recorded, last >= first else { return }
    if note == nil, nights.last(where: { $0.night == first })?.whyNotDue == .notSetUp {
      note = NightNote(night: first, whyNotDue: .notSetUp)
    }
    nights.removeAll { $0.night >= first }
    recorded = first.adding(-1, in: calendar)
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
