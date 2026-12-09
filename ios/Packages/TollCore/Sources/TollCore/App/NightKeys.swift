import Foundation

/// Which night a moment of the log belongs to (D140). A night's key is the day its sleep starts,
/// noon to noon, so 1 am counts with the evening before. Someone who sleeps in the day (08:00 to
/// 16:00) has a lock that holds noon, and noon would cut it in two: its afternoon would count as
/// the next night. A lock that starts before the noon its bed comes after (bed 12:30 with an hour
/// before it) would be cut the other way. So a lock that holds noon keeps every moment from its
/// start to its end, and the sweep's wakes after it, with its night; the rest of the day keys as
/// before. A night that doesn't hold noon keys exactly as it always did.
struct NightKeys: Sendable {
  struct Held: Sendable {
    var night: Date
    var start: Date
    /// The lock's end, plus the sweep's reach: the last wake that still belongs to it.
    var reach: Date
  }

  var held: [Held]
  var calendar: Calendar

  init(_ plans: [NightPlan], calendar: Calendar, sweep: TimeInterval) {
    self.calendar = calendar
    held = plans.filter { plan in
      nightKey(plan.plannedStart, calendar) != plan.day || nightKey(plan.end, calendar) != plan.day
    }
    .map { Held(night: $0.day, start: $0.plannedStart, reach: $0.end.addingTimeInterval(sweep)) }
  }

  func key(_ date: Date) -> Date {
    held.first { $0.start <= date && date <= $0.reach }?.night ?? nightKey(date, calendar)
  }

  /// The keys for lines from `since` on. Plans start a night earlier: the night before reaches
  /// past its noon into `since`'s day when it holds noon, and its lines must stay its own.
  static func from(
    sleep: Block, gap: Gap, after: Gap, timing: Timing, since: Date, now: Date,
    calendar: Calendar, sweep: TimeInterval
  ) -> NightKeys {
    let earlier = calendar.date(byAdding: .day, value: -1, to: since) ?? since
    let plans = NightPlan.all(
      sleep: sleep, gap: gap, after: after, timing: timing, since: earlier, now: now,
      calendar: calendar)
    return NightKeys(plans, calendar: calendar, sweep: sweep)
  }
}

/// One Sleep night as it was planned: its key, bed and wake, and the lock around them, with the
/// buffers and personal timing's start it had then (D76, D99, #144).
struct NightPlan: Sendable {
  var day: Date
  var bed: Date
  var wake: Date
  var gap: Int
  var after: Int
  var hold: Timing.Hold?
  var plannedStart: Date
  var end: Date

  /// Every night whose key is from `setup`'s to `now`'s, ended or not.
  static func all(
    sleep: Block, gap: Gap, after: Gap, timing: Timing, since setup: Date, now: Date,
    calendar: Calendar
  ) -> [NightPlan] {
    var plans: [NightPlan] = []
    var day = nightKey(setup, calendar)
    while day <= nightKey(now, calendar) {
      defer { day = calendar.date(byAdding: .day, value: 1, to: day) ?? now.addingTimeInterval(1) }
      guard
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
        let start = sleep.schedule.nextStart(
          after: noon.addingTimeInterval(-1), calendar: calendar),
        start < noon.addingTimeInterval(24 * 3600),
        let occurrence = sleep.schedule.occurrence(containing: start, calendar: calendar)
      else { continue }
      let minutes = gap.minutes(forNight: day)
      let hold = timing.hold(forNight: day)
      let lead = max(0, minutes - (hold?.offset ?? 0))
      let trail = after.minutes(forNight: day)
      plans.append(
        NightPlan(
          day: day, bed: occurrence.start, wake: occurrence.end, gap: minutes, after: trail,
          hold: hold, plannedStart: occurrence.start.addingTimeInterval(-TimeInterval(lead * 60)),
          end: occurrence.end.addingTimeInterval(TimeInterval(trail * 60))))
    }
    return plans
  }
}
