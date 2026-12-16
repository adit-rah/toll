import Foundation

extension HomeSnapshot {
  /// The quiet pill under the bar (the canvas): the free night, or the last one in amber (D33). It
  /// shows every free night (D137), and opens the purchase sheet (D75) only while the price may
  /// show; while anything is locked, or in the night's hours, it's a plain label.
  public struct Pill: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
      case trial, lastNight
    }

    public var text: String
    public var kind: Kind
    /// The free night it is (from 1), drawn as segments beside the words (#77).
    public var night: Int
    public var nights = 7
    /// A tap opens the purchase sheet: false while nothing may be sold (`Selling`, D33, D133).
    public var opens = true
  }

  /// The free night it is, whatever is locked (D137); the snapshot says whether it opens. None
  /// once paid for, bought or subscribed (D163).
  static func pill(_ state: DuskState, now: Date, calendar: Calendar, config: TollConfig) -> Pill? {
    guard !state.trial.paid(at: now, config: config), let start = state.trial.start,
      let night = Trial.night(
        since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: calendar,
        config: config, off: state.offs, skipped: state.trial.skipped)
    else { return nil }
    if night == config.trial.nights {
      return Pill(
        text: Copy.Home.lastNightPill, kind: .lastNight, night: night, nights: config.trial.nights)
    }
    return Pill(
      text: Copy.Home.nightPill(night, of: config.trial.nights), kind: .trial, night: night,
      nights: config.trial.nights)
  }
}
