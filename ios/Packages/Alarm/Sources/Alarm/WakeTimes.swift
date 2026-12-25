import Foundation
import Promises

/// When someone wants to be woken, morning by morning. The plan's alarm line says it, and what they
/// chose here for weekends or one morning comes before it.
public struct WakeTimes {
  let snapshot: Snapshot
  private let plan: Plan
  private let choices: AlarmChoices

  /// Nil with no plan to read, or one that hides its alarm for a reason of its own, such as a hard
  /// time. Neither is the same as wanting no alarm: only they take it away.
  public init?(_ snapshot: Snapshot) {
    guard let plan = snapshot.plan else { return nil }
    let hidden = plan.leftOut.first { $0.kind == .alarm }?.why
    guard [nil, .theyRemovedIt, .notAsked].contains(hidden) else { return nil }
    self.plan = plan
    self.snapshot = snapshot
    choices = snapshot.own[.alarm] ?? AlarmChoices()
  }

  private var calendar: Calendar { snapshot.calendar }
  private var line: PlanLine? { plan.line(.alarm) }

  public var weekdays: TimeOfDay? { line?.time }
  public var weekends: TimeOfDay? {
    let own = (plan.weekend ?? plan.lines).first { $0.kind == .alarm }
    return own?.time.map { choices.weekend ?? $0 }
  }

  /// The morning after a night, as on every other week.
  func usual(after night: Night) -> TimeOfDay? {
    night.isWeekend(in: calendar) ? weekends : weekdays
  }

  /// With what's different about that one morning. Of two changes the earlier wins, since ringing too
  /// soon is the smaller mistake.
  public func time(after night: Night) -> TimeOfDay? {
    let tonight = changedTonight(night)
    guard let once = choices.once, once.night == night else {
      return tonight ?? usual(after: night)
    }
    guard let time = once.time, let tonight else { return once.time ?? tonight }
    return min(time, tonight)
  }

  /// An early start, or anything else that moves this one night's alarm in the plan.
  private func changedTonight(_ night: Night) -> TimeOfDay? {
    guard let tonight = snapshot.tonight, tonight.night == night,
      let moment = tonight.lines.first(where: { $0.line.kind == .alarm })
    else { return nil }
    let lines = night.isWeekend(in: calendar) ? plan.weekend ?? plan.lines : plan.lines
    let planned = lines.first { $0.kind == .alarm }?.time
    return moment.line.time == planned ? nil : moment.line.time
  }

  /// The morning, or for someone who sleeps by day the afternoon, that follows a night's lock. The
  /// usual hours only say which day that is.
  func date(_ time: TimeOfDay, after night: Night) -> Date? {
    guard let hours = snapshot.usual?.byWeekday[night.weekday(in: calendar)] else {
      return night.date(at: time, in: calendar)
    }
    return night.span(lock: hours.lock, unlock: time, in: calendar)?.unlock
  }

  public func ring(after night: Night) -> Date? {
    time(after: night).flatMap { date($0, after: night) }
  }

  /// Last night's too, whose alarm may still be ahead of someone who sleeps by day.
  var nights: [Night] {
    (-1..<Numbers.nightsAhead).map { snapshot.night.adding($0, in: calendar) }
  }

  func isBigDay(_ night: Night) -> Bool {
    snapshot.facts.value(.bigDay, at: snapshot.now) == night
  }

  /// Whether that ring is one morning's own, and not every week's.
  public func isOnce(_ ring: Date) -> Bool {
    nights.contains { self.ring(after: $0) == ring && time(after: $0) != usual(after: $0) }
  }

  /// The end of a nap that's still going.
  public var nap: Date? { choices.nap.flatMap { $0 > snapshot.now ? $0 : nil } }

  public var next: Date? { nights.compactMap(ring).filter { $0 > snapshot.now }.min() }
}
