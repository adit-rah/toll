import Foundation
import Promises

/// Changes for one night: a late event, an early start, and the steps before the clocks go forward.
extension Offers {
  static func tonight(_ moment: Moment) -> PlanOffer? {
    let waits = moment.state.waits
    guard moment.situation.intersection(silencing).isEmpty, !moment.waitsForMonday,
      !moment.restsAfterSituation,
      !recent(waits.lockByHand, within: Numbers.handQuiet, of: moment.night)
    else { return nil }
    return (events(moment) + [clocks(moment)].compactMap { $0 }).first {
      moment.allows($0.change)
    }
  }

  /// How far an early start would move the night, or nil if it isn't early enough to ask.
  static func minutesEarly(for start: Date, _ usual: Span) -> Int? {
    let upBy = start.addingTimeInterval(Double(-Numbers.earlyUpBefore * 60))
    let early = Int((usual.unlock.timeIntervalSince(upBy) / 60).rounded())
    return early >= Numbers.earlyAtLeast ? min(early, Numbers.earlyMost) : nil
  }

  /// When tonight's lock and unlock usually are.
  static func usualSpan(_ night: Night, _ moment: Moment) -> Span? {
    moment.hours?.byWeekday[night.weekday(in: moment.calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: moment.calendar)
    }
  }

  /// The late event first, then the early start.
  private static func events(_ moment: Moment) -> [PlanOffer] {
    let night = moment.night
    guard let times = moment.state.event, times.night == night,
      moment.state.tonight?.night != night,
      let usual = usualSpan(night, moment), moment.now < usual.lock
    else { return [] }
    let declined = { (name: String) in moment.state.waits.declined[name] == night }
    var out: [PlanOffer] = []
    if let end = times.lastEnd {
      let lock = end.addingTimeInterval(Double(Numbers.lateAfter * 60))
      let later = lock.timeIntervalSince(usual.lock) / 60
      let change = PlanChange.lateEvent(lock: lock)
      // After a "no", something that ends later that evening is asked about once more.
      let said = moment.state.waits.lateNo.flatMap { $0.night == night ? $0 : nil }
      let again = said.map { $0.times < 2 && lock > $0.lock } ?? true
      if later > 0, later <= Double(Numbers.lateMost), lock < usual.unlock, again {
        out.append(offer(change, for: night, ends: usual.lock))
      }
    }
    // An early start means an earlier lock, which some are never asked.
    if let start = times.firstStart, let minutes = minutesEarly(for: start, usual) {
      let move = Double(-60 * minutes)
      let span = Span(
        lock: usual.lock.addingTimeInterval(move), unlock: usual.unlock.addingTimeInterval(move))
      let change = PlanChange.earlyStart(span)
      if moment.now < span.lock, !TimeOfDay(of: span.lock, in: moment.calendar).isInDay,
        !declined(change.name), ringsAfter(span.unlock, on: night, moment)
      {
        out.append(offer(change, for: night, ends: span.lock))
      }
    }
    return out
  }

  /// "Wake at 6:30 am?" isn't true for someone whose alarm already rings by then.
  private static func ringsAfter(_ wake: Date, on night: Night, _ moment: Moment) -> Bool {
    let time = TimeOfDay(of: wake, in: moment.calendar)
    return moment.alarm(on: night).map { time.minutes(to: $0) > 0 } ?? true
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

  /// Agreed steps, checked against the clocks where they are now: after a flight the jump they were
  /// agreed for may not happen at all.
  static func agreedStep(_ night: Night, _ agreed: State.ClockSteps, in calendar: Calendar) -> Int {
    let minutes = min(agreed.minutes, jump(during: agreed.night, in: calendar))
    return clockStep(night, saturday: agreed.night, minutes: minutes)
  }

  private static func clocks(_ moment: Moment) -> PlanOffer? {
    guard let hours = moment.hours else { return nil }
    let calendar = moment.calendar
    let weekday = moment.night.weekday(in: calendar)
    let saturday = moment.night.adding(7 - weekday, in: calendar)
    let minutes = jump(during: saturday, in: calendar)
    let first = saturday.adding(1 - clockNights(minutes), in: calendar)
    // Asked from Monday until the first step's lock.
    guard clockNights(minutes) > 0, weekday >= 2, moment.night <= first,
      moment.state.clocks?.night != saturday,
      moment.state.waits.declined["clocksChange"] != saturday,
      let usual = hours.byWeekday[first.weekday(in: calendar)], !usual.lock.isInDay,
      let lock = first.date(at: usual.lock.adding(-Numbers.clockStep), in: calendar),
      moment.now < lock
    else { return nil }
    return offer(.clocksChange(lock: lock), for: saturday, ends: lock)
  }
}
