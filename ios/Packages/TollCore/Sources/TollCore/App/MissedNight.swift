import Foundation

/// Last night was due and didn't lock, and nothing the person did says why: not away, not with
/// Screen Time off, not after the free nights (D130). That's Dusk's own failure: schedules iOS
/// dropped, or a wake that couldn't read the state. Opening Dusk checks the schedules and puts back
/// any that are missing, so Tonight says it didn't lock and that it's set up again, from the night's
/// end until the next night starts. `LockRule` decides, so Your sleep's record says the same. A night the person chose not to have still shows nothing (D69).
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
        regret: TimeInterval(config.door.regretSeconds), off: state.offs,
        location: state.location, record: config.record
      ).last,
      night.plannedStart >= setup, now.timeIntervalSince(night.plannedEnd) < 24 * 3600
    else { return false }
    return night.outcome == .missed
  }
}
