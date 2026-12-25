import Foundation
import Promises

extension Planner {
  /// The sentences for an offer. The app's name is the caller's, since it's written in one place.
  public func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    read(at: now) { PlanWords.offer(offer.change, $0.context(name: name, for: offer.change)) }
  }
}

extension Moment {
  func context(name: String, for change: PlanChange) -> OfferContext {
    let lock = (weeknight ?? proposed?.byWeekday[1])?.lock ?? TimeOfDay(23)
    var context = OfferContext(name: name, lock: lock, calendar: calendar)
    context.wantsMore = state.answers.wantsMore == true
    context.alarm = state.answers.alarm == true && !state.removed.contains(.alarm)
    context.alarmAt = state.own[PlanLineKind.alarm.rawValue]?.time
    if mayUseSleepTimes { context.asleep = asleep(over: Numbers.shortWindow) }
    if let week = usual.week, let weekend = usual.weekend {
      context.weekendLater = week.asleep.minutes(to: weekend.asleep)
    }
    if let week = times, let weekend = weekendTimes {
      context.wakesLater = week.awake.minutes(to: weekend.awake)
    }
    context.eventEnd = state.event?.lastEnd.map { TimeOfDay(of: $0, in: calendar) }
    let early = state.event?.firstStart.flatMap { start in
      Offers.usualSpan(night, self).flatMap {
        Offers.minutesEarly(for: start, $0) != nil ? start : nil
      }
    }
    context.eventStart = early.map { TimeOfDay(of: $0, in: calendar) }
    let steps = state.history.reversed().prefix { event in
      if case .changed(.goBack) = event.what { return false }
      return true
    }
    if let first = steps.reversed().first(where: {
      if case .changed(.earlier) = $0.what { return true }
      return false
    }) {
      context.weeks = max(1, Int(now.timeIntervalSince(first.at) / (7 * 86_400)))
    }
    return context
  }

  private var mayUseSleepTimes: Bool { measures && !situation.contains(.troubleSleeping) }
}
