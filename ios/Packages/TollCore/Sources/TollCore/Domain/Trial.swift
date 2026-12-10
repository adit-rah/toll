import Foundation

/// P-2, P-3: the first nights after setup are free, home or not; after them only a purchase turns
/// blocks on. Nights are the Sleep block's occurrences, counted by their ends (spec §3). Since
/// D141 what's counted is days: each noon-to-noon day uses one, when a night that wasn't turned off
/// ends in it (at the night's end) or any block locked during it (at its end, noon).
public enum Trial {
  /// One free night used: the noon-to-noon day it's for, and when it was used.
  struct Use: Equatable {
    var key: Date
    var at: Date
  }

  /// Free nights used since the start, by `now` (D141).
  public static func nightsEnded(
    since start: Date, now: Date, sleep: WeeklySchedule?, calendar: Calendar,
    off: [DuskOff] = [], locked: Set<Date> = []
  ) -> Int {
    guard let sleep else { return 0 }
    return uses(
      after: start, through: now, sleep: sleep, off: off, locked: locked, calendar: calendar
    ).count
  }

  /// The night that is free now or next, counting from 1; nil once the trial is over.
  public static func night(
    since start: Date, now: Date, sleep: WeeklySchedule?, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], locked: Set<Date> = []
  ) -> Int? {
    let ended = nightsEnded(
      since: start, now: now, sleep: sleep, calendar: calendar, off: off, locked: locked)
    return ended < config.trial.nights ? ended + 1 : nil
  }

  /// The morning the free nights end: the `trial.nights`th night end after the start (P-2, D78),
  /// nights Dusk was off for left out (D141).
  public static func lastEnd(
    since start: Date, sleep: WeeklySchedule, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], locked: Set<Date> = []
  ) -> Date? {
    guard let horizon = horizon(from: start, config: config, calendar: calendar, off: off) else {
      return nil
    }
    let used = uses(
      after: start, through: horizon, sleep: sleep, off: off, locked: locked, calendar: calendar)
    return used.count >= config.trial.nights ? used[config.trial.nights - 1].at : nil
  }

  /// Every free night used after `start` through `limit`, oldest first (D141): each night that
  /// wasn't turned off at bed, at its end; and each noon-to-noon day in `locked` (any block was on)
  /// whose night didn't count already, at the day's end. A day off with nothing locking uses none;
  /// a day block always uses the days it locks, whatever the nights do.
  static func uses(
    after start: Date, through limit: Date, sleep: WeeklySchedule, off: [DuskOff],
    locked: Set<Date>, calendar: Calendar
  ) -> [Use] {
    var used: [Use] = []
    for end in sleep.ends(after: start, through: limit, calendar: calendar) {
      let bed = sleep.occurrence(containing: end.addingTimeInterval(-1), calendar: calendar)?.start
      if let bed, off.covers(bed) { continue }
      used.append(Use(key: nightKey(bed ?? end.addingTimeInterval(-1), calendar), at: end))
    }
    let nights = Set(used.map(\.key))
    for key in locked where !nights.contains(key) {
      guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: key),
        let over = calendar.date(byAdding: .day, value: 1, to: noon), over > start, over <= limit
      else { continue }
      used.append(Use(key: key, at: over))
    }
    return used.sorted { $0.at < $1.at }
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
  /// `trial.nights` occurrences to end after the start, ended or not.
  /// Dusk turned off and still off counts as turned on now, so the nights to come show.
  static func nightKeys(
    since start: Date, sleep: WeeklySchedule?, calendar: Calendar, config: TollConfig,
    off: [DuskOff] = [], locked: Set<Date> = [], now: Date? = nil
  ) -> [Date] {
    let off = now.map { off.closed(at: $0) } ?? off
    guard let sleep,
      let horizon = horizon(from: start, config: config, calendar: calendar, off: off)
    else {
      return []
    }
    return uses(
      after: start, through: horizon, sleep: sleep, off: off, locked: locked, calendar: calendar
    )
    .prefix(config.trial.nights).map(\.key)
  }

  /// Far enough ahead to hold every free night of a Sleep block that runs one night a week, and
  /// every night skipped while Dusk was off. Nil past any end: one still off holds every night.
  private static func horizon(
    from start: Date, config: TollConfig, calendar: Calendar, off: [DuskOff] = []
  ) -> Date? {
    var days = 7 * (config.trial.nights + 1)
    for span in off {
      guard let end = span.end else { return nil }
      days += Int((max(0, end.timeIntervalSince(span.since)) / 86_400).rounded(.up)) + 1
    }
    return calendar.date(byAdding: .day, value: days, to: start)
  }

  public static func isEntitled(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> Bool {
    if state.trial.purchased { return true }
    // Before setup there is no trial and nothing to block. Once over, it's over (D141).
    guard let start = state.trial.start, state.trial.ended == nil else {
      return state.trial.start == nil
    }
    return night(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: calendar, config: config,
      off: state.offs, locked: state.trial.locked) != nil
  }

  /// Every reconcile: whether the free nights or the purchase let blocks on; and the moment they
  /// were found over, kept, so nothing later (a turn off dropped, a clock set back, a downgrade)
  /// brings them back. When they ended: their last use, or now.
  static func advance(_ state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig) {
    state.trial.entitled = isEntitled(state, now: now, calendar: calendar, config: config)
    guard !state.trial.entitled, state.trial.ended == nil, let start = state.trial.start,
      let sleep = state.sleepBlock?.schedule
    else { return }
    state.trial.ended =
      lastEnd(
        since: start, sleep: sleep, calendar: calendar, config: config, off: state.offs,
        locked: state.trial.locked
      ).map { min($0, now) } ?? now
  }
}
