import Foundation

/// Turning Dusk off and on (D141). Off is offered only while nothing is locked, a pause included,
/// so it's never a way out of a lock. While off nothing locks, and a night that starts then stays
/// unlocked; the DeviceActivity schedules keep running, so the monitor's next wake after the end
/// locks the next night with Dusk closed. Turn on works at any time and locks what's in its hours
/// at once.
public enum TurnOffRules {
  /// Settings' row: offered, not while something is locked (and when it can be), or off.
  public enum Row: Equatable, Sendable {
    case offer
    /// Locked until then; the chain of blocks on when the first ends is followed.
    case lockedUntil(Date)
    case off(until: Date?)
    /// Before setup, and after the free nights unbought, when Dusk is off already.
    case hidden
  }

  public static func row(_ state: DuskState, now: Date, calendar: Calendar) -> Row {
    if let off = state.off(at: now) { return .off(until: off.until) }
    guard state.setupFinishedAt != nil, state.trial.entitled else { return .hidden }
    if let until = lockedUntil(state, now: now, calendar: calendar) { return .lockedUntil(until) }
    return .offer
  }

  /// When nothing will be locked any more: the latest end of the blocks on now, then of any block
  /// on at that end, and so on. Nil when nothing is locked. A block whose end has passed is left
  /// to the reconcile that follows, which lifts it (D130).
  public static func lockedUntil(_ state: DuskState, now: Date, calendar: Calendar) -> Date? {
    let on = Engine.activeOccurrences(state, now: now, calendar: calendar).values
    let held = state.runtime.active.values.filter { $0 > now }
    guard var until = (Array(held) + on).max() else { return nil }
    for _ in state.blocks {
      guard
        let later = Engine.activeOccurrences(state, now: until, calendar: calendar).values.max(),
        later > until
      else { break }
      until = later
    }
    return until
  }

  /// When a length comes back on: tonight's lock's end, or the end of the night `off.weekNights`
  /// on. Without a night to go by, noon the next day or a week on.
  public static func until(
    _ length: DuskOff.Length, _ state: DuskState, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> Date? {
    let tonight = tonightEnd(state, now: now, calendar: calendar)
    switch length {
    case .untilOn:
      return nil
    case .tonight:
      return tonight ?? noon(after: now, days: 1, calendar: calendar)
    case .week:
      let nights = max(1, config.off.weekNights) - 1
      guard let tonight, let schedule = state.lockSleep?.schedule,
        let from = calendar.date(byAdding: .day, value: nights, to: tonight)
      else { return noon(after: now, days: max(1, config.off.weekNights), calendar: calendar) }
      // The night ending then, or the first after it, for a night that isn't every day.
      if let night = schedule.occurrence(
        containing: from.addingTimeInterval(-1), calendar: calendar)
      {
        return night.end
      }
      return schedule.nextStart(after: from, calendar: calendar).flatMap {
        schedule.occurrence(containing: $0, calendar: calendar)?.end
      } ?? from
    }
  }

  /// The end of the night's lock under way, or of the next.
  static func tonightEnd(_ state: DuskState, now: Date, calendar: Calendar) -> Date? {
    guard let schedule = state.lockSleep?.schedule else { return nil }
    if let night = schedule.occurrence(containing: now, calendar: calendar) { return night.end }
    return schedule.nextStart(after: now, calendar: calendar).flatMap {
      schedule.occurrence(containing: $0, calendar: calendar)?.end
    }
  }

  static func noon(after now: Date, days: Int, calendar: Calendar) -> Date? {
    calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)).flatMap {
      calendar.date(bySettingHour: 12, minute: 0, second: 0, of: $0)
    }
  }

  // MARK: Commands

  /// Refused while anything is locked (by the state as last reconciled, or by the hours now),
  /// before setup and after the free nights. Turned off again while off, the new length replaces
  /// the old one's end.
  static func turnOff(
    _ length: DuskOff.Length, _ state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig
  ) -> CommandError? {
    guard state.setupFinishedAt != nil, state.trial.entitled else { return .cannotTurnOff }
    let until = until(length, state, now: now, calendar: calendar, config: config)
    if let index = state.offs.lastIndex(where: \.inForce) {
      state.offs[index].until = until
      return nil
    }
    guard lockedUntil(state, now: now, calendar: calendar) == nil else { return .cannotTurnOff }
    state.offs.append(DuskOff(since: now, until: until))
    return nil
  }

  /// At once. A night under way counts as on from its start, so the free nights count it and its
  /// dot and record are the night's own; it locks from now through the reconcile that follows.
  static func turnOn(_ state: inout DuskState, now: Date, calendar: Calendar) {
    guard let index = state.offs.lastIndex(where: \.inForce) else { return }
    if let until = state.offs[index].until, until <= now {
      expire(&state, index, at: until)
      return
    }
    let night = state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar)?.start
    state.offs[index].ended = max(state.offs[index].since, min(now, night ?? now))
  }

  // MARK: Reconcile

  /// Before anything is decided: a turn off whose end real time has passed ends there, and the
  /// old ones go. `now` is the time night ends are noted by, so a clock set forward can't end it
  /// early (D130).
  static func advance(_ state: inout DuskState, now: Date, config: TollConfig) {
    for index in state.offs.indices where state.offs[index].inForce {
      if let until = state.offs[index].until, until <= now { expire(&state, index, at: until) }
    }
    // While the free nights count, every off they skip is kept.
    let counting = !state.trial.purchased && state.trial.entitled && state.trial.start != nil
    let horizon = now.addingTimeInterval(-TimeInterval(config.off.keepDays * 86_400))
    if !counting {
      state.offs.removeAll { $0.end.map { $0 < horizon } ?? false }
    }
    let over = state.offs.count - max(1, config.off.kept)
    if over > 0 { state.offs.removeFirst(over) }
  }

  /// Back on by itself: anything whose hours started while it was off waits for its next start,
  /// as a night that starts while off stays unlocked (B-4). Turned on by the person, it doesn't.
  static func expire(_ state: inout DuskState, _ index: Int, at until: Date) {
    state.offs[index].ended = until
    for block in state.blocks {
      state.runtime.lastEnd[block.id] = max(state.runtime.lastEnd[block.id] ?? until, until)
    }
  }
}
