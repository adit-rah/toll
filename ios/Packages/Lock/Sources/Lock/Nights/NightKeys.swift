import Foundation

/// A night's key: the day it starts, noon to noon, so 1 am counts with the evening before. For
/// the log's lines, `NightKeys` keeps a lock that holds noon whole (D140).
public func nightKey(_ date: Date, _ calendar: Calendar) -> Date {
  calendar.startOfDay(for: date.addingTimeInterval(-12 * 3600))
}

/// Which night a moment of the log belongs to (D140). A night's key is the day its sleep starts,
/// noon to noon, so 1 am counts with the evening before. Someone who sleeps in the day (08:00 to
/// 16:00) has a lock that holds noon, and noon would cut it in two: its afternoon would count as
/// the next night. A lock that starts before the noon its bed comes after (bed 12:30 with an hour
/// before it) would be cut the other way. So a lock that holds noon keeps every moment from its
/// start to its end, and the sweep's wakes after it, with its night; the rest of the day keys as
/// before. A night that doesn't hold noon keys exactly as it always did.
public struct NightKeys: Sendable {
  struct Held: Sendable {
    var night: Date
    var start: Date
    /// The lock's end, plus the sweep's reach: the last wake that still belongs to it.
    var reach: Date
  }

  /// A lock held across a change of time zone (D148): a stretch of lines with the night's block
  /// on, one of them, or the line that ends it, marked `heldElsewhere`. By this calendar's noon
  /// its lines may fall on another night, so they keep the night it started in, from its first
  /// line to its last with the block on; the line that ends it keys as any. At most the night's
  /// longest lock and an hour; longer is two locks whose end the log missed. A log in one zone has
  /// none, so its keys are as they always were.
  struct Run: Sendable {
    var night: Date
    var start: Date
    /// The last line with the block on.
    var last: Date
    /// The line that ended it, or its last line with the block on.
    var end: Date
    /// No line yet says it's over, and it isn't longer than a lock can be: still on.
    var open: Bool
  }

  var held: [Held]
  var runs: [Run] = []
  var calendar: Calendar
  var sweep: TimeInterval = 0

  init(_ plans: [NightPlan], calendar: Calendar, sweep: TimeInterval) {
    self.calendar = calendar
    self.sweep = sweep
    held = plans.filter { plan in
      nightKey(plan.plannedStart, calendar) != plan.day || nightKey(plan.end, calendar) != plan.day
    }
    .map { Held(night: $0.day, start: $0.plannedStart, reach: $0.end.addingTimeInterval(sweep)) }
  }

  init(
    _ plans: [NightPlan], log: [Transition], sleep: BlockID, now: Date, calendar: Calendar,
    sweep: TimeInterval
  ) {
    self.init(plans, calendar: calendar, sweep: sweep)
    let limit = (plans.map { $0.end.timeIntervalSince($0.plannedStart) }.max() ?? 0) + 3600
    var runs: [Run] = []
    var open: (start: Date, last: Date, held: Bool)?
    func close(at end: Date?, held closing: Bool) {
      guard let run = open else { return }
      open = nil
      guard run.held || closing else { return }
      let bounded = end.map { $0.timeIntervalSince(run.start) <= limit } ?? false
      runs.append(
        Run(
          night: planKey(run.start), start: run.start, last: run.last,
          end: bounded ? end ?? run.last : run.last,
          open: end == nil && now.timeIntervalSince(run.start) <= limit))
    }
    for line in log.sorted(by: { $0.at < $1.at }) {
      let on = line.active?.contains(sleep) ?? line.blockOn
      let held = line.heldElsewhere?.contains(sleep) == true
      if on, let run = open, line.at.timeIntervalSince(run.start) > limit {
        close(at: run.last, held: false)
      }
      if on {
        open = (open?.start ?? line.at, line.at, (open?.held ?? false) || held)
      } else {
        close(at: line.at, held: held)
      }
    }
    close(at: nil, held: false)
    self.runs = runs
  }

  /// By the plans alone: a lock that holds noon keeps its night (D140), else noon to noon.
  func planKey(_ date: Date) -> Date {
    held.first { $0.start <= date && date <= $0.reach }?.night ?? nightKey(date, calendar)
  }

  public func key(_ date: Date) -> Date {
    runs.first { $0.start <= date && date <= $0.last }?.night ?? planKey(date)
  }

  /// A night whose held lock is still on by the log isn't over, whatever this calendar's hours
  /// say; one held past its planned end ends where its lines do (D148). Neither in one zone.
  func lock(of night: Date) -> (open: Bool, end: Date?) {
    let mine = runs.filter { $0.night == night }
    return (mine.contains(where: \.open), mine.map(\.end).max())
  }

  /// The keys for lines from `since` on. Plans start a night earlier: the night before reaches
  /// past its noon into `since`'s day when it holds noon, and its lines must stay its own.
  public static func from(
    log: [Transition], sleep: Block, margins: (Date) -> NightMargins, since: Date, now: Date,
    calendar: Calendar, sweep: TimeInterval
  ) -> NightKeys {
    let earlier = calendar.date(byAdding: .day, value: -1, to: since) ?? since
    let plans = NightPlan.all(
      sleep: sleep, margins: margins, since: earlier, now: now, calendar: calendar)
    return NightKeys(
      plans, log: log, sleep: sleep.id, now: now, calendar: calendar, sweep: sweep)
  }
}

/// One Sleep night as it was planned: its key, bed and wake, and the lock around them, with the
/// margins it had then (D76, #144).
struct NightPlan: Sendable {
  var day: Date
  var bed: Date
  var wake: Date
  var plannedStart: Date
  var end: Date

  /// Every night whose key is from `setup`'s to `now`'s, ended or not.
  static func all(
    sleep: Block, margins: (Date) -> NightMargins, since setup: Date, now: Date,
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
      let margins = margins(day)
      plans.append(
        NightPlan(
          day: day, bed: occurrence.start, wake: occurrence.end,
          plannedStart: occurrence.start.addingTimeInterval(-TimeInterval(margins.before * 60)),
          end: occurrence.end.addingTimeInterval(TimeInterval(margins.after * 60))))
    }
    return plans
  }
}
