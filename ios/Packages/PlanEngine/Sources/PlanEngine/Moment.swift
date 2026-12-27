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
  /// Every night that passed the checks, whenever it was.
  let read: [CleanNight]

  let night: Night
  let nights: [CleanNight]
  let usual: Usual
  let situation: Situation
  /// The file couldn't be read, or something in it that matters.
  let careful: Bool
  /// The whole file, so it could have said anything.
  let unreadable: Bool

  init(
    state: State, now: Date, calendar: Calendar, hours: UsualHours?, records: [NightRecord],
    read: [CleanNight]? = nil, careful: Bool = false, asOf: Night? = nil
  ) {
    self.state = state
    self.now = now
    self.calendar = calendar
    self.hours = hours
    self.records = records
    self.unreadable = careful
    let careful = careful || !state.unsure.subtracting([.awake]).isEmpty
    self.careful = careful
    let read = read ?? Days.read(state.days)
    self.read = read
    let night = asOf ?? Night(containing: now, in: calendar)
    self.night = night
    let past = Days.once(read, before: now)
    let nights = past.filter { night in
      !state.isOdd(night.night) && state.since.map { night.night >= $0 } != false
    }
    self.nights = Days.oneClock(Usual.last(Numbers.keptNights, of: nights, before: night))
    usual = Usual.of(Usual.last(Numbers.window, of: self.nights, before: night))
    var situation = state.situation(on: night)
    // Not enough is known while the file can't be read, so nothing is offered or said about sleep.
    if careful { situation.insert(.justTheLock) }
    // A file that is all gone could have said anything.
    if unreadable { situation.formUnion(.notKnown) }
    if state.unsure.contains(.health) { situation.insert(.healthCaution) }
    if let last = past.last, last.from == .sleep,
      Clock.nights(from: last.night, to: night) <= 1, last.minutes < Numbers.veryShortNight
    {
      situation.insert(.veryShortNight)
    }
    self.situation = situation
  }

  var weeknight: UsualHours.Hours? { hours?.weeknight }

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
    state.lockTimes
      ?? times.map {
        Lines.hours(week: $0, weekend: weekendTimes, answers: state.answers)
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

extension UsualHours {
  /// Weeknight hours as the lock has them.
  var weeknight: Hours? {
    (1...5).compactMap { byWeekday[$0] }.first ?? byWeekday.min { $0.key < $1.key }?.value
  }
}
