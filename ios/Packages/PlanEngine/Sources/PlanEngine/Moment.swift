import Foundation
import Promises

/// Everything the rules read at one moment, worked out once. Pure: the same state, lock and time give
/// the same one.
struct Moment {
  var state: State
  let now: Date
  let calendar: Calendar
  let hours: UsualHours?
  let records: [NightRecord]

  let night: Night
  let nights: [CleanNight]
  let usual: Usual
  let situation: Situation

  init(
    state: State, now: Date, calendar: Calendar, hours: UsualHours?, records: [NightRecord],
    asOf: Night? = nil
  ) {
    self.state = state
    self.now = now
    self.calendar = calendar
    self.hours = hours
    self.records = records
    let night = asOf ?? Night(containing: now, in: calendar)
    self.night = night
    let nights = Days.clean(state.days, before: now).filter { night in
      !state.isOdd(night.night) && state.since.map { night.night >= $0 } != false
    }
    self.nights = Days.oneClock(Usual.last(Numbers.keptNights, of: nights, before: night))
    usual = Usual.of(Usual.last(Numbers.window, of: self.nights, before: night))
    var situation = state.situation(on: night)
    if let last = Days.clean(state.days, before: now).last, last.from == .sleep,
      Clock.nights(from: last.night, to: night) <= 1, last.minutes < Numbers.veryShortNight
    {
      situation.insert(.veryShortNight)
    }
    self.situation = situation
  }

  /// Weeknight hours as the lock has them.
  var weeknight: UsualHours.Hours? {
    guard let hours else { return nil }
    return (1...5).compactMap { hours.byWeekday[$0] }.first
      ?? hours.byWeekday.min { $0.key < $1.key }?
      .value
  }

  /// Friday's hours, when they differ.
  var weekendHours: UsualHours.Hours? {
    guard let weekend = hours?.byWeekday[6] ?? hours?.byWeekday[7], let week = weeknight,
      weekend.lock != week.lock || weekend.unlock != week.unlock
    else { return nil }
    return weekend
  }

  /// Their usual times: typed if they typed them, measured otherwise.
  var times: Usual.Times? { state.typed?.week ?? usual.week }
  var weekendTimes: Usual.Times? { state.typed == nil ? usual.weekend : state.typed?.weekend }

  /// The hours the lock would get from these times, before anyone agrees.
  var proposed: UsualHours? {
    times.map {
      Lines.hours(week: $0, weekend: weekendTimes, answers: state.answers, cap: state.typed == nil)
    }
  }

  /// Sleep was measured, so it can be checked whether it followed the lock.
  var measures: Bool { state.typed == nil && usual.week != nil && usual.from == .sleep }

  /// Falling asleep to waking, on weeknights. Over 2 weeks once the night has begun to move.
  var sleepMinutes: Int? {
    if state.typed == nil {
      let days = state.moves.steps > 0 ? Numbers.shortWindow : Numbers.window
      let window = checkNights(days)
      if window.count >= Numbers.checkNeeds {
        return Int(Clock.median(window.map { Double($0.minutes) }))
      }
    }
    return state.typed.map { $0.week.asleep.forward(to: $0.week.awake) }
  }

  func checkNights(_ days: Int) -> [CleanNight] {
    Usual.forChecks(Usual.last(days, of: nights, before: night))
  }

  /// The median time they fell asleep over the last `days`, measured.
  func asleep(over days: Int) -> TimeOfDay? {
    let window = checkNights(days)
    guard window.count >= Numbers.checkNeeds else { return nil }
    return TimeOfDay(minutes: Int(Clock.middle(window.map(\.asleep)).rounded()))
  }
}
