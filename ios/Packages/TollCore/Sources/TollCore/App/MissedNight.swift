import Foundation

/// Last night was due and didn't lock, and nothing the person did says why: not away, not with
/// Screen Time off, not after the free nights (D130). That's Dusk's own failure: schedules iOS
/// dropped, or a wake that couldn't read the state. Opening Dusk checks the schedules and puts back
/// any that are missing, so Tonight says it didn't lock and that it's set up again, from the night's
/// end until the next night starts. A night the person chose not to have still shows nothing (D69).
enum MissedNight {
  static func check(
    _ state: DuskState, log: [Transition], now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> Bool {
    // A night on by another time zone's hours (D148) is on now, not missed.
    guard state.trial.entitled, let sleep = state.sleepBlock, sleep.isOn,
      let setup = state.setupFinishedAt, state.runtime.active[sleep.id] == nil,
      state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar) == nil
    else { return false }
    let lines = log.sorted { $0.at < $1.at }
    guard
      let night = NightFacts.ended(
        log: lines, sleep: sleep, gap: state.gap, after: state.after, timing: state.timing,
        since: max(setup, now.addingTimeInterval(-36 * 3600)), now: now, calendar: calendar,
        regret: TimeInterval(config.door.regretSeconds), off: state.offs
      ).last,
      night.plannedStart >= setup, now.timeIntervalSince(night.plannedEnd) < 24 * 3600,
      !night.ran, !night.away, !night.screenTimeOff, !night.paused,
      // Locked since its hours began, after them by this zone's clock: it locked by another
      // zone's hours (D148), and its lines key to the next night here.
      !lines.contains(where: {
        $0.at >= night.plannedStart && $0.active?.contains(sleep.id) == true
      })
    else { return false }
    return couldLock(sleep, state, lines: lines, at: night.plannedStart)
  }

  /// Whether the night could lock as it began, by the last line before it. The log must reach back
  /// that far: setup's own line is there from the start. Only at home does a night at home lock:
  /// the last line before the night that knew says where the phone was. Without one, it can't say,
  /// so it says nothing.
  static func couldLock(_ sleep: Block, _ state: DuskState, lines: [Transition], at start: Date)
    -> Bool
  {
    let before = lines.filter { $0.at <= start }
    // What held going into the night holds through it: Dusk Off, or Screen Time off, logs no line
    // of its own then, so the night has none to say why (D130).
    guard let last = before.last, last.entitled, last.screenTime != false else { return false }
    guard sleep.place != nil, state.location == .places else { return true }
    return before.last { $0.home != nil }?.home == true
  }
}
