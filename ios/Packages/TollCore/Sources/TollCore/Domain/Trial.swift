import Foundation

/// P-2, P-3: the first nights after setup are free, home or not; after them only a purchase turns
/// blocks on. Nights are the Sleep block's occurrences, counted by their ends (spec §3). A night
/// Dusk was turned off for is skipped, up to `off.trialSkips` over the whole of the free nights;
/// after that, nights off count as any other (D141). Day blocks never use one.
public enum Trial {
  /// One free night used: its night's key, and when it was used (the night's end).
  struct Use: Equatable {
    var key: Date
    var at: Date
    /// The night's Gregorian day, `yyyy-MM-dd`, as `TrialState.skipped` keeps it.
    var day = ""
  }

  /// Free nights used since the start, by `now`.
  public static func nightsEnded(
    since start: Date, now: Date, sleep: WeeklySchedule?, calendar: Calendar,
    off: [DuskOff] = [], skipped: Set<String> = [], config: TollConfig = .defaults
  ) -> Int {
    guard let sleep else { return 0 }
    return uses(
      after: start, through: now, sleep: sleep, off: off, skipped: skipped, calendar: calendar,
      config: config
    ).count
  }

  /// The night that is free now or next, counting from 1; nil once the trial is over.
  public static func night(
    since start: Date, now: Date, sleep: WeeklySchedule?, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], skipped: Set<String> = []
  ) -> Int? {
    let ended = nightsEnded(
      since: start, now: now, sleep: sleep, calendar: calendar, off: off, skipped: skipped,
      config: config)
    return ended < config.trial.nights ? ended + 1 : nil
  }

  /// The morning the free nights end: the `trial.nights`th night end after the start (P-2, D78),
  /// skipped nights left out (D141). Always found: the skips are capped.
  public static func lastEnd(
    since start: Date, sleep: WeeklySchedule, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], skipped: Set<String> = []
  ) -> Date? {
    guard let horizon = horizon(from: start, config: config, calendar: calendar) else {
      return nil
    }
    let used = uses(
      after: start, through: horizon, sleep: sleep, off: off, skipped: skipped,
      calendar: calendar, config: config)
    return used.count >= config.trial.nights ? used[config.trial.nights - 1].at : nil
  }

  /// Every night used after `start` through `limit`, oldest first. In order, a night is skipped
  /// while fewer than `off.trialSkips` have been: one kept as skipped (`TrialState.skipped`), or one
  /// Dusk was off for at bed. Every other night is used at its end.
  static func uses(
    after start: Date, through limit: Date, sleep: WeeklySchedule, off: [DuskOff],
    skipped: Set<String>, calendar: Calendar, config: TollConfig
  ) -> [Use] {
    nights(
      after: start, through: limit, sleep: sleep, off: off, skipped: skipped,
      calendar: calendar, config: config
    ).used
  }

  /// The nights through `limit`, as used or skipped, by the rule above.
  static func nights(
    after start: Date, through limit: Date, sleep: WeeklySchedule, off: [DuskOff],
    skipped: Set<String>, calendar: Calendar, config: TollConfig
  ) -> (used: [Use], skipped: [Use]) {
    var used: [Use] = []
    var skips: [Use] = []
    for end in sleep.ends(after: start, through: limit, calendar: calendar) {
      let bed = sleep.occurrence(containing: end.addingTimeInterval(-1), calendar: calendar)?.start
      let key = nightKey(bed ?? end.addingTimeInterval(-1), calendar)
      // Kept by its Gregorian day, as the night ledger keys nights (D143): a date at local
      // midnight would name another moment after a change of time zone.
      let day = NightLedger.key(key, calendar: calendar)
      if skips.count < config.off.trialSkips,
        skipped.contains(day) || bed.map(off.covers) == true
      {
        skips.append(Use(key: key, at: end, day: day))
      } else {
        used.append(Use(key: key, at: end, day: day))
      }
    }
    return (used, skips)
  }

  /// What setup can promise (#46). The trial's start survives a reinstall in the Keychain and follows
  /// the Apple ID (P-4, D78), so a phone that used its free nights isn't offered more.
  public enum Offer: Equatable, Sendable {
    /// No trial yet: it starts when setup ends.
    case fresh(endsAt: Date?)
    /// Started on this phone before and still running.
    case running(endsAt: Date)
    /// Used on this phone; it ended that morning.
    case used(endedAt: Date)
    case purchased
  }

  public static func offer(
    start: Date?, purchased: Bool, now: Date, sleep: WeeklySchedule, calendar: Calendar,
    config: TollConfig
  ) -> Offer {
    if purchased { return .purchased }
    guard let start else {
      return .fresh(endsAt: lastEnd(since: now, sleep: sleep, calendar: calendar, config: config))
    }
    guard let end = lastEnd(since: start, sleep: sleep, calendar: calendar, config: config) else {
      return .fresh(endsAt: nil)
    }
    return end <= now ? .used(endedAt: end) : .running(endsAt: end)
  }

  /// The free nights as This week keys them (the day each starts, noon to noon): the first
  /// `trial.nights` occurrences to end after the start, ended or not. Dusk turned off and still
  /// off counts as turned on now, so the nights to come show.
  static func nightKeys(
    since start: Date, sleep: WeeklySchedule?, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], skipped: Set<String> = [], now: Date? = nil
  ) -> [Date] {
    let off = now.map { off.closed(at: $0) } ?? off
    guard let sleep, let horizon = horizon(from: start, config: config, calendar: calendar) else {
      return []
    }
    return uses(
      after: start, through: horizon, sleep: sleep, off: off, skipped: skipped,
      calendar: calendar, config: config
    )
    .prefix(config.trial.nights).map(\.key)
  }

  /// Far enough ahead to hold every free night of a Sleep block that runs one night a week, and
  /// every night that may be skipped.
  private static func horizon(from start: Date, config: TollConfig, calendar: Calendar) -> Date? {
    calendar.date(
      byAdding: .day, value: 7 * (config.trial.nights + 1 + max(0, config.off.trialSkips)),
      to: start)
  }

  /// Legacy Edition, Monthly while it lets nights lock (D163), or a free night left.
  public static func isEntitled(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> Bool {
    if state.trial.paid(at: now, config: config) { return true }
    // Before setup there is no trial and nothing to block. Once over, it's over (D141).
    guard let start = state.trial.start, state.trial.ended == nil else {
      return state.trial.start == nil
    }
    return night(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: calendar, config: config,
      off: state.offs, skipped: state.trial.skipped) != nil
  }

  /// Every reconcile, by trusted time (D130's `endsBy`, so a clock set forward decides nothing):
  /// when Monthly stopped letting nights lock (D163); the nights ended so far that were skipped
  /// are kept, so the turn offs can go; whether the free nights, the purchase or Monthly let
  /// blocks on; and the moment the free nights were found over, kept so
  /// nothing later brings them back. That moment is their last night's end, never later than now,
  /// and isn't kept while the clock is found set forward.
  static func advance(
    _ state: inout DuskState, now: Date, boot: String? = nil, calendar: Calendar,
    config: TollConfig
  ) {
    state.trial.subscription?.advance(now: now, boot: boot, config: config)
    if state.trial.counting, let start = state.trial.start, let sleep = state.sleepBlock?.schedule {
      // Added to, never replaced: a clock set back mustn't forget a night skipped.
      state.trial.skipped.formUnion(
        nights(
          after: start, through: now, sleep: sleep, off: state.offs, skipped: state.trial.skipped,
          calendar: calendar, config: config
        ).skipped.map(\.day))
    }
    // An end later than trusted now was stored by a clock set forward that no anchor could see
    // (after a restart, D12): it's let go, and found again if it holds. Setting the clock back can
    // regain at most the last night this way.
    if let ended = state.trial.ended, ended > now { state.trial.ended = nil }
    state.trial.entitled = isEntitled(state, now: now, calendar: calendar, config: config)
    guard !state.trial.entitled, state.trial.ended == nil, state.runtime.clockJump == nil,
      let start = state.trial.start, let sleep = state.sleepBlock?.schedule
    else { return }
    let end = lastEnd(
      since: start, sleep: sleep, calendar: calendar, config: config, off: state.offs,
      skipped: state.trial.skipped)
    state.trial.ended = min(end ?? now, now)
  }
}
