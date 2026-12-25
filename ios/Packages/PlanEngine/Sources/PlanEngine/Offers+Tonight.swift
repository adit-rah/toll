import Foundation
import Promises

/// Changes for one night: a late event, an early start, and the steps before the clocks go forward.
extension Offers {
  static func tonight(_ moment: Moment) -> PlanOffer? {
    let waits = moment.state.waits
    guard moment.situation.intersection(silencing).isEmpty,
      !recent(waits.lockByHand, within: Numbers.handQuiet, of: moment.night),
      waits.declinedTonight != moment.night
    else { return nil }
    return [event(moment), clocks(moment)].lazy.compactMap { $0 }.first {
      moment.allows($0.change)
    }
  }

  /// When tonight's lock and unlock usually are.
  static func usualSpan(_ night: Night, _ moment: Moment) -> Span? {
    moment.hours?.byWeekday[night.weekday(in: moment.calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: moment.calendar)
    }
  }

  private static func event(_ moment: Moment) -> PlanOffer? {
    guard let times = moment.state.event, times.night == moment.night,
      moment.state.tonight?.night != moment.night,
      let usual = usualSpan(moment.night, moment), moment.now < usual.lock
    else { return nil }
    if let end = times.lastEnd {
      let lock = end.addingTimeInterval(Double(Numbers.lateAfter * 60))
      let later = lock.timeIntervalSince(usual.lock) / 60
      if later > 0, later <= Double(Numbers.lateMost), lock < usual.unlock {
        return offer(.lateEvent(lock: lock), for: moment.night, ends: usual.lock)
      }
    }
    // An early start means an earlier lock, which someone with trouble sleeping is never asked.
    guard let start = times.firstStart, !moment.situation.contains(.troubleSleeping) else {
      return nil
    }
    let upBy = start.addingTimeInterval(Double(-Numbers.earlyUpBefore * 60))
    let early = usual.unlock.timeIntervalSince(upBy) / 60
    guard early >= Double(Numbers.earlyAtLeast) else { return nil }
    let move = Double(-60) * min(early.rounded(), Double(Numbers.earlyMost))
    let span = Span(
      lock: usual.lock.addingTimeInterval(move), unlock: usual.unlock.addingTimeInterval(move))
    guard moment.now < span.lock,
      !TimeOfDay(of: span.lock, in: moment.calendar).isInDay
    else { return nil }
    return offer(.earlyStart(span), for: moment.night, ends: span.lock)
  }

  /// Minutes the clocks jump forward during a Saturday night, 0 if they don't.
  static func jump(during saturday: Night, in calendar: Calendar) -> Int {
    guard let before = Clock.date(day: saturday, at: .init(12), in: calendar),
      let after = Clock.date(day: saturday.adding(1, in: calendar), at: .init(12), in: calendar)
    else { return 0 }
    let zone = calendar.timeZone
    return max(0, zone.secondsFromGMT(for: after) - zone.secondsFromGMT(for: before)) / 60
  }

  static func clockNights(_ minutes: Int) -> Int {
    min(Numbers.clockNights, minutes / Numbers.clockStep)
  }

  /// How much earlier a night's lock is on the way to the clocks changing.
  static func clockStep(_ night: Night, saturday: Night, minutes: Int) -> Int {
    let count = clockNights(minutes)
    let left = Clock.nights(from: night, to: saturday)
    return left >= 0 && left < count ? (count - left) * Numbers.clockStep : 0
  }

  private static func clocks(_ moment: Moment) -> PlanOffer? {
    guard !moment.situation.contains(.troubleSleeping), let hours = moment.hours else { return nil }
    let calendar = moment.calendar
    let weekday = moment.night.weekday(in: calendar)
    let saturday = moment.night.adding(7 - weekday, in: calendar)
    let minutes = jump(during: saturday, in: calendar)
    let first = saturday.adding(1 - clockNights(minutes), in: calendar)
    // Asked from Monday until the first step's lock.
    guard clockNights(minutes) > 0, weekday >= 2, moment.night <= first,
      moment.state.clocks?.night != saturday,
      let usual = hours.byWeekday[first.weekday(in: calendar)],
      let lock = Clock.date(
        night: first, at: usual.lock.adding(-Numbers.clockStep), in: calendar),
      moment.now < lock
    else { return nil }
    return offer(.clocksChange(lock: lock), for: saturday, ends: lock)
  }
}
