import Foundation

extension HomeSnapshot.Hero {
  /// Last night's card can float under it: before the next night, on or turned off (D141).
  var reviewsLastNight: Bool {
    switch self {
    case .tonight, .turnedOff: true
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
    let ends = Trial.counted(
      schedule.ends(after: start, through: now, calendar: calendar), sleep: schedule,
      off: state.offs, locked: state.trial.locked, calendar: calendar)
    guard ends.count >= nights else { return false }
    return calendar.isDate(ends[nights - 1], inSameDayAs: now)
  }
}
