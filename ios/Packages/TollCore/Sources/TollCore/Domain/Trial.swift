import Foundation

/// P-2, P-3: the first nights after setup are free, home or not; after them only a purchase turns
/// blocks on. Nights are the Sleep block's occurrences, counted by their ends (spec §3).
public enum Trial {
  /// Nights ended since the start, those Dusk was turned off for left out (D141).
  public static func nightsEnded(
    since start: Date, now: Date, sleep: WeeklySchedule?, calendar: Calendar,
    off: [DuskOff] = [], locked: Set<Date> = []
  ) -> Int {
    guard let sleep else { return 0 }
    return counted(
      sleep.ends(after: start, through: now, calendar: calendar), sleep: sleep, off: off,
      locked: locked, calendar: calendar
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
    let ends = counted(
      sleep.ends(after: start, through: horizon, calendar: calendar), sleep: sleep, off: off,
      locked: locked, calendar: calendar)
    return ends.count >= config.trial.nights ? ends[config.trial.nights - 1] : nil
  }

  /// Night ends the free nights count: all but a night Dusk was off for at bed whose noon-to-noon
  /// day locked nothing at all (`locked`, night keys). Turned off for a night with a day block
  /// locking that day, the night still uses a free one (D141).
  static func counted(
    _ ends: [Date], sleep: WeeklySchedule, off: [DuskOff], locked: Set<Date> = [],
    calendar: Calendar
  ) -> [Date] {
    guard !off.isEmpty else { return ends }
    return ends.filter { end in
      guard let bed = sleep.occurrence(containing: end.addingTimeInterval(-1), calendar: calendar)
      else { return true }
      return !off.covers(bed.start) || locked.contains(nightKey(bed.start, calendar))
    }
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
    return counted(
      sleep.ends(after: start, through: horizon, calendar: calendar), sleep: sleep, off: off,
      locked: locked, calendar: calendar
    )
    .prefix(config.trial.nights)
    .compactMap { sleep.occurrence(containing: $0.addingTimeInterval(-1), calendar: calendar) }
    .map { calendar.startOfDay(for: $0.start.addingTimeInterval(-12 * 3600)) }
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
    // Before setup there is no trial and nothing to block.
    guard let start = state.trial.start else { return true }
    return night(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: calendar, config: config,
      off: state.offs, locked: state.trial.locked) != nil
  }
}
