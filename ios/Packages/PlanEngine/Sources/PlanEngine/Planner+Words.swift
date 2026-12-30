import Foundation
import Promises

extension Planner {
  /// The sentences for an offer. The app's name is the caller's, since it's written in one place.
  public func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    let status = lock.status(at: now)
    return read(at: now) {
      var context = $0.context(name: name, for: offer.change)
      // Only tonight's own lock can be promised, and only while one is coming.
      if case .pause = status.waiting {
      } else if status.state == .open, let next = status.span?.lock,
        Night(containing: next, in: $0.calendar) == $0.night
      {
        context.lockIfNothing = TimeOfDay(of: next, in: $0.calendar)
      }
      return PlanWords.offer(offer.change, context)
    }
  }
}

extension Moment {
  func context(name: String, for change: PlanChange) -> OfferContext {
    let lock = (weeknight ?? proposed?.byWeekday[1])?.lock ?? TimeOfDay(23)
    var context = OfferContext(name: name, lock: lock, calendar: calendar)
    context.night = night
    context.tonightLock = Offers.usualSpan(night, self).map {
      TimeOfDay(of: $0.lock, in: calendar)
    }
    // Read off what a yes would ask of the lock, so the two can't differ.
    context.before = hours
    for case .setUsual(let after) in commands(for: change) { context.after = after }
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
    if state.moves.earlier > 0 { context.weeks = weeksSinceFirstStep }
    return context
  }

  private var mayUseSleepTimes: Bool { measures && !situation.contains(.troubleSleeping) }
}
