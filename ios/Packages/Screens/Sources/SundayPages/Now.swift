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
    now.facts.value(.twelveWeeks, at: now.now).flatMap { $0.change == .shorter ? nil : $0 }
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
      calendar: now.calendar)
  }

  var planChanged: Bool {
    night.map { Week.planChanged(now.planHistory, before: $0, calendar: now.calendar) } ?? false
  }

  var asksAwake: Bool {
    now.facts.value(.planAsks, at: now.now)?.contains(.awakeLonger) == true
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

  /// The lock time tonight, or the next one there is.
  var lockTime: TimeOfDay? {
    now.plan?.line(.lock)?.time
      ?? now.lock.span.map { now.timeOfDay($0.lock) }
      ?? now.usual?.byWeekday[now.night.weekday(in: now.calendar)]?.lock
  }

  /// Whether the next lock of those times is still tonight's.
  var fromTonight: Bool {
    guard !now.lock.isNight, let lock = lockTime,
      let at = now.night.date(at: lock, in: now.calendar)
    else { return false }
    return at > now.now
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
