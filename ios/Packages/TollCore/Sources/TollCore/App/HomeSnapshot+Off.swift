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
  /// Why Dusk is Off with nothing paid for (D74, D163): each has its line and its one way on
  /// (D161).
  public enum Lapse: Equatable, Sendable {
    /// The free nights ended, nothing bought; `today` reads "this morning". Turn Dusk back on.
    case freeNights(today: Bool)
    /// Monthly ended: cancelled and run out, not renewed, refunded, or not on this Apple Account.
    /// Turn Dusk back on.
    case monthly(today: Bool)
    /// Apple couldn't renew Monthly and has stopped access while it retries: Manage subscription.
    case billing
    /// Monthly's date passed `subscription.checkGraceDays` ago with no word from StoreKit since:
    /// Check again, which turns Dusk straight back on if it renewed. `since` is the date.
    case unchecked(since: Date)
  }

  /// A Monthly kept in the state says why; without one, the free nights do.
  static func lapse(_ state: DuskState, now: Date, calendar: Calendar, config: TollConfig) -> Lapse
  {
    guard let monthly = state.trial.subscription else {
      return .freeNights(
        today: trialEndedToday(state, now: now, calendar: calendar, config: config))
    }
    let today = monthly.ended.map { calendar.isDate($0, inSameDayAs: now) } ?? false
    switch monthly.status {
    case .billingRetry: return .billing
    // Cancelled, it ran out at its date; only one that renews may have renewed unseen (D163).
    case .active, .billingGrace:
      return monthly.renews ? .unchecked(since: monthly.until) : .monthly(today: today)
    case .expired, .revoked: return .monthly(today: today)
    }
  }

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

extension HomeSnapshot {
  /// Apple couldn't renew Monthly and keeps it on until its grace ends (D163): said by day, with
  /// Manage subscription, as a price would be (`Selling`). Off in billing retry says it in the
  /// state instead.
  static func billingUntil(_ state: DuskState, sells: Bool, now: Date, config: TollConfig)
    -> Date?
  {
    guard sells, let monthly = state.trial.subscription, monthly.status == .billingGrace,
      monthly.entitles(at: now, config: config), !state.trial.purchased
    else { return nil }
    return monthly.until
  }
}
