import Foundation
import Promises

/// When someone wants to be woken, morning by morning. The one place that puts together the plan's
/// times, an early start they agreed to, their own time for weekends, and one morning they changed.
public struct WakeTimes {
  let snapshot: Snapshot
  let planned: [PlannedWake]
  private let choices: AlarmChoices

  /// Nil when nobody can tell. That isn't the same as wanting no alarm: only they take it away.
  public init?(_ snapshot: Snapshot) {
    guard let planned = snapshot.facts.value(.plannedWakes, at: snapshot.now) ?? snapshot.fromLines
    else { return nil }
    self.planned = planned
    self.snapshot = snapshot
    choices = snapshot.own[.alarm] ?? AlarmChoices()
  }

  var calendar: Calendar { snapshot.calendar }

  public var weekdays: TimeOfDay? { most(planned.filter { !isWeekend($0.night) }) }
  public var weekends: TimeOfDay? { most(planned.filter { isWeekend($0.night) }) }

  private func isWeekend(_ night: Night) -> Bool { night.isWeekend(in: calendar) }

  private func most(_ nights: [PlannedWake]) -> TimeOfDay? {
    nights.compactMap { usual(after: $0.night) }.mostCommon
  }

  /// The morning after a night, as on every other week.
  func usual(after night: Night) -> TimeOfDay? {
    guard let usual = planned.first(where: { $0.night == night })?.usual else { return nil }
    return isWeekend(night) ? choices.weekend ?? usual : usual
  }

  /// With what's different about that one morning. The newer of two choices about it wins, and an early
  /// start never wakes anyone later than they'd have been.
  public func time(after night: Night) -> TimeOfDay? {
    guard let usual = usual(after: night) else { return nil }
    let early = planned.first { $0.night == night }?.early
    guard let once = choices.once, once.night == night else {
      return early.map { min($0.time, usual) } ?? usual
    }
    guard let early, once.chosen <= early.agreed else { return once.time }
    return once.time.map { min($0, early.time) } ?? early.time
  }

  /// The morning, or for someone who sleeps by day the afternoon, that follows a night's lock. The
  /// usual hours only say which day that is, so a night with no lock goes by the one before.
  func date(_ time: TimeOfDay, after night: Night) -> Date? {
    guard let hours = snapshot.usual?.nearest(to: night.weekday(in: calendar)) else {
      return night.date(at: time, in: calendar)
    }
    return night.span(lock: hours.lock, unlock: time, in: calendar)?.unlock
  }

  public func ring(after night: Night) -> Date? {
    time(after: night).flatMap { date($0, after: night) }
  }

  func usualRing(after night: Night) -> Date? {
    usual(after: night).flatMap { date($0, after: night) }
  }

  /// Last night's too, whose alarm may still be ahead of someone who sleeps by day.
  var nights: [Night] { planned.map(\.night) }

  /// Seven, from the first whose alarm hasn't rung.
  var ahead: [Night] {
    let now = snapshot.now
    let ahead = nights.filter { night in
      if let ring = ring(after: night) { return ring > now }
      return usualRing(after: night).map { $0 > now } ?? (night >= snapshot.night)
    }
    return Array(ahead.prefix(Numbers.mornings))
  }

  func isBigDay(_ night: Night) -> Bool {
    snapshot.facts.value(.bigDay, at: snapshot.now) == night
  }

  /// The end of a nap that's still going.
  public var nap: Date? { choices.nap.flatMap { $0 > snapshot.now ? $0 : nil } }

  public var next: Date? { ahead.lazy.compactMap(ring).first }
}

extension Array where Element: Hashable {
  /// The first of them when several are as common.
  fileprivate var mostCommon: Element? {
    let counts = Dictionary(map { ($0, 1) }, uniquingKeysWith: +)
    return self.max { (counts[$0] ?? 0) < (counts[$1] ?? 0) }.flatMap { most in
      first { counts[$0] == counts[most] }
    }
  }
}
