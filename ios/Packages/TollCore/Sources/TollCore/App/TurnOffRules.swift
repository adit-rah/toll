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
  /// on at that end, and so on. Nil when nothing is locked. Fails closed: a block the state holds
  /// on counts whatever the wall clock says, since its end may be passed only by a clock set
  /// forward or another time zone; only a reconcile, by the anchored time (D12, D130), lets it go.
  public static func lockedUntil(_ state: DuskState, now: Date, calendar: Calendar) -> Date? {
    let on = Engine.activeOccurrences(state, now: now, calendar: calendar).values
    guard var until = (Array(state.runtime.active.values) + on).max() else { return nil }
    for _ in state.blocks {
      guard
        let later = Engine.activeOccurrences(state, now: until, calendar: calendar).values.max(),
        later > until
      else { break }
      until = later
    }
    return until
  }

  /// When a length comes back on: tonight's lock's end, or the end of the last night to start
  /// within `off.weekNights` days of tonight's start: seven nights for a night every day, whatever
  /// time each ends. Without a night to go by, noon the next day or a week on.
  public static func until(
    _ length: DuskOff.Length, _ state: DuskState, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> Date? {
    let tonight = tonight(state, now: now, calendar: calendar)
    switch length {
    case .untilOn:
      return nil
    case .tonight:
      return tonight?.end ?? noon(after: now, days: 1, calendar: calendar)
    case .week:
      let days = max(1, config.off.weekNights)
      guard let tonight, let schedule = state.lockSleep?.schedule,
        let limit = calendar.date(byAdding: .day, value: days, to: tonight.start)
      else { return noon(after: now, days: days, calendar: calendar) }
      var last = tonight
      while let start = schedule.nextStart(after: last.start, calendar: calendar), start < limit,
        let night = schedule.occurrence(containing: start, calendar: calendar)
      {
        last = night
      }
      return last.end
    }
  }

  /// The night's lock under way, or the next.
  static func tonight(_ state: DuskState, now: Date, calendar: Calendar) -> TimeWindow.Night? {
    guard let schedule = state.lockSleep?.schedule else { return nil }
    if let night = schedule.occurrence(containing: now, calendar: calendar) { return night }
    return schedule.nextStart(after: now, calendar: calendar).flatMap {
      schedule.occurrence(containing: $0, calendar: calendar)
    }
  }

  static func noon(after now: Date, days: Int, calendar: Calendar) -> Date? {
    calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)).flatMap {
      calendar.date(bySettingHour: 12, minute: 0, second: 0, of: $0)
    }
  }

  // MARK: Commands

  static func apply(
    _ command: Command, to state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig
  ) -> CommandError? {
    switch command {
    case .turnOff(let length):
      return turnOff(length, &state, now: now, calendar: calendar, config: config)
    case .turnOn:
      turnOn(&state, now: now, calendar: calendar)
    default:
      break
    }
    return nil
  }

  /// Refused while anything is locked (by the state as last reconciled, or by the hours now),
  /// before setup and after the free nights. Turned off again while it still holds, the new
  /// length replaces the old one's end; one whose end has passed with no wake ends there first,
  /// and the lock is checked as ever.
  static func turnOff(
    _ length: DuskOff.Length, _ state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig
  ) -> CommandError? {
    guard state.setupFinishedAt != nil, state.trial.entitled else { return .cannotTurnOff }
    let until = until(length, state, now: now, calendar: calendar, config: config)
    if let index = state.offs.lastIndex(where: \.inForce) {
      if state.offs[index].holds(at: now) {
        state.offs[index].until = until
        return nil
      }
      expire(&state, index, at: state.offs[index].until ?? now)
    }
    guard lockedUntil(state, now: now, calendar: calendar) == nil else { return .cannotTurnOff }
    state.offs.append(DuskOff(since: now, until: until))
    return nil
  }

  /// At once: what's in its hours locks through the reconcile that follows. A night turned on
  /// before its wake counts as on from its start, its dot, record and free night the night's own.
  /// After wake, in the buffer after waking, the night was over: it stays off, and its buffer
  /// doesn't lock (B-4). A turn off that held through no night's bed isn't kept.
  static func turnOn(_ state: inout DuskState, now: Date, calendar: Calendar) {
    guard let index = state.offs.lastIndex(where: \.inForce) else { return }
    if let until = state.offs[index].until, until <= now {
      expire(&state, index, at: until)
      return
    }
    let since = state.offs[index].since
    var ended = now
    if let sleep = state.sleepBlock,
      let night = state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar)
    {
      let wake = night.end.addingTimeInterval(-TimeInterval(state.after.minutes * 60))
      if now < wake {
        ended = min(now, night.start)
      } else {
        state.runtime.lastEnd[sleep.id] = max(state.runtime.lastEnd[sleep.id] ?? now, now)
      }
    }
    state.offs[index].ended = max(since, ended)
    let bed = state.sleepBlock?.schedule.nextStart(
      after: since.addingTimeInterval(-1), calendar: calendar)
    if bed.map({ $0 >= max(since, ended) }) ?? true { state.offs.remove(at: index) }
  }

  // MARK: Reconcile

  /// Before anything is decided: a turn off whose end real time has passed ends there, and the
  /// old ones go. `now` is the time night ends are noted by, so a clock set forward can't end it
  /// early (D130).
  static func advance(_ state: inout DuskState, now: Date, config: TollConfig) {
    for index in state.offs.indices where state.offs[index].inForce {
      if let until = state.offs[index].until, until <= now { expire(&state, index, at: until) }
    }
    // While the free nights count, every off they skip is kept, and the days that locked.
    guard !state.trial.counting else { return }
    state.trial.locked = []
    let horizon = now.addingTimeInterval(-TimeInterval(config.off.keepDays * 86_400))
    state.offs.removeAll { $0.end.map { $0 < horizon } ?? false }
    let over = state.offs.count - max(1, config.off.kept)
    if over > 0 { state.offs.removeFirst(over) }
  }

  /// After the blocks are decided, while the free nights count: the noon-to-noon days (the
  /// night's key, as its record has it) during which any block is on, from now to its end. A night
  /// Dusk was off for is skipped by the free nights only on a day when nothing locked at all, so
  /// day blocks can't run free by turning off each night (D141).
  static func noteLocked(_ state: inout DuskState, now: Date, calendar: Calendar) {
    guard state.trial.counting else { return }
    for end in state.runtime.active.values where end > now {
      state.trial.locked.insert(nightKey(now, calendar))
      state.trial.locked.insert(nightKey(end.addingTimeInterval(-1), calendar))
    }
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
