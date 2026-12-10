import Foundation

extension HomeSnapshot.Hero {
  /// Last night's card can float under it: before the next night, on or turned off (D141).
  var reviewsLastNight: Bool {
    switch self {
    case .tonight, .turnedOff: true
    default: false
    }
  }

  /// Dusk is off: after the free nights (D74) or turned off from Settings (D141).
  var isOff: Bool {
    switch self {
    case .off, .turnedOff: true
    default: false
    }
  }

  /// Turned off from Settings (D141): Tonight offers Turn on under the words.
  public var offersTurnOn: Bool {
    if case .turnedOff = self { return true }
    return false
  }
}

extension HomeSnapshot {
  /// The free nights' last night ended this morning (the canvas's "ended this morning").
  static func trialEndedToday(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> Bool {
    guard let start = state.trial.start, let schedule = state.sleepBlock?.schedule else {
      return false
    }
    let nights = config.trial.nights
    let used = Trial.uses(
      after: start, through: now, sleep: schedule, off: state.offs, skipped: state.trial.skipped,
      calendar: calendar, config: config)
    guard used.count >= nights else { return false }
    return calendar.isDate(used[nights - 1].at, inSameDayAs: now)
  }
}

extension HomeSnapshot {
  /// Turned off, once the free nights' skips are used up (D146).
  mutating func addOffNote(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) {
    guard hero.offersTurnOn else { return }
    offNote = SkipRules.tonightLine(state, now: now, calendar: calendar, config: config)
  }
}
