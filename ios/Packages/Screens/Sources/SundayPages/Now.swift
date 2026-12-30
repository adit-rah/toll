import Foundation
import PlanEngine
import Promises
import Words

/// What Sunday's pages read from one moment.
struct Looking {
  let now: Snapshot
  let night: Night?
  let kept: SundayKept

  init(_ now: Snapshot) {
    self.now = now
    night = Week.review(at: now.now, in: now.calendar)
    kept = now.sundayKept
  }

  /// They've been told that questions or suggestions stop for now, so these pages keep to what the
  /// lock did.
  var quiet: Bool {
    !now.situation.isDisjoint(with: [.justTheLock, .newBaby, .hardTime, .ill, .away, .ramadan])
  }

  var ready: Bool { night.map { Week.isReady(now.past, review: $0) } ?? false }
  var reviewed: Night? { now.facts.value(.lastReview, at: now.now) }
  var first: Bool { reviewed == nil }

  var week: Week? {
    night.map {
      Week(
        now.past, wakes: now.facts.value(.recentWakeUps, at: now.now) ?? [],
        usualWake: now.facts.value(.awake, at: now.now), review: $0, calendar: now.calendar)
    }
  }

  var asksAfternoons: Bool { now.facts.value(.asksAfternoons, at: now.now) == true }

  /// Week 12's answer, when there is one to say. Less sleep is not said here.
  var twelveWeeks: TwelveWeeks? {
    now.facts.value(.twelveWeeks, at: now.now)?.sayable
  }

  var fourWeeks: Month {
    stretch(Month.fourWeeks(before: now.night, calendar: now.calendar))
  }

  /// The last month that is over, if enough of it was written down.
  var month: Month? {
    let month = stretch(Month.last(before: now.night, calendar: now.calendar))
    return month.isEnough ? month : nil
  }

  var monthName: String? {
    Month.last(before: now.night, calendar: now.calendar).first.map {
      Format.month(now.date(of: $0), in: now.calendar)
    }
  }

  private func stretch(_ nights: [Night]) -> Month {
    Month(
      now.past, nights: nights, ill: now.facts.value(.illNights, at: now.now) ?? [],
      zoneChanged: now.facts.value(.lastZoneChange, at: now.now), calendar: now.calendar)
  }

  var planChanged: Bool {
    night.map { Week.planChanged(now.planHistory, before: $0, calendar: now.calendar) } ?? false
  }

  var asksAwake: Bool {
    now.facts.value(.planAsks, at: now.now)?.contains(.awakeLonger) == true
  }

  /// Asked here from Friday to Sunday, when the review is due within two days. The rest of the week
  /// it's home's to ask.
  var asksUnlocks: Bool {
    let weekday = now.night.weekday(in: now.calendar)
    return [6, 7, 1].contains(weekday)
      && now.facts.value(.planAsks, at: now.now)?.contains(.unlockedOften) == true
  }

  var freeWeek: FreeWeek? {
    night.flatMap {
      FreeWeek(
        now.facts.value(.freeMinutes, at: now.now) ?? [], review: $0, calendar: now.calendar)
    }
  }

  /// A second yes has stopped earlier nights, and "just the lock" hasn't had its answer.
  var offersJustTheLock: Bool {
    now.facts.value(.earlierStopped, at: now.now) == true && !kept.justTheLockAsked
      && !now.situation.contains(.justTheLock)
  }

  /// A change that lasts. One night's is asked about where that night is.
  var change: PlanOffer? {
    now.offer.flatMap { $0.change.isTonightOnly ? nil : $0 }
  }

  var everyNightAlike: Bool {
    Set(now.usual?.byWeekday.values.map(\.lock) ?? []).count <= 1
  }

  /// The lock on a usual night, which is what a change moves.
  var usualLock: TimeOfDay? {
    now.plan?.line(.lock)?.time
      ?? now.usual?.byWeekday[now.night.weekday(in: now.calendar)]?.lock
  }

  /// From when a time that was just chosen holds.
  enum From: Equatable {
    case tonight, tomorrow
    case day(Night)
  }

  /// The lock still to come this evening. The lock says when that is: a weekend has its own time,
  /// and tonight's may have been moved, skipped or paused.
  private var tonightSpan: Span? {
    guard !now.lock.isNight, now.lock.state == .open, let span = now.lock.span,
      span.lock > now.now, Night(containing: span.lock, in: now.calendar) == now.night
    else { return nil }
    return span
  }

  /// Whether a new usual time would still be tonight's. Not once it has gone by, and not where
  /// tonight already has a time of its own.
  func holdsTonight(_ time: TimeOfDay) -> Bool {
    guard tonightSpan != nil, now.lock.tonight == nil,
      let at = now.night.date(at: time, in: now.calendar)
    else { return false }
    return at > now.now
  }

  /// The next lock that's really coming, and when. Nil when none can be promised.
  var nextLock: (time: TimeOfDay, from: From)? {
    let found = setLock
    switch now.lock.state {
    case .notSetUp, .broken, .away, .paused(_, nil): return nil
    // Tonight's isn't coming, so only a later day's can be said.
    case .skipped, .paused: return found?.from == .tonight ? nil : found
    default: return found
    }
  }

  private var setLock: (time: TimeOfDay, from: From)? {
    // Before noon the night is still yesterday's, and "tonight" is the evening to come.
    let morning = now.calendar.component(.hour, from: now.now) < 12
    let evening = morning ? now.night.adding(1, in: now.calendar) : now.night
    let tomorrow = now.night.adding(1, in: now.calendar)
    func usual(_ night: Night) -> TimeOfDay? {
      now.usual?.byWeekday[night.weekday(in: now.calendar)]?.lock
    }
    if let span = tonightSpan {
      // Tonight kept its old time because the new one had already gone by.
      if now.lock.tonight == .planned, let new = usual(now.night),
        let at = now.night.date(at: new, in: now.calendar), at <= now.now,
        let next = usual(tomorrow)
      {
        return (next, .tomorrow)
      }
      return (now.timeOfDay(span.lock), .tonight)
    }
    guard let span = now.lock.span else { return nil }
    let night = Night(containing: span.lock, in: now.calendar)
    let from: From =
      night == evening && span.lock > now.now
      ? .tonight : night <= evening.adding(1, in: now.calendar) ? .tomorrow : .day(night)
    return (now.timeOfDay(span.lock), from)
  }
}

extension Snapshot {
  func timeOfDay(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }

  func date(of night: Night) -> Date {
    night.date(at: TimeOfDay(12), in: calendar) ?? now
  }
}
